-- Flat test arena. The kart starts at the south end (+Z) facing north (-Z).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Shared.Palette)

local Arena = {}

local WIDTH, LENGTH = 400, 800

local function part(
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	className: string?
): BasePart
	local p = Instance.new(className or "Part") :: BasePart
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A thin painted patch the kart drives over. Read by the client's ground ray.
local function patch(parent: Instance, x: number, z: number, size: Vector2, color: Color3): BasePart
	local p = part(parent, Vector3.new(size.X, 0.2, size.Y), CFrame.new(x, 0.1, z), color)
	p.CanCollide = false
	return p
end

function Arena.build()
	local model = Instance.new("Model")
	model.Name = "Arena"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	part(model, Vector3.new(WIDTH, 4, LENGTH), CFrame.new(0, -2, 0), Palette.pistachio)

	for _, side in { -1, 1 } do
		part(model, Vector3.new(4, 10, LENGTH), CFrame.new(side * (WIDTH / 2 + 2), 5, 0), Palette.blush)
		part(model, Vector3.new(WIDTH + 8, 10, 4), CFrame.new(0, 5, side * (LENGTH / 2 + 2)), Palette.blush)
	end

	for _, z in { 220, 150 } do
		local pad = patch(model, 0, z, Vector2.new(18, 16), Palette.bubblegum)
		pad.Material = Enum.Material.Neon
		pad:SetAttribute("Boost", true)
	end

	patch(model, -100, 120, Vector2.new(90, 120), Palette.apricot):SetAttribute("Surface", "sand")
	patch(model, 100, 120, Vector2.new(90, 120), Palette.sky):SetAttribute("Surface", "ice")
	patch(model, -100, -60, Vector2.new(70, 90), Palette.cocoa):SetAttribute("Surface", "mud")

	-- Posts to drift around.
	for index, position in
		{ Vector2.new(0, 40), Vector2.new(60, -40), Vector2.new(-30, -130), Vector2.new(90, 220) }
	do
		local height = 10 + index
		local post = part(
			model,
			Vector3.new(height, 7, 7),
			CFrame.new(position.X, height / 2, position.Y) * CFrame.Angles(0, 0, math.rad(90)),
			if index % 2 == 0 then Palette.lavender else Palette.butter
		);
		(post :: Part).Shape = Enum.PartType.Cylinder
	end

	-- Hill at the far end: ramp up, flat top, ramp down.
	local ramp = Vector3.new(100, 12, 70)
	part(model, ramp, CFrame.new(0, 6, -195) * CFrame.Angles(0, math.pi, 0), Palette.mint, "WedgePart")
	part(model, Vector3.new(100, 12, 40), CFrame.new(0, 6, -250), Palette.mint)
	part(model, ramp, CFrame.new(0, 6, -305), Palette.mint, "WedgePart")

	model.Parent = workspace
end

return Arena
