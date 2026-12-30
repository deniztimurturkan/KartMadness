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

-- body: kart color. critter: the driver's color. tuft: what sits on the driver's head.
function KartModel.new(style: { body: Color3, critter: Color3, tuft: string }?)
	local look = style or { body = Palette.apricot, critter = Palette.cream, tuft = "ears" }
	local model = Instance.new("Model")
	model.Name = "Kart"

	-- The root sits where the ball's centre is, 2 studs above the ground.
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
		p.Parent = model
		return p
	end
	local function ball(diameter: number, position: Vector3, color: Color3)
		return add(Vector3.one * diameter, CFrame.new(position), color, Enum.PartType.Ball)
	end

	local root = add(Vector3.one, CFrame.identity, Palette.cream)
	root.Transparency = 1
	model.PrimaryPart = root

	local trim = look.body:Lerp(Palette.cream, 0.55)
	local across = CFrame.Angles(0, math.pi / 2, 0)
	add(Vector3.new(4.4, 1.2, 6), CFrame.new(0, -0.6, 0), look.body)
	-- rounded nose, tail bumper and side pods
	add(Vector3.new(4.4, 1.3, 1.3), CFrame.new(0, -0.6, -3), trim, Enum.PartType.Cylinder)
	add(Vector3.new(4.8, 1, 1), CFrame.new(0, -0.8, 3.1), Palette.plum, Enum.PartType.Cylinder)
	for _, side in { -1, 1 } do
		add(
			Vector3.new(3.4, 1.1, 1.1),
			CFrame.new(side * 2.2, -0.5, 0) * across,
			trim,
			Enum.PartType.Cylinder
		)
	end
	add(Vector3.new(3, 1.6, 0.8), CFrame.new(0, 0.6, 2.2), trim)
	add(
		Vector3.new(0.3, 1.4, 1.4),
		CFrame.new(0, 0.6, -1.1) * across * CFrame.Angles(0, 0, -0.5),
		Palette.plum,
		Enum.PartType.Cylinder
	)
	for _, chip in { Vector3.new(-1.2, 0.05, -2), Vector3.new(1.3, 0.05, -2.4), Vector3.new(0.2, 0.05, -1.8) } do
		ball(0.6, chip, Palette.cocoa)
	end
	for _, x in { -2.6, 2.6 } do
		for _, z in { -2.4, 2.2 } do
			add(Vector3.new(1, 2.1, 2.1), CFrame.new(x, -1, z), Palette.plum, Enum.PartType.Cylinder)
			add(Vector3.new(1.15, 0.9, 0.9), CFrame.new(x, -1, z), Palette.cream, Enum.PartType.Cylinder)
		end
	end

	-- the driver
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

	local sparks, sparkles, dust = {}, {}, {}
	for _, x in { -2.6, 2.6 } do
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
