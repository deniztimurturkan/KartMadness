-- Placeholder Biscuit Buggy with Pip, built from simple shapes. Front is -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Shared.Palette)

local KartModel = {}

local SPARK_COLORS = {
	[0] = Palette.cream,
	[1] = Palette.mint,
	[2] = Palette.butter,
	[3] = Palette.bubblegum,
}
-- Each drift tier throws more and bigger sparks, plus more sparkles.
local TIERS = {
	[0] = { rate = 18, size = 0.25, speed = 5, sparkles = 0 }, -- drifting, no level yet
	[1] = { rate = 35, size = 0.4, speed = 8, sparkles = 0 },
	[2] = { rate = 70, size = 0.6, speed = 11, sparkles = 14 },
	[3] = { rate = 130, size = 0.85, speed = 15, sparkles = 35 },
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
-- What the rear wheels kick up on each surface. fall is downward acceleration.
local TERRAIN = {
	road = {
		colors = { Palette.pistachio, Palette.cream },
		texture = SMOKE,
		rate = 12,
		size = 0.9,
		speed = 3,
		fall = 0,
	},
	sand = {
		colors = { Palette.apricot, Palette.peach },
		texture = SMOKE,
		rate = 45,
		size = 1.6,
		speed = 6,
		fall = 6,
	},
	mud = {
		colors = { Palette.cocoa, Palette.cocoa },
		texture = SMOKE,
		rate = 40,
		size = 0.9,
		speed = 12,
		fall = 45,
	},
	ice = {
		colors = { Palette.cream, Palette.sky },
		texture = STAR,
		rate = 30,
		size = 0.8,
		speed = 5,
		fall = 4,
	},
}

local WHEEL_RADIUS = 1.1
local ACROSS = CFrame.Angles(0, math.pi / 2, 0)

-- body: kart color. critter: the driver's color. tuft: what sits on the driver's head.
-- Every piece is its own named model.
function KartModel.new(style: { body: Color3, critter: Color3, tuft: string, kart: string? }?)
	local look = style or { body = Palette.apricot, critter = Palette.cream, tuft = "ears" }
	local model = Instance.new("Model")
	model.Name = "Kart"

	local function outline(target: Instance)
		local line = Instance.new("Highlight")
		line.FillTransparency = 1
		line.OutlineColor = Palette.plum
		line.DepthMode = Enum.HighlightDepthMode.Occluded
		line.Parent = target
	end

	local function group(name: string): Model
		local made = Instance.new("Model")
		made.Name = name
		made.Parent = model
		return made
	end

	-- The root sits where the ball's centre is, 2 studs above the ground.
	local parent: Instance = model
	local function add(size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.CFrame = offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
	local function ball(diameter: number, position: Vector3, color: Color3)
		return add(Vector3.one * diameter, CFrame.new(position), color, Enum.PartType.Ball)
	end

	local root = add(Vector3.one, CFrame.identity, Palette.cream)
	root.Transparency = 1
	model.PrimaryPart = root

	local trim = look.body:Lerp(Palette.cream, 0.55)

	parent = group("Chassis")
	add(Vector3.new(4, 1.1, 5.8), CFrame.new(0, -0.6, 0), look.body)
	for _, side in { -1, 1 } do
		add(Vector3.new(3.2, 1.1, 1.1), CFrame.new(side * 2, -0.5, 0) * ACROSS, trim, Enum.PartType.Cylinder)
	end
	for _, chip in { Vector3.new(-1.2, 0.05, -2), Vector3.new(1.3, 0.05, -2.4), Vector3.new(0.2, 0.05, -1.8) } do
		ball(0.6, chip, Palette.cocoa)
	end

	-- What makes each kart itself.
	local shape = look.kart
	if shape == "cloud" then
		for _, puff in
			{
				Vector3.new(-2, 0.1, -2.2),
				Vector3.new(2, 0.1, -2.2),
				Vector3.new(-2.1, 0.2, 2.4),
				Vector3.new(2.1, 0.2, 2.4),
				Vector3.new(0, 0, -3),
			}
		do
			ball(1.7, puff, Palette.cream)
		end
	elseif shape == "jelly" then
		add(Vector3.new(4.6, 1.9, 1.9), CFrame.new(0, -0.3, -1.6), look.body, Enum.PartType.Cylinder)
		for _, side in { -1, 1 } do
			ball(1.9, Vector3.new(side * 2.2, -0.3, -1.6), look.body)
			ball(0.5, Vector3.new(side * 1.4, 0.7, -2), Palette.cream) -- shine
		end
	elseif shape == "waffle" then
		for i = -1, 1 do
			add(Vector3.new(0.3, 0.35, 5.6), CFrame.new(i * 1.2, 0.05, 0), Palette.apricot)
			add(Vector3.new(3.9, 0.35, 0.3), CFrame.new(0, 0.06, i * 1.6 - 0.4), Palette.apricot)
		end
		add(Vector3.new(1.2, 0.8, 1.2), CFrame.new(0, 0.5, -2), Palette.butter)
	elseif shape == "cupcake" then
		for level, size in { 2.6, 2, 1.3 } do
			ball(
				size,
				Vector3.new(0, level * 0.75, 2.9),
				if level == 2 then Palette.cream else Palette.bubblegum
			)
		end
		ball(0.7, Vector3.new(0, 3, 2.9), Palette.flash)
		for i = -2, 2 do
			add(Vector3.new(0.35, 1, 5.6), CFrame.new(i * 0.95, -0.65, 0), Palette.cocoa)
		end
	elseif shape == "star" then
		for turn = 0, 1 do
			local gem = add(
				Vector3.new(2, 2, 0.4),
				CFrame.new(0, 2, 3.1) * CFrame.Angles(0, 0, turn * math.pi / 4),
				Palette.butter
			)
			gem.Material = Enum.Material.Neon
		end
		for _, side in { -1, 1 } do
			add(Vector3.new(0.4, 1.8, 0.8), CFrame.new(side * 1.6, 0.6, 3), Palette.lavender)
			add(
				Vector3.new(0.3, 0.6, 3.4),
				CFrame.new(side * 3, 0.5, 1.4) * CFrame.Angles(0, side * 0.15, 0),
				Palette.butter
			)
		end
	end

	parent = group("FrontBumper")
	add(Vector3.new(4.6, 1.1, 1.1), CFrame.new(0, -0.7, -3.3), trim, Enum.PartType.Cylinder)
	for _, side in { -1, 1 } do
		ball(0.8, Vector3.new(side * 1.5, -0.1, -3.1), Palette.butter) -- headlights
	end

	parent = group("RearBumper")
	add(Vector3.new(5, 0.9, 0.9), CFrame.new(0, -0.8, 3.3), Palette.plum, Enum.PartType.Cylinder)
	for _, side in { -1, 1 } do
		add(
			Vector3.new(1.4, 0.6, 0.6),
			CFrame.new(side * 1.2, -0.1, 3.4) * CFrame.Angles(0, math.pi / 2, 0),
			Palette.lavender,
			Enum.PartType.Cylinder
		) -- exhausts
	end

	parent = group("Seat")
	add(Vector3.new(3, 1.6, 0.7), CFrame.new(0, 0.6, 2.2), trim)

	parent = group("SteeringWheel")
	add(
		Vector3.new(0.3, 1.4, 1.4),
		CFrame.new(0, 0.6, -1.1) * ACROSS * CFrame.Angles(0, 0, -0.5),
		Palette.plum,
		Enum.PartType.Cylinder
	)
	add(Vector3.new(0.25, 0.25, 1.2), CFrame.new(0, 0.2, -1.4) * CFrame.Angles(0.6, 0, 0), Palette.cocoa)

	local wheels = {}
	for _, spot in
		{
			{ name = "WheelFrontLeft", x = -2.9, z = -2.4, front = true },
			{ name = "WheelFrontRight", x = 2.9, z = -2.4, front = true },
			{ name = "WheelRearLeft", x = -2.9, z = 2.3, front = false },
			{ name = "WheelRearRight", x = 2.9, z = 2.3, front = false },
		}
	do
		local wheel = group(spot.name)
		parent = wheel
		local centre = CFrame.new(spot.x, -0.95, spot.z)
		local hub = add(Vector3.one * 0.4, centre, Palette.plum)
		hub.Transparency = 1
		wheel.PrimaryPart = hub
		local outer = math.sign(spot.x)
		add(Vector3.new(1.2, 2.2, 2.2), centre, Palette.plum, Enum.PartType.Cylinder) -- tyre
		add(
			Vector3.new(0.2, 1.4, 1.4),
			centre * CFrame.new(outer * 0.62, 0, 0),
			Palette.cream,
			Enum.PartType.Cylinder
		) -- rim
		for spoke = 0, 1 do
			add(
				Vector3.new(0.15, 1.3, 0.25),
				centre * CFrame.new(outer * 0.75, 0, 0) * CFrame.Angles(spoke * math.pi / 2, 0, 0),
				look.body
			)
		end
		ball(0.45, (centre * CFrame.new(outer * 0.75, 0, 0)).Position, Palette.butter)
		for tread = 0, 7 do
			add(
				Vector3.new(1.3, 0.2, 0.35),
				centre * CFrame.Angles(tread * math.pi / 4, 0, 0) * CFrame.new(0, WHEEL_RADIUS, 0),
				Palette.cocoa
			)
		end
		-- The axle stays put while the wheel turns on it.
		parent = model
		add(
			Vector3.new(1.2, 0.35, 0.35),
			CFrame.new(spot.x - outer * 1, -0.95, spot.z),
			Palette.lavender,
			Enum.PartType.Cylinder
		)
		table.insert(wheels, { model = wheel, offset = centre, front = spot.front })
	end

	parent = group("Driver")
	ball(2.8, Vector3.new(0, 1.2, 0.8), look.critter)
	for _, side in { -1, 1 } do
		if look.tuft == "ears" then
			ball(0.8, Vector3.new(side * 0.8, 2.5, 0.8), look.critter)
		end
		ball(0.35, Vector3.new(side * 0.5, 1.5, -0.55), Palette.ink)
		ball(0.45, Vector3.new(side * 0.95, 1, -0.4), Palette.blush)
		ball(0.7, Vector3.new(side * 1.1, 0.5, -0.3), look.critter)
	end
	if look.tuft == "leaf" then
		add(
			Vector3.new(0.9, 0.25, 1.6),
			CFrame.new(0.3, 2.8, 0.8) * CFrame.Angles(0.3, 0.6, 0.4),
			Palette.pistachio
		)
	elseif look.tuft == "puff" then
		for i = -1, 1 do
			ball(0.9 - math.abs(i) * 0.2, Vector3.new(i * 0.6, 2.6, 0.8), Palette.cream)
		end
	elseif look.tuft == "cherry" then
		ball(0.8, Vector3.new(0, 2.8, 0.8), Palette.bubblegum)
	end

	-- One outline for the whole kart: each extra one costs frame rate.
	outline(model)

	local sparks, sparkles, dust = {}, {}, {}
	for _, x in { -2.9, 2.9 } do
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(x, -1.7, 2.8)
		attachment.Parent = root

		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = 60
		emitter.Lifetime = NumberRange.new(0.2, 0.4)
		emitter.Speed = NumberRange.new(6, 12)
		emitter.SpreadAngle = Vector2.new(35, 35)
		emitter.Size = NumberSequence.new(0.5, 0)
		emitter.LightEmission = 0.5
		emitter.Parent = attachment
		table.insert(sparks, emitter)

		local star = emitter:Clone()
		star.Texture = STAR
		star.Lifetime = NumberRange.new(0.4, 0.7)
		star.Speed = NumberRange.new(3, 7)
		star.SpreadAngle = Vector2.new(70, 70)
		star.Size = NumberSequence.new(1.2, 0)
		star.Parent = attachment
		table.insert(sparkles, star)

		local puff = Instance.new("ParticleEmitter")
		puff.Enabled = false
		puff.Lifetime = NumberRange.new(0.3, 0.6)
		puff.SpreadAngle = Vector2.new(30, 30)
		puff.Transparency = NumberSequence.new(0.2, 1)
		puff.Parent = attachment
		table.insert(dust, puff)
	end

	local kart = { model = model }

	local rolled = 0
	-- Call after moving the kart. steer: -1 left to 1 right.
	function kart.animate(speed: number, steer: number, dt: number)
		rolled = (rolled + speed * dt / WHEEL_RADIUS) % (math.pi * 2)
		local base = model:GetPivot()
		for _, wheel in wheels do
			local turned = if wheel.front then -steer * 0.45 else 0
			wheel.model:PivotTo(
				base * wheel.offset * CFrame.Angles(0, turned, 0) * CFrame.Angles(-rolled, 0, 0)
			)
		end
	end

	-- nil hides the sparks (not drifting).
	function kart.setSparks(tier: number?)
		local spark = if tier then TIERS[tier] else nil
		for index, emitter in sparks do
			local star = sparkles[index]
			emitter.Enabled = spark ~= nil
			star.Enabled = spark ~= nil and spark.sparkles > 0
			if spark then
				local color = ColorSequence.new(SPARK_COLORS[tier])
				emitter.Color, star.Color = color, color
				emitter.Rate, star.Rate = spark.rate, spark.sparkles
				emitter.Size = NumberSequence.new(spark.size, 0)
				emitter.Speed = NumberRange.new(spark.speed * 0.6, spark.speed)
			end
		end
	end

	-- nil turns the dust off (stopped or airborne).
	local current: string? = nil
	function kart.setTerrain(name: string?)
		if name == current then
			return
		end
		current = name
		local kick = if name then TERRAIN[name] else nil
		for _, puff in dust do
			puff.Enabled = kick ~= nil
			if kick then
				puff.Texture = kick.texture
				puff.Color = ColorSequence.new(kick.colors[1], kick.colors[2])
				puff.Rate = kick.rate
				puff.Size = NumberSequence.new(kick.size, 0.2)
				puff.Speed = NumberRange.new(kick.speed * 0.5, kick.speed)
				puff.Acceleration = Vector3.new(0, -kick.fall, 0)
			end
		end
	end

	model.Parent = workspace
	return kart
end

return KartModel
