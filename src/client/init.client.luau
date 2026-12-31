-- Drives your own kart and draws the race. One invisible ball does your rolling; the visible kart
-- follows it. Bots, laps, items and results come from the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Boost = require(Shared:WaitForChild("Boost"))
local Drift = require(Shared:WaitForChild("Drift"))
local Physics = require(Shared:WaitForChild("Physics"))
local Maps = require(Shared:WaitForChild("Maps"))
local Track = require(Shared:WaitForChild("Track"))
local Race = require(Shared:WaitForChild("Race"))
local Session = require(Shared:WaitForChild("Session"))
local Profile = require(Shared:WaitForChild("Profile"))
local Bot = require(Shared:WaitForChild("Bot"))
local Items = require(Shared:WaitForChild("Items"))
local Palette = require(Shared:WaitForChild("Palette"))

local Input = require(script:WaitForChild("Input"))
local KartModel = require(script:WaitForChild("KartModel"))
local Hud = require(script:WaitForChild("Hud"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local CandyScenery = require(script:WaitForChild("CandyScenery"))
local ItemView = require(script:WaitForChild("ItemView"))
local Audio = require(script:WaitForChild("Audio"))
local Menu = require(script:WaitForChild("Menu"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local raceRequest = remotes:WaitForChild("RaceRequest")
local kartState = remotes:WaitForChild("KartState")
local raceState = remotes:WaitForChild("RaceState")
local raceEvent = remotes:WaitForChild("RaceEvent")
local profileRequest = remotes:WaitForChild("ProfileRequest")
local profileState = remotes:WaitForChild("ProfileState")

local RADIUS = Config.kart.ballRadius
local WHEELS = {
	Vector3.new(-2.9, 0, -2.4),
	Vector3.new(2.9, 0, -2.4),
	Vector3.new(-2.9, 0, 2.3),
	Vector3.new(2.9, 0, 2.3),
}
local TUFTS = { "leaf", "cherry", "leaf", "puff", "ears", "cherry", "puff" }

local ball = Instance.new("Part")
ball.Name = "KartBall"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.one * RADIUS * 2
ball.Transparency = 1
ball.Anchored = true
ball.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
ball.Parent = workspace

local settings = { sound = 1, music = 0.7, calm = false, low = false, fps = false }
local audio = Audio.new(Config, settings)
local hud = Hud.new(settings)
local menu = Menu.new(Config, Maps, Bot.difficulties, audio, settings)

local kartId = "biscuit"
local tuned, driftBonus = Profile.tune(Config, kartId)
local function playerKart()
	local spec = Profile.find(Config, kartId)
	return KartModel.new({
		body = Palette[spec.color],
		critter = Palette.cream,
		tuft = "ears",
		kart = kartId,
	})
end
local kart = playerKart()
local random = Random.new()
local function roll(): number
	return random:NextNumber()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { ball, kart.model }

local world = nil
local candy = nil -- prepared candy meshes
local mapId, difficultyId = Maps.order[1], "zippy"
local bots = {}

-- The fast setting drops the costly effects.
local function applyGraphics()
	Lighting.GlobalShadows = not settings.low
	local bloom = Lighting:FindFirstChild("KartBloom")
	if bloom then
		bloom.Enabled = not settings.low
	end
	local models = { kart.model }
	for _, rival in bots do
		table.insert(models, rival.kart.model)
	end
	for _, model in models do
		local line = model:FindFirstChildOfClass("Highlight")
		if line then
			line.Enabled = not settings.low
		end
	end
end

local phase = "menu" -- menu, countdown, race, results
local timer = 0 -- negative during the countdown
local run = 0 -- counts races, so late messages from an old one are ignored
local race = nil -- the server's latest snapshot
local unsent = 0 -- time since our position was last sent

local yaw, cameraYaw, forwardSpeed, turn, slide, hop = 0, 0, 0, 0, 0, 0
local visualNormal = Vector3.yAxis
local lastTerrain: string? = nil
local lastBanner = ""
local terrain: string? = nil
local boost, drift = Boost.new(), Drift.new()
local index: number? = nil
local gasSince: number? = nil
local stumble, rescue, lost = 0, 0, 0
local rescueAt = Vector3.zero
local knock = Vector3.zero -- velocity from being bumped, fades out
local shake = 0
local itemView = nil
local itemState = nil -- what ItemView draws
local spin, spinTime = 0, 1 -- the player's spin-out: time left and full length
local itemHeld = false -- so one press uses one item
local paused = false
local stored = Vector3.zero -- the ball's velocity while paused

local balloon = Instance.new("Part")
balloon.Shape = Enum.PartType.Ball
balloon.Size = Vector3.one * 6
balloon.Color = Palette.bubblegum
balloon.Anchored = true
balloon.CanCollide = false
balloon.CanQuery = false
balloon.Material = Enum.Material.SmoothPlastic

local function placePlayer(position: Vector3, heading: number)
	ball.CFrame = CFrame.new(position)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	yaw, cameraYaw, forwardSpeed, turn, slide = heading, heading, 0, 0, 0
	boost, drift = Boost.new(), Drift.new()
	knock, shake, spin = Vector3.zero, 0, 0
	visualNormal = Vector3.yAxis
end

local function setup()
	if world then
		world.model:Destroy()
	end
	for _, rival in bots do
		rival.kart.model:Destroy()
	end
	bots = {}
	race = nil
	world = MapBuilder.build(mapId, Maps[mapId], candy)
	balloon.Parent = nil

	local colors = { Palette.bubblegum }
	local profile = 0
	-- Harder rivals turn up in fancier karts.
	local garage = if difficultyId == "chill" then 1 elseif difficultyId == "zippy" then 4 else #Config.karts
	for slot = 1, #Bot.roster + 1 do
		local x, y, z, heading = Session.grid(Track, world.track, slot)
		if slot == Session.playerSlot then
			placePlayer(Vector3.new(x, y + RADIUS + 0.2, z), heading)
			index = nil
		else
			profile += 1
			local who = Bot.roster[profile]
			local color = Palette[who.color]
			local model = KartModel.new({
				body = color,
				critter = color:Lerp(Palette.cream, 0.35),
				tuft = TUFTS[profile],
				kart = Config.karts[(profile - 1) % garage + 1].id,
			})
			model.model:PivotTo(CFrame.new(x, y + RADIUS, z) * CFrame.Angles(0, heading, 0))
			table.insert(bots, {
				driver = {
					x = x,
					y = y,
					z = z,
					yaw = heading,
					speed = 0,
					steer = 0,
					spin = 0,
					vx = 0,
					vz = 0,
				},
				kart = model,
				hop = 0,
			})
			table.insert(colors, color)
		end
	end
	hud.setTrack(world.track, colors)
	if itemView then
		itemView.destroy()
	end
	itemView = ItemView.new()
	itemState = {
		boxes = Items.new(Track, world.track, Maps[mapId].boxes).boxes,
		taken = {},
		bananas = {},
		balls = {},
		shields = {},
		coins = Session.coinSpots(Track, world.track, Config),
		gone = {},
	}
	applyGraphics()
end

local function startRace(map: string, difficulty: string)
	mapId, difficultyId = map, difficulty
	paused = false
	setup()
	ball.Anchored = true
	phase, timer, gasSince, stumble, rescue, lost = "countdown", -3.5, nil, 0, 0, 0
	menu.show("none")
	hud.show(true)
	run += 1
	raceRequest:FireServer("start", map, difficulty, run)
end

local function togglePause()
	if phase ~= "race" and phase ~= "countdown" then
		return
	end
	paused = not paused
	raceRequest:FireServer("pause", paused)
	if paused then
		stored = ball.AssemblyLinearVelocity
		ball.Anchored = true
		audio.engine(nil)
		menu.show("paused")
	else
		-- The countdown and the rescue balloon keep the ball anchored.
		ball.Anchored = phase == "countdown" or rescue > 0
		if not ball.Anchored then
			ball.AssemblyLinearVelocity = stored
		end
		menu.show("none")
	end
end

local function openMenu()
	paused = false
	phase = "menu"
	ball.Anchored = true
	audio.engine(nil)
	hud.show(false)
	menu.show("home")
	raceRequest:FireServer("quit")
end

menu.onStart = startRace
menu.onAgain = function()
	startRace(mapId, difficultyId)
end
menu.onMenu = openMenu
menu.onResume = togglePause
menu.onSettings = applyGraphics
menu.onBuy = function(id: string)
	profileRequest:FireServer("buy", id)
end
menu.onSelect = function(id: string)
	profileRequest:FireServer("select", id)
end
hud.onPause = togglePause
-- Esc opens Roblox's own menu, which a game can't replace. Pause underneath it, so closing it
-- leaves our pause screen up.
GuiService.MenuOpened:Connect(function()
	if not paused then
		togglePause()
	end
end)

profileState.OnClientEvent:Connect(function(data, saves: boolean)
	menu.profile(data, saves)
	if data.kart ~= kartId then
		kartId = data.kart
		tuned, driftBonus = Profile.tune(Config, kartId)
		local where = kart.model:GetPivot()
		kart.model:Destroy()
		kart = playerKart()
		kart.model:PivotTo(where)
		rayParams.FilterDescendantsInstances = { ball, kart.model }
		applyGraphics()
	end
end)
UserInputService.InputBegan:Connect(function(input, handled)
	if handled then
		return
	end
	-- Esc and Start belong to Roblox's own menu. Leaving a race is only done from the pause screen,
	-- so one stray key can't throw it away.
	if input.KeyCode == Enum.KeyCode.P or input.KeyCode == Enum.KeyCode.DPadUp then
		togglePause()
	end
end)

local function go()
	audio.play("blip", 2, 1)
	phase = "race"
	ball.Anchored = false
	-- Gas pressed in the last half second launches; far too early stumbles.
	local held = gasSince and -gasSince
	if held and held <= 0.5 then
		Boost.apply(boost, 1.2, 0.35)
	elseif held and held > 1.5 then
		stumble = 0.8
	end
end

local function startRescue()
	if not race then
		return
	end
	rescue, lost = 2.5, 0
	local x, y, z, heading = Track.point(world.track, race.s, 0)
	rescueAt = Vector3.new(x, y + RADIUS + 0.5, z)
	audio.play("jump", 0.7)
	ball.Anchored = true
	placePlayer(rescueAt + Vector3.yAxis * 12, heading)
	balloon.Parent = workspace
	raceRequest:FireServer("rescue")
end

raceState.OnClientEvent:Connect(function(number: number, snapshot)
	if number ~= run or phase == "menu" then
		return
	end
	if snapshot.held and not (race and race.held) then
		audio.play("blip", 1.4)
	end
	race, timer = snapshot, snapshot.timer
	itemState.gone = snapshot.gone
	for i, rival in bots do
		rival.driver = snapshot.bots[i]
	end
	itemState.taken, itemState.shields = snapshot.taken, snapshot.shields
	itemState.bananas, itemState.balls = snapshot.bananas, snapshot.balls
end)

raceEvent.OnClientEvent:Connect(function(number: number, event)
	if number ~= run or phase == "menu" then
		return
	end
	if event.kind == "go" then
		go()
	elseif event.kind == "boost" then
		Boost.apply(boost, event.duration, event.strength)
	elseif event.kind == "spin" then
		spin, spinTime, shake = event.time, event.time, 0.4
	elseif event.kind == "bump" then
		if not ball.Anchored then
			local thrown = Vector3.new(event.x, 0, event.z)
			knock += thrown
			ball.AssemblyLinearVelocity += thrown
			hop, shake = 1, 0.35
			audio.play("land", 0.7, 0.8)
		end
	elseif event.kind == "hop" then
		bots[event.bot].hop = 1
	elseif event.kind == "coin" then
		audio.play("blip", 2, 0.7)
	elseif event.kind == "finish" then
		phase = "results"
		audio.play("blip", 0.8, 1)
		audio.engine(nil)
		hud.show(false)
		menu.results(event.rows, event.reward)
	end
end)

local function drivePlayer(input, dt: number)
	if rescue > 0 then
		rescue -= dt
		ball.CFrame = CFrame.new(rescueAt + Vector3.yAxis * 12 * math.max(0, rescue / 2.5))
		terrain = nil
		if rescue <= 0 then
			ball.Anchored = false
			balloon.Parent = nil
		end
		return
	end

	local hit = workspace:Raycast(ball.Position, Vector3.new(0, -(RADIUS + 1.2), 0), rayParams)
	local grounded = hit ~= nil
	local normal = if hit then hit.Normal else Vector3.yAxis
	local surfaceName = hit and hit.Instance:GetAttribute("Surface")
	local surface = Config.surfaces[surfaceName or "road"]
	terrain = if grounded then surfaceName or "road" else nil
	local pad = hit and hit.Instance:GetAttribute("Boost")
	local facing = CFrame.Angles(0, yaw, 0)
	for _, corner in WHEELS do
		if not pad and grounded then
			local under = workspace:Raycast(
				ball.Position + facing * corner,
				Vector3.new(0, -(RADIUS + 1.5), 0),
				rayParams
			)
			pad = under and under.Instance:GetAttribute("Boost")
		end
	end
	if pad then
		Boost.apply(boost, Config.boostPad.duration, Config.boostPad.strength)
	end

	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - normal * heading:Dot(normal)).Unit
	local right = forward:Cross(normal).Unit

	-- Read the real velocity back so wall hits slow the kart.
	local velocity = ball.AssemblyLinearVelocity - knock
	forwardSpeed = velocity:Dot(forward)

	local wasDrifting = drift.direction ~= 0
	-- Spinning out ends a drift with no reward, like rough ground does.
	local allowed = surface.drift ~= false and spin <= 0
	local reward =
		Drift.step(drift, Config.drift, input.drift, input.steer, forwardSpeed, grounded, dt, allowed)
	if reward then
		Boost.apply(boost, reward.duration * driftBonus, reward.strength)
		audio.play("jump", 1.5, 0.5)
	end
	if not wasDrifting and drift.direction ~= 0 then
		hop = 1
		audio.play("jump", 1.2, 0.4)
	end

	local target = Physics.yawRate(tuned, Config.drift, input.steer, forwardSpeed, drift.direction)
	turn += (target - turn) * (1 - math.exp(-10 * dt))
	yaw += turn * dt

	if grounded then
		local grip = surface.grip
		if drift.direction ~= 0 then
			grip = math.min(grip, Config.drift.grip)
		end
		local lateral = Physics.lateral(velocity:Dot(right), grip, dt)
		-- While drifting, carry the speed round the turn instead of bleeding it off sideways.
		if drift.direction ~= 0 then
			local turned = CFrame.Angles(0, yaw, 0).LookVector
			forward = (turned - normal * turned:Dot(normal)).Unit
			right = forward:Cross(normal).Unit
		end
		local throttle = input.throttle
		if stumble > 0 or spin > 0 then
			throttle = 0
		end
		if spin > 0 then
			forwardSpeed = math.min(forwardSpeed, tuned.topSpeed * 0.35)
			boost = Boost.new()
		end
		forwardSpeed = Physics.forward(tuned, surface, forwardSpeed, throttle, boost.strength, dt)
		-- The small push along -normal keeps the ball on the ground over crests.
		ball.AssemblyLinearVelocity = forward * forwardSpeed + right * lateral - normal * 2 + knock
		knock *= math.exp(-Config.bump.decay * dt)
	end

	stumble = math.max(0, stumble - dt)
	spin = math.max(0, spin - dt)
	Boost.step(boost, dt)
	visualNormal = visualNormal:Lerp(normal, 1 - math.exp(-10 * dt)).Unit
end

-- Keeps your kart out of the others. The server decides whether the hit throws anyone.
local function separate()
	for _, rival in bots do
		local driver = rival.driver
		if ball.Anchored or math.abs(driver.y + RADIUS - ball.Position.Y) >= 6 then
			continue
		end
		local nx, nz, overlap = Physics.overlap(
			Config.bump,
			driver.x,
			driver.z,
			driver.yaw,
			ball.Position.X,
			ball.Position.Z,
			yaw
		)
		if nx then
			ball.CFrame += Vector3.new(nx, 0, nz) * overlap / 2
		end
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	if phase == "menu" or paused then
		return
	end
	local input = Input.read()

	if phase == "countdown" then
		timer = math.min(timer + dt, 0)
		gasSince = if input.throttle > 0 then gasSince or timer else nil
		return
	end

	timer += dt
	if phase == "results" then
		input = { throttle = 0, steer = 0, drift = false, reset = false, item = false }
	end
	if phase == "race" and input.reset and rescue <= 0 then
		startRescue()
	end
	if input.item and not itemHeld then
		raceRequest:FireServer("item")
	end
	itemHeld = input.item
	drivePlayer(input, dt)

	-- Carry the bots on between snapshots.
	for _, rival in bots do
		local driver = rival.driver
		driver.x += driver.vx * dt
		driver.z += driver.vz * dt
	end
	separate()

	local nearest, _, side = Track.locate(world.track, ball.Position.X, ball.Position.Z, index)
	index = nearest
	if rescue <= 0 then
		-- Off the road for more than a moment: call the balloon.
		local road = world.track.samples[nearest].y
		local off = math.abs(side) > world.track.width / 2 + Maps[mapId].shoulder + 6
		lost = if off or ball.Position.Y < road - 10 then lost + dt else 0
		if lost > 0.6 then
			startRescue()
		end
	end

	unsent += dt
	if unsent >= 1 / Config.net.reportRate then
		unsent = 0
		local position, velocity = ball.Position, ball.AssemblyLinearVelocity
		kartState:FireServer(position.X, position.Y, position.Z, yaw, velocity.X, velocity.Z)
	end
end)

local camera = workspace.CurrentCamera

RunService:BindToRenderStep("KartView", Enum.RenderPriority.Camera.Value, function(dt: number)
	-- While paused everything on screen holds still.
	if world == nil then
		return
	end
	menu.step(dt)
	audio.music(if phase == "menu" or phase == "results" then "menu" else mapId, dt)
	if paused then
		return
	end
	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - visualNormal * heading:Dot(visualNormal)).Unit
	slide += (-drift.direction * 0.25 - slide) * (1 - math.exp(-8 * dt))
	hop = math.max(0, hop - dt * 4)

	local position = ball.Position + Vector3.yAxis * math.sin(hop * math.pi) * 0.6
	local twirl = if spin > 0 then (1 - spin / spinTime) * math.pi * 4 else 0
	kart.model:PivotTo(CFrame.lookAlong(position, forward, visualNormal) * CFrame.Angles(0, slide + twirl, 0))
	balloon.Position = position + Vector3.yAxis * 9

	local tier = if drift.direction ~= 0 then Drift.tier(Config.drift, drift.charge) else 0
	kart.setSparks(if drift.direction ~= 0 then tier else nil)
	kart.setTerrain(if math.abs(forwardSpeed) > 8 then terrain else nil)

	hud.moveDot(1, ball.Position.X, ball.Position.Z)
	local places = { kart.model:GetPivot().Position }
	for i, rival in bots do
		places[i + 1] = rival.kart.model:GetPivot().Position
	end
	itemView.update(itemState, places, dt)
	-- Wheels roll with speed and the front pair turns with the steering.
	kart.animate(forwardSpeed, math.clamp(-turn / 2, -1, 1), dt)
	for _, rival in bots do
		rival.kart.animate(rival.driver.speed, rival.driver.steer, dt)
	end
	for i, rival in bots do
		local driver = rival.driver
		local at = Vector3.new(driver.x, driver.y + RADIUS, driver.z)
		local ease = 1 - math.exp(-20 * dt)
		rival.hop = math.max(0, rival.hop - dt * 4)
		at += Vector3.yAxis * math.sin(rival.hop * math.pi) * 0.8
		-- driver.spin counts down, so this turns the kart round while it lasts.
		local facing = driver.yaw + driver.spin * math.pi * 3
		rival.kart.model:PivotTo(
			rival.kart.model:GetPivot():Lerp(CFrame.new(at) * CFrame.Angles(0, facing, 0), ease)
		)
		hud.moveDot(i + 1, driver.x, driver.z)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	if phase == "menu" then
		-- Slow turn around the grid.
		local angle = os.clock() * 0.15
		local orbit = Vector3.new(math.sin(angle) * 34, 16, math.cos(angle) * 34)
		camera.CFrame = CFrame.lookAt(ball.Position + orbit, ball.Position)
	else
		local difference = (yaw - cameraYaw + math.pi) % (2 * math.pi) - math.pi
		cameraYaw += difference * (1 - math.exp(-8 * dt))
		local behind = CFrame.Angles(0, cameraYaw, 0).LookVector * -18
		shake = math.max(0, shake - dt)
		local jolt = Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.5)
			* (if settings.calm then 0 else shake * 3)
		camera.CFrame = CFrame.lookAt(
			ball.Position + behind + Vector3.yAxis * 8 + jolt,
			ball.Position + Vector3.yAxis * 2
		)
	end
	-- The view widens a little with speed and a lot on a boost.
	local rush = if phase == "race" and boost.strength > 0 and not settings.calm then boost.strength else 0
	local fov = 70
	if phase == "race" and not settings.calm then
		fov += 8 * math.clamp(forwardSpeed / tuned.topSpeed, 0, 1)
	end
	if rush > 0 then
		fov += 12 + rush * 40
	end
	camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-(if rush > 0 then 12 else 4) * dt))
	hud.rush(rush)

	local driving = phase == "race" and rescue <= 0
	audio.engine(if driving then math.abs(forwardSpeed) / tuned.topSpeed else nil)
	if terrain ~= lastTerrain then
		if terrain == "mud" then
			audio.play("splash", 1, 0.5)
		end
		lastTerrain = terrain
	end

	local tint = Lighting:FindFirstChild("KartColor")
	if tint then
		-- Teal under the sea.
		tint.TintColor = if mapId == "reef" and camera.CFrame.Position.Y < -1
			then Palette.aqua
			else Palette.cream
	end

	local banner = ""
	if phase == "countdown" then
		banner = if timer < -3 then "Ready" else tostring(math.ceil(-timer))
		if banner ~= lastBanner then
			audio.play("blip", 1, 1)
			lastBanner = banner
		end
	elseif phase == "race" then
		local sample = world.track.samples[index or 1]
		if timer < 0.8 then
			banner = "GO!"
		elseif forwardSpeed > 10 and -math.sin(yaw) * sample.tx - math.cos(yaw) * sample.tz < -0.3 then
			banner = "Wrong way!"
		end
	end
	hud.update({
		place = if race then race.place else Session.playerSlot,
		item = race and race.held,
		rolling = race ~= nil and race.rolling,
		lap = if race then race.lap else 1,
		laps = Race.LAPS,
		time = math.max(timer, 0),
		speed = forwardSpeed,
		tier = tier,
		banner = banner,
		coins = if race then race.picked else 0,
		dt = dt,
	})
end)

local refused
candy, refused = CandyScenery.prepare(Maps.dunes)
if refused then
	warn("Some candy scenery is off: " .. tostring(refused))
	-- Show Roblox's own reason: a missing setting is only one of the things that can go wrong.
	menu.hint("Some candy scenery is off: " .. (string.match(tostring(refused), "[^:]+$") or "unknown"))
end
setup()
openMenu()
profileRequest:FireServer("get")
