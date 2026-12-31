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
local Items = require(Shared:WaitForChild("Items"))
local Palette = require(Shared:WaitForChild("Palette"))

local Input = require(script:WaitForChild("Input"))
local KartModel = require(script:WaitForChild("KartModel"))
local Hud = require(script:WaitForChild("Hud"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local ItemView = require(script:WaitForChild("ItemView"))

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

local kart = KartModel.new(nil, true)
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
local knock = Vector3.zero -- velocity from being bumped, fades out
local shake = 0
local items, itemView = nil, nil
local mine = Items.record()
local spin, spinTime = 0, 1 -- the player's spin-out: time left and full length
local itemHeld = false -- so one press uses one item
local standing = 1 -- the player's place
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
			table.insert(bots, {
				driver = driver,
				kart = model,
				racer = racer,
				name = who.name,
				hop = 0,
				record = Items.record(),
				wait = nil :: number?,
			})
			table.insert(colors, color)
		end
	end
	hud.setTrack(world.track, colors)
	if itemView then
		itemView.destroy()
	end
	items, itemView = Items.new(Track, world.track, Maps[mapId].boxes), ItemView.new()
	mine, standing = Items.record(), PLAYER_SLOT
end

local function startRace(map: string, difficulty: string)
	mapId, difficultyId = map, difficulty
	paused = false
	setup()
	ball.Anchored = true
	phase, timer, gasSince, stumble, rescue, lost = "countdown", -3.5, nil, 0, 0, 0
	hud.show("race")
end

local function togglePause()
	if phase ~= "race" and phase ~= "countdown" then
		return
	end
	paused = not paused
	if paused then
		stored = ball.AssemblyLinearVelocity
		ball.Anchored = true
		hud.show("paused")
	else
		-- The countdown and the rescue balloon keep the ball anchored.
		ball.Anchored = phase == "countdown" or rescue > 0
		if not ball.Anchored then
			ball.AssemblyLinearVelocity = stored
		end
		hud.show("race")
	end
end

local function openMenu()
	paused = false
	phase = "menu"
	ball.Anchored = true
	hud.show("menu")
end

hud.onStart = startRace
hud.onAgain = function()
	startRace(mapId, difficultyId)
end
hud.onMenu = openMenu
hud.onPause = togglePause
UserInputService.InputBegan:Connect(function(input, handled)
	if handled then
		return
	end
	-- Esc and Start belong to Roblox's own menu.
	if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
		openMenu()
	elseif input.KeyCode == Enum.KeyCode.P or input.KeyCode == Enum.KeyCode.DPadUp then
		togglePause()
	end
end)

local function go()
	phase = "race"
	ball.Anchored = false
	-- Gas pressed in the last half second launches; far too early stumbles.
	local held = gasSince and -gasSince
	if held and held <= 0.5 then
		Boost.apply(boost, 1.2, 0.35)
	elseif held and held > 1.5 then
		stumble = 0.8
	end
	for _, rival in bots do
		if roll() > rival.driver.profile.mistakes * 0.4 then
			Bot.boost(rival.driver, 0.6 + roll() * 0.6, 0.3)
		end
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
	local velocity = ball.AssemblyLinearVelocity - knock
	forwardSpeed = velocity:Dot(forward)

	local wasDrifting = drift.direction ~= 0
	-- Spinning out ends a drift with no reward, like rough ground does.
	local allowed = surface.drift ~= false and spin <= 0
	local reward =
		Drift.step(drift, Config.drift, input.drift, input.steer, forwardSpeed, grounded, dt, allowed)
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
		if stumble > 0 or spin > 0 then
			throttle = 0
		end
		if spin > 0 then
			forwardSpeed = math.min(forwardSpeed, Config.kart.topSpeed * 0.35)
			boost = Boost.new()
		end
		forwardSpeed = Physics.forward(Config.kart, surface, forwardSpeed, throttle, boost.strength, dt)
		-- The small push along -normal keeps the ball on the ground over crests.
		ball.AssemblyLinearVelocity = forward * forwardSpeed + right * lateral - normal * 2 + knock
		knock *= math.exp(-Config.bump.decay * dt)
	end

	stumble = math.max(0, stumble - dt)
	spin = math.max(0, spin - dt)
	Boost.step(boost, dt)
	visualNormal = visualNormal:Lerp(normal, 1 - math.exp(-10 * dt)).Unit
end

local function velocityOf(driver): (number, number)
	return -math.sin(driver.yaw) * driver.speed + driver.knockX,
		-math.cos(driver.yaw) * driver.speed + driver.knockZ
end

-- Sends a bot flying along (x, z) after a hard hit.
local function throwBot(rival, x: number, z: number)
	rival.driver.knockX += x
	rival.driver.knockZ += z
	rival.driver.speed *= 0.9
	rival.hop = 1
end

-- Karts push apart when they touch, and bounce off each other when they hit fast.
local function bump()
	for i, a in bots do
		local first = a.driver
		for j = i + 1, #bots do
			local second = bots[j].driver
			local avx, avz = velocityOf(first)
			local bvx, bvz = velocityOf(second)
			local nx, nz, overlap =
				Physics.overlap(Config.bump, first.x, first.z, first.yaw, second.x, second.z, second.yaw)
			if nx then
				first.x, first.z = first.x - nx * overlap / 2, first.z - nz * overlap / 2
				second.x, second.z = second.x + nx * overlap / 2, second.z + nz * overlap / 2
				local throw = Physics.bump(Config.bump, nx, nz, bvx - avx, bvz - avz)
				if throw > 0 then
					throwBot(a, -nx * throw, -nz * throw)
					throwBot(bots[j], nx * throw, nz * throw)
				end
			end
		end

		if ball.Anchored or math.abs(first.y + RADIUS - ball.Position.Y) >= 6 then
			continue
		end
		local vx, vz = velocityOf(first)
		local velocity = ball.AssemblyLinearVelocity
		local nx, nz, overlap =
			Physics.overlap(Config.bump, first.x, first.z, first.yaw, ball.Position.X, ball.Position.Z, yaw)
		if nx then
			local normal = Vector3.new(nx, 0, nz)
			first.x, first.z = first.x - nx * overlap / 2, first.z - nz * overlap / 2
			ball.CFrame += normal * overlap / 2
			local throw = Physics.bump(Config.bump, nx, nz, velocity.X - vx, velocity.Z - vz)
			if throw > 0 then
				throwBot(a, -nx * throw, -nz * throw)
				knock += normal * throw
				ball.AssemblyLinearVelocity += normal * throw
				hop, shake = 1, 0.35
			end
		end
	end
end

local function place(): number
	local result = 1
	for _, rival in bots do
		if Race.ahead(rival.racer, me) then
			result += 1
		end
	end
	return result
end

-- Entity 1 is the player; bot i is entity i + 1.
local function runItems(pressed: boolean, dt: number)
	local position = ball.Position
	standing = place()
	local entities = {
		{
			-- Out of reach while the balloon carries you or after the finish.
			x = position.X,
			y = if rescue > 0 or phase ~= "race" then 1e6 else position.Y - RADIUS,
			z = position.Z,
			yaw = yaw,
			speed = forwardSpeed,
			place = standing,
			record = mine,
		},
	}
	for i, rival in bots do
		local driver = rival.driver
		local rank = 1
		if Race.ahead(me, rival.racer) then
			rank += 1
		end
		for _, other in bots do
			if Race.ahead(other.racer, rival.racer) then
				rank += 1
			end
		end
		entities[i + 1] = {
			x = driver.x,
			y = if rival.racer.finishTime then 1e6 else driver.y,
			z = driver.z,
			yaw = driver.yaw,
			speed = driver.speed,
			place = rank,
			record = rival.record,
		}
	end

	if pressed and not itemHeld and spin <= 0 and phase == "race" and rescue <= 0 then
		if Items.use(items, Config.items, 1, entities[1]) == "berry" then
			Boost.apply(boost, Config.items.berry.duration, Config.items.berry.strength)
		end
	end
	itemHeld = pressed

	-- Bots wait a moment, then use what they hold.
	for i, rival in bots do
		local record, driver = rival.record, rival.driver
		if record.held and record.ready <= 0 and driver.spin <= 0 and not rival.racer.finishTime then
			if not rival.wait then
				local window = driver.difficulty.itemWait
				rival.wait = (window[1] + (window[2] - window[1]) * roll()) * (driver.profile.patience or 1)
			end
			rival.wait -= dt
			if rival.wait <= 0 then
				rival.wait = nil
				if Items.use(items, Config.items, i + 1, entities[i + 1]) == "berry" then
					Bot.boost(driver, Config.items.berry.duration, Config.items.berry.strength)
				end
			end
		end
	end

	for _, event in Items.step(items, Track, world.track, Config.items, entities, roll, dt) do
		if event.kind == "hit" then
			if event.who == 1 then
				spin, spinTime, shake = event.spin, event.spin, 0.4
			else
				bots[event.who - 1].driver.spin = event.spin
			end
		end
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	if phase == "menu" or paused then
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
		input = { throttle = 0, steer = 0, drift = false, reset = false, item = false }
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
		local botS = Bot.step(rival.driver, Track, Physics, Config, world.track, world.course, gap, roll, dt)
		Race.update(rival.racer, botS, timer)
	end
	bump()
	runItems(input.item, dt)

	if phase == "race" and me.finishTime then
		finish()
	end
end)

local camera = workspace.CurrentCamera

RunService:BindToRenderStep("KartView", Enum.RenderPriority.Camera.Value, function(dt: number)
	-- While paused everything on screen holds still.
	if not world or paused then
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
	local records, places = { mine }, { kart.model:GetPivot().Position }
	for i, rival in bots do
		records[i + 1], places[i + 1] = rival.record, rival.kart.model:GetPivot().Position
	end
	itemView.update(items, records, places, dt)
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
			* (if hud.calm then 0 else shake * 3)
		camera.CFrame = CFrame.lookAt(
			ball.Position + behind + Vector3.yAxis * 8 + jolt,
			ball.Position + Vector3.yAxis * 2
		)
	end
	-- The view widens a little with speed and a lot on a boost.
	local rush = if phase == "race" and boost.strength > 0 and not hud.calm then boost.strength else 0
	local fov = 70
	if phase == "race" and not hud.calm then
		fov += 8 * math.clamp(forwardSpeed / Config.kart.topSpeed, 0, 1)
	end
	if rush > 0 then
		fov += 12 + rush * 40
	end
	camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-(if rush > 0 then 12 else 4) * dt))
	hud.rush(rush)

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
		item = mine.held,
		rolling = mine.ready > 0,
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
