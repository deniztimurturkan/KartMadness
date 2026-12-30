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

function KartModel.new()
	local model = Instance.new("Model")
	model.Name = "Kart"

	-- The root sits where the ball's centre is, 2 studs above the ground.
	local function add(size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.CFrame = offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = model
		return p
	end

	local root = add(Vector3.one, CFrame.identity, Palette.cream)
	root.Transparency = 1
	model.PrimaryPart = root

	add(Vector3.new(4.4, 1.2, 6), CFrame.new(0, -0.6, 0), Palette.apricot)
	add(
		Vector3.new(1.2, 4.4, 4.4),
		CFrame.new(0, -0.6, -3) * CFrame.Angles(0, 0, math.pi / 2),
		Palette.apricot,
		Enum.PartType.Cylinder
	)
	for _, chip in { Vector3.new(-1.2, 0.05, -2), Vector3.new(1.3, 0.05, -3.4), Vector3.new(0.2, 0.05, -4) } do
		add(Vector3.one * 0.7, CFrame.new(chip), Palette.cocoa, Enum.PartType.Ball)
	end
	for _, x in { -2.6, 2.6 } do
		for _, z in { -2.4, 2.2 } do
			add(Vector3.new(1, 2, 2), CFrame.new(x, -1, z), Palette.plum, Enum.PartType.Cylinder)
		end
	end

	-- Pip
	add(Vector3.one * 2.8, CFrame.new(0, 1.2, 0.8), Palette.cream, Enum.PartType.Ball)
	for _, side in { -1, 1 } do
		add(Vector3.one * 0.8, CFrame.new(side * 0.8, 2.5, 0.8), Palette.cream, Enum.PartType.Ball)
		add(Vector3.one * 0.35, CFrame.new(side * 0.5, 1.5, -0.5), Palette.ink, Enum.PartType.Ball)
		add(Vector3.one * 0.45, CFrame.new(side * 0.95, 1, -0.35), Palette.blush, Enum.PartType.Ball)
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
		local style = if tier then TIERS[tier] else nil
		for index, emitter in sparks do
			local star = sparkles[index]
			emitter.Enabled = style ~= nil
			star.Enabled = style ~= nil and style.sparkles > 0
			if style then
				local color = ColorSequence.new(SPARK_COLORS[tier])
				emitter.Color, star.Color = color, color
				emitter.Rate, star.Rate = style.rate, style.sparkles
				emitter.Size = NumberSequence.new(style.size, 0)
				emitter.Speed = NumberRange.new(style.speed * 0.6, style.speed)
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
		local style = if name then TERRAIN[name] else nil
		for _, puff in dust do
			puff.Enabled = style ~= nil
			if style then
				puff.Texture = style.texture
				puff.Color = ColorSequence.new(style.colors[1], style.colors[2])
				puff.Rate = style.rate
				puff.Size = NumberSequence.new(style.size, 0.2)
				puff.Speed = NumberRange.new(style.speed * 0.5, style.speed)
				puff.Acceleration = Vector3.new(0, -style.fall, 0)
			end
		end
	end

	model.Parent = workspace
	return kart
end

return KartModel
