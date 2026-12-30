-- Placeholder Biscuit Buggy with Pip, built from simple shapes. Front is -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Shared.Palette)

local KartModel = {}

local SPARK_COLORS = { Palette.mint, Palette.butter, Palette.bubblegum }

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

	local sparks = {}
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
	end

	local kart = { model = model }

	-- tier 0 hides the sparks.
	function kart.setSparks(tier: number)
		for _, emitter in sparks do
			emitter.Enabled = tier > 0
			if tier > 0 then
				emitter.Color = ColorSequence.new(SPARK_COLORS[tier])
			end
		end
	end

	model.Parent = workspace
	return kart
end

return KartModel
