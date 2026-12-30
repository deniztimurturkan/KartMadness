-- Runs the race. One invisible ball does the player's rolling; the visible kart follows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Boost = require(Shared:WaitForChild("Boost"))
local Drift = require(Shared:WaitForChild("Drift"))
local Physics = require(Shared:WaitForChild("Physics"))
local Maps = require(Shared:WaitForChild("Maps"))
local Track = require(Shared:WaitForChild("Track"))
local Race = require(Shared:WaitForChild("Race"))
local Bot = require(Shared:WaitForChild("Bot"))
local Palette = require(Shared:WaitForChild("Palette"))

local Input = require(script:WaitForChild("Input"))
local KartModel = require(script:WaitForChild("KartModel"))
local Hud = require(script:WaitForChild("Hud"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))

local RADIUS = Config.kart.ballRadius
local PLAYER_SLOT = 6
local TUFTS = { "leaf", "cherry", "leaf", "puff", "ears", "cherry", "puff" }

local ball = Instance.new("Part")
ball.Name = "KartBall"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.one * RADIUS * 2
ball.Transparency = 1
ball.Anchored = true
ball.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
ball.Parent = workspace

local kart = KartModel.new()
local hud = Hud.new(Maps, Bot.difficulties)
local random = Random.new()
local function roll(): number
	return random:NextNumber()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { ball, kart.model }

local world = nil
local mapId, difficultyId = Maps.order[1], "zippy"
local bots = {}
local phase = "menu" -- menu, countdown, race, results
local timer = 0 -- negative during the countdown
local me = nil -- the player's Race record

local yaw, cameraYaw, forwardSpeed, turn, slide, hop = 0, 0, 0, 0, 0, 0
local visualNormal = Vector3.yAxis
local terrain: string? = nil
local boost, drift = Boost.new(), Drift.new()
local index: number? = nil
local gasSince: number? = nil
local stumble, rescue, lost = 0, 0, 0
local rescueAt = Vector3.zero

local balloon = Instance.new("Part")
balloon.Shape = Enum.PartType.Ball
balloon.Size = Vector3.one * 6
balloon.Color = Palette.bubblegum
balloon.Anchored = true
balloon.CanCollide = false
balloon.CanQuery = false
balloon.Material = Enum.Material.SmoothPlastic

-- Grid of 4 rows by 2 columns behind the line.
local function gridSlot(slot: number): (number, number)
	local row, column = (slot - 1) // 2, (slot - 1) % 2
	return world.track.length - 14 - row * 11 - column * 4, if column == 0 then -10 else 10
end

local function placePlayer(position: Vector3, heading: number)
	ball.CFrame = CFrame.new(position)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	yaw, cameraYaw, forwardSpeed, turn, slide = heading, heading, 0, 0, 0
	boost, drift = Boost.new(), Drift.new()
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
	world = MapBuilder.build(mapId, Maps[mapId])
	balloon.Parent = nil

	local colors = { Palette.bubblegum }
	local profile = 0
	for slot = 1, #Bot.roster + 1 do
		local s, side = gridSlot(slot)
		local x, y, z, heading = Track.point(world.track, s, side)
		if slot == PLAYER_SLOT then
			placePlayer(Vector3.new(x, y + RADIUS + 0.2, z), heading)
			me = Race.new(world.track.length)
			me.s, index = s, nil
		else
			profile += 1
			local who = Bot.roster[profile]
			local driver = Bot.new(who, Bot.difficulties[difficultyId], roll)
			driver.x, driver.y, driver.z, driver.yaw = x, y, z, heading
			local color = Palette[who.color]
			local model = KartModel.new({
				body = color,
				critter = color:Lerp(Palette.cream, 0.35),
				tuft = TUFTS[profile],
			})
			model.model:PivotTo(CFrame.new(x, y + RADIUS, z) * CFrame.Angles(0, heading, 0))
			local racer = Race.new(world.track.length)
			racer.s = s
			table.insert(bots, { driver = driver, kart = model, racer = racer, name = who.name })
			table.insert(colors, color)
		end
	end
	hud.setTrack(world.track, colors)
end

local function startRace(map: string, difficulty: string)
	mapId, difficultyId = map, difficulty
	setup()
	ball.Anchored = true
	phase, timer, gasSince, stumble, rescue, lost = "countdown", -3.5, nil, 0, 0, 0
	hud.show("race")
end

local function openMenu()
	phase = "menu"
	ball.Anchored = true
	hud.show("menu")
end

hud.onStart = startRace
hud.onAgain = function()
	startRace(mapId, difficultyId)
end
hud.onMenu = openMenu
UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and (input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect) then
		openMenu()
	end
end)

local function go()
	phase = "race"
	ball.Anchored = false
	-- Gas pressed in the last half second launches; far too early stumbles.
	local held = gasSince and -gasSince
	if held and held <= 0.5 then
		Boost.apply(boost, 1, 0.3)
	elseif held and held > 1.5 then
		stumble = 0.8
	end
end

local function finish()
	phase = "results"
	local rows = { { name = "Pip (you)", time = timer } }
	for _, rival in bots do
		local time = rival.racer.finishTime
		if not time then
			local left = Race.LAPS * world.track.length - Race.progress(rival.racer)
			time = timer + left / math.max(rival.driver.speed, 50)
		end
		table.insert(rows, { name = rival.name, time = time })
	end
	table.sort(rows, function(a, b)
		return a.time < b.time
	end)
	hud.results(rows)
end

local function startRescue()
	rescue, lost = 2.5, 0
	local x, y, z, heading = Track.point(world.track, me.s, 0)
	rescueAt = Vector3.new(x, y + RADIUS + 0.5, z)
	ball.Anchored = true
	placePlayer(rescueAt + Vector3.yAxis * 12, heading)
	balloon.Parent = workspace
end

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
	if hit and hit.Instance:GetAttribute("Boost") then
		Boost.apply(boost, Config.boostPad.duration, Config.boostPad.strength)
	end

	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - normal * heading:Dot(normal)).Unit
	local right = forward:Cross(normal).Unit

	-- Read the real velocity back so wall hits slow the kart.
	local velocity = ball.AssemblyLinearVelocity
	forwardSpeed = velocity:Dot(forward)

	local wasDrifting = drift.direction ~= 0
	local reward =
		Drift.step(drift, Config.drift, input.drift, input.steer, forwardSpeed, grounded, dt, surface.drift)
	if reward then
		Boost.apply(boost, reward.duration, reward.strength)
	end
	if not wasDrifting and drift.direction ~= 0 then
		hop = 1
	end

	local target = Physics.yawRate(Config.kart, Config.drift, input.steer, forwardSpeed, drift.direction)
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
		if stumble > 0 then
			throttle = 0
		end
		forwardSpeed = Physics.forward(Config.kart, surface, forwardSpeed, throttle, boost.strength, dt)
		-- The small push along -normal keeps the ball on the ground over crests.
		ball.AssemblyLinearVelocity = forward * forwardSpeed + right * lateral - normal * 2
	end

	stumble = math.max(0, stumble - dt)
	Boost.step(boost, dt)
	visualNormal = visualNormal:Lerp(normal, 1 - math.exp(-10 * dt)).Unit
end

-- Karts shove each other apart.
local function bump()
	for i, a in bots do
		local first = a.driver
		for j = i + 1, #bots do
			local second = bots[j].driver
			local dx, dz = second.x - first.x, second.z - first.z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < 6 and distance > 0.01 then
				local push = (6 - distance) / 2 / distance
				first.x, first.z = first.x - dx * push, first.z - dz * push
				second.x, second.z = second.x + dx * push, second.z + dz * push
			end
		end
		local away = Vector3.new(first.x - ball.Position.X, 0, first.z - ball.Position.Z)
		if
			away.Magnitude < 5.5
			and away.Magnitude > 0.01
			and math.abs(first.y + RADIUS - ball.Position.Y) < 6
		then
			local overlap = 5.5 - away.Magnitude
			first.x += away.Unit.X * overlap
			first.z += away.Unit.Z * overlap
			if not ball.Anchored then
				ball.AssemblyLinearVelocity -= away.Unit * overlap * 3
			end
		end
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	if phase == "menu" then
		return
	end
	local input = Input.read()

	if phase == "countdown" then
		timer += dt
		gasSince = if input.throttle > 0 then gasSince or timer else nil
		if timer >= 0 then
			timer = 0
			go()
		end
		return
	end

	timer += dt
	if phase == "results" then
		input = { throttle = 0, steer = 0, drift = false, reset = false }
	end
	if phase == "race" and input.reset and rescue <= 0 then
		startRescue()
	end
	drivePlayer(input, dt)

	local nearest, s, side = Track.locate(world.track, ball.Position.X, ball.Position.Z, index)
	index = nearest
	if rescue <= 0 then
		Race.update(me, s, timer)
		-- Off the road for more than a moment: call the balloon.
		local road = world.track.samples[nearest].y
		local off = math.abs(side) > world.track.width / 2 + Maps[mapId].shoulder + 6
		lost = if off or ball.Position.Y < road - 10 then lost + dt else 0
		if lost > 0.6 then
			startRescue()
		end
	end

	for _, rival in bots do
		local gap = Race.progress(me) - Race.progress(rival.racer)
		local botS = Bot.step(rival.driver, Track, Physics, Config, world.track, world.blocks, gap, roll, dt)
		Race.update(rival.racer, botS, timer)
	end
	bump()

	if phase == "race" and me.finishTime then
		finish()
	end
end)

local camera = workspace.CurrentCamera

local function place(): number
	local result = 1
	for _, rival in bots do
		if Race.ahead(rival.racer, me) then
			result += 1
		end
	end
	return result
end

RunService:BindToRenderStep("KartView", Enum.RenderPriority.Camera.Value, function(dt: number)
	if not world then
		return
	end
	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - visualNormal * heading:Dot(visualNormal)).Unit
	slide += (-drift.direction * 0.25 - slide) * (1 - math.exp(-8 * dt))
	hop = math.max(0, hop - dt * 4)

	local position = ball.Position + Vector3.yAxis * math.sin(hop * math.pi) * 0.6
	kart.model:PivotTo(CFrame.lookAlong(position, forward, visualNormal) * CFrame.Angles(0, slide, 0))
	balloon.Position = position + Vector3.yAxis * 9

	local tier = if drift.direction ~= 0 then Drift.tier(Config.drift, drift.charge) else 0
	kart.setSparks(if drift.direction ~= 0 then tier else nil)
	kart.setTerrain(if math.abs(forwardSpeed) > 8 then terrain else nil)

	hud.moveDot(1, ball.Position.X, ball.Position.Z)
	for i, rival in bots do
		local driver = rival.driver
		local at = Vector3.new(driver.x, driver.y + RADIUS, driver.z)
		local ease = 1 - math.exp(-20 * dt)
		rival.kart.model:PivotTo(
			rival.kart.model:GetPivot():Lerp(CFrame.new(at) * CFrame.Angles(0, driver.yaw, 0), ease)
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
		camera.CFrame =
			CFrame.lookAt(ball.Position + behind + Vector3.yAxis * 8, ball.Position + Vector3.yAxis * 2)
	end
	local fov = if boost.strength > 0 then 82 else 70
	camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-6 * dt))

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
	elseif phase == "race" then
		local sample = world.track.samples[index or 1]
		if timer < 0.8 then
			banner = "GO!"
		elseif forwardSpeed > 10 and -math.sin(yaw) * sample.tx - math.cos(yaw) * sample.tz < -0.3 then
			banner = "Wrong way!"
		end
	end
	hud.update({
		place = place(),
		lap = math.min(me.lap + 1, Race.LAPS),
		laps = Race.LAPS,
		time = math.max(timer, 0),
		speed = forwardSpeed,
		tier = tier,
		banner = banner,
	})
end)

setup()
openMenu()
