-- Builds a track and its scenery from simple shapes. Everything is local to this player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Palette = require(ReplicatedStorage.Shared.Palette)
local Track = require(ReplicatedStorage.Shared.Track)
local Scenery = require(script.Parent.Scenery)
local Candy = require(ReplicatedStorage.Shared.Candy)
local CandyScenery = require(script.Parent.CandyScenery)

local MapBuilder = {}

local THEMES = {
	dunes = {
		-- A near-white road glares, so the dunes road is a warmer, deeper shade.
		road = Palette.peach:Lerp(Palette.cocoa, 0.18),
		shoulder = Palette.bubblegum,
		floor = Palette.apricot:Lerp(Palette.cocoa, 0.12),
		rail = Palette.blush,
		clock = 16.6,
		ambient = Color3.fromRGB(160, 125, 135),
		haze = Palette.blush,
		density = 0.28,
	},
	jungle = {
		road = Palette.peach,
		shoulder = Palette.pistachio,
		floor = Palette.mint,
		rail = Palette.cocoa,
		clock = 8.4,
		ambient = Color3.fromRGB(130, 155, 145),
		haze = Palette.mint,
		density = 0.34,
	},
	reef = {
		road = Palette.sky,
		shoulder = Palette.cream,
		floor = Palette.periwinkle,
		rail = Palette.lavender,
		clock = 7,
		ambient = Color3.fromRGB(140, 150, 185),
		haze = Palette.sky,
		density = 0.25,
	},
}

-- Softer, pinker light and ground for Sprinkle Dunes while the candy test is on.
local CANDY_THEME = {
	road = Color3.fromRGB(252, 206, 92),
	shoulder = Color3.fromRGB(224, 74, 112),
	floor = Color3.fromRGB(238, 160, 176),
	rail = Palette.blush,
	clock = 15.8, -- low afternoon sun, for long shadows
	ambient = Color3.fromRGB(150, 120, 145),
	haze = Color3.fromRGB(250, 212, 224),
	density = 0.3,
	softness = 0.2,
}

local function inside(range, fraction: number): boolean
	return range ~= nil and fraction >= range[1] and fraction <= range[2]
end

local function light(theme)
	-- A published place can carry its own glow and haze, which would stack on top of ours.
	for _, child in Lighting:GetChildren() do
		if child:IsA("PostEffect") or child:IsA("Atmosphere") then
			child:Destroy()
		end
	end

	Lighting.ClockTime = theme.clock
	Lighting.ShadowSoftness = theme.softness or 0.15
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = -0.35
	-- Shade is what makes shapes read, so the light that fills it in stays low and cool.
	local shade = theme.ambient:Lerp(Palette.plum, 0.35)
	Lighting.Ambient = shade:Lerp(Palette.ink, 0.35)
	Lighting.OutdoorAmbient = shade
	Lighting.EnvironmentDiffuseScale = 0.15
	Lighting.EnvironmentSpecularScale = 0.3

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "KartAtmosphere"
	atmosphere.Density = theme.density * 0.8
	atmosphere.Color = theme.haze
	atmosphere.Decay = theme.haze:Lerp(Palette.lavender, 0.5)
	atmosphere.Haze = 0.4
	atmosphere.Parent = Lighting

	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "KartColor"
	color.Saturation = 0.15
	color.Contrast = 0.12
	color.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "KartBloom"
	bloom.Intensity = 0.15
	bloom.Threshold = 2.4
	bloom.Parent = Lighting
end

-- candy: the prepared meshes, or nil if Roblox would not make them.
function MapBuilder.build(id: string, map, candy)
	local restyle = candy ~= nil and candy.full and id == Candy.section.map
	local theme = THEMES[id]
	if restyle then
		-- Only the test section gets the new road and verge; light and floor cover the whole map.
		theme = table.clone(theme)
		theme.floor, theme.clock, theme.softness = CANDY_THEME.floor, CANDY_THEME.clock, CANDY_THEME.softness
		theme.ambient, theme.haze, theme.density = CANDY_THEME.ambient, CANDY_THEME.haze, CANDY_THEME.density
	end
	local track = Track.new(map)
	local model = Instance.new("Model")
	model.Name = "Track"

	local make = Scenery.maker(model)
	local half = map.width / 2
	local outer = half + map.shoulder
	local floorTop = if map.tunnel then -52 else -5

	local n = track.count
	-- Half-width to the wall at each sample: narrow on the bridge and in the tunnel, tapered between.
	local edges = {}
	for i = 1, n do
		local narrow = 0
		for offset = -6, 6 do
			local fraction = ((i - 1 + offset) % n) / n
			if inside(map.tunnel, fraction) or inside(map.bridge, fraction) then
				narrow += 1 / 13
			end
		end
		edges[i] = outer + (half + 8 - outer) * narrow
	end
	for i, a in track.samples do
		local b = track.samples[i % n + 1]
		local fraction = (i - 1) / n
		local from, to = Vector3.new(a.x, a.y, a.z), Vector3.new(b.x, b.y, b.z)
		local middle = CFrame.lookAt((from + to) / 2, to)
		local length = (to - from).Magnitude
		local turn = math.abs((b.yaw - a.yaw + math.pi) % (2 * math.pi) - math.pi)
		local tunnel = inside(map.tunnel, fraction)
		local bridge = inside(map.bridge, fraction)
		local icy = false
		for _, range in map.ice do
			icy = icy or inside(range, fraction)
		end

		local sweet = restyle and Candy.inside(fraction)
		-- One even color, so the pieces read as a single road. The bridge keeps its planks.
		local color = if sweet then CANDY_THEME.road else theme.road
		if icy then
			color = Palette.periwinkle
		elseif bridge then
			color = if i % 2 == 0 then Palette.cocoa else Palette.cocoa:Lerp(Palette.apricot, 0.35)
		end
		local road: { BasePart }
		if turn < 1e-4 then
			-- Straight: one slab, ending exactly where the next begins.
			road = {
				make.part(Vector3.new(map.width, 1, length + 0.02), middle * CFrame.new(0, -0.5, 0), color),
			}
		else
			-- Bend: two triangles between this cross-section and the next.
			local function across(sample, side: number): Vector3
				return Vector3.new(
					sample.x - sample.tz * half * side,
					sample.y,
					sample.z + sample.tx * half * side
				)
			end
			road = make.triangle(across(a, -1), across(a, 1), across(b, 1), color)
			for _, wedge in make.triangle(across(a, -1), across(b, 1), across(b, -1), color) do
				table.insert(road, wedge)
			end
		end
		if icy then
			for _, piece in road do
				piece:SetAttribute("Surface", "ice")
				piece.Material = Enum.Material.Ice
			end
		end

		local edge = math.max(edges[i], edges[i % n + 1])
		-- On land the verge reaches down to the floor so hills look solid.
		local depth = if map.tunnel or bridge then 2 else math.max(2, (a.y + b.y) / 2 - floorTop)
		local verge = make.part(
			Vector3.new(edge * 2, depth, length + edge * turn + 0.3),
			middle * CFrame.new(0, -0.2 - depth / 2, 0),
			if bridge then Palette.cocoa elseif sweet then CANDY_THEME.shoulder else theme.shoulder
		)
		if not bridge and not tunnel then
			verge:SetAttribute("Surface", map.shoulderSurface)
		end

		for _, side in { -1, 1 } do
			local function offset(sample, distance)
				return Vector3.new(
					sample.x - sample.tz * distance * side,
					sample.y,
					sample.z + sample.tx * distance * side
				)
			end
			local function strip(
				distance,
				size: Vector2,
				lift: number,
				stripColor: Color3,
				fixed: boolean?
			): Part
				local inset = edge - distance
				local p = offset(a, if fixed then distance else edges[i] - inset)
				local q = offset(b, if fixed then distance else edges[i % n + 1] - inset)
				return make.part(
					Vector3.new(size.X, size.Y, (q - p).Magnitude + 0.2),
					CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, lift, 0),
					stripColor
				)
			end
			if not sweet then
				local curb = strip(
					half + 0.8,
					Vector2.new(1.6, 0.8),
					0.1,
					if i % 2 == 0 then Palette.bubblegum else Palette.cream,
					true
				)
				curb.CanCollide = false
				curb.CanQuery = false
				curb.CastShadow = false
				local rail = strip(edge - 0.5, Vector2.new(1.4, 1.2), 2.4, theme.rail)
				rail.CanQuery = false
				rail.CastShadow = false
			end
			-- A tall unseen wall behind the rail keeps karts on the track.
			-- Set in from the rail so the wheels, which reach past the ball, don't sink into it.
			local wall = strip(edge - 2.6, Vector2.new(1, 8), 3.5, theme.rail)
			wall.Transparency = 1
			wall.CanQuery = false
			wall.CastShadow = false
			if i % 3 == 0 and not sweet then
				local at = offset(a, edge - 0.5)
				make.decor(Vector3.new(1.2, 3.2, 1.2), CFrame.new(at + Vector3.new(0, 1.3, 0)), Palette.cream)
			end
			if bridge and i % 6 == 0 then
				local at = offset(a, edge - 2)
				local drop = a.y - floorTop
				make.decor(
					Vector3.new(3, drop, 3),
					CFrame.new(at.X, floorTop + drop / 2, at.Z),
					Palette.cocoa
				)
			end
		end

		if tunnel and i % 2 == 0 then
			Scenery.tunnelRib(
				make,
				CFrame.lookAt(from, from + Vector3.new(a.tx, 0, a.tz)),
				edge,
				length * 2,
				i % 8 == 0
			)
		end
	end

	local function placed(fraction: number, side: number)
		-- Lies along the slope, so pads and puddles don't stick out of ramps.
		local s = fraction * track.length
		local x, y, z = Track.point(track, s, side * half)
		local ax, ay, az = Track.point(track, s + 4, side * half)
		return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(ax, ay, az))
	end

	-- Boost pads with chevrons.
	for _, pad in map.pads do
		local base = placed(pad[1], pad[2])
		local plate = make.part(Vector3.new(16, 0.3, 14), base * CFrame.new(0, 0.1, 0), Palette.bubblegum)
		plate.Material = Enum.Material.Neon
		plate.CanCollide = false
		plate:SetAttribute("Boost", true)
		for row = -1, 1 do
			for _, side in { -1, 1 } do
				local chevron = make.decor(
					Vector3.new(6, 0.2, 1.4),
					base * CFrame.new(side * 2.4, 0.35, row * 4) * CFrame.Angles(0, side * -0.6, 0),
					Palette.butter
				)
				chevron.Material = Enum.Material.Neon
			end
		end
	end

	for _, patch in map.mud do
		local base = placed(patch[1], patch[2])
		local puddle = make.part(
			Vector3.new(0.2, 24, 24),
			base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Palette.cocoa
		)
		puddle.Shape = Enum.PartType.Cylinder
		puddle.CanCollide = false
		puddle:SetAttribute("Surface", "mud")
	end

	-- What the bots need to know about the road.
	local course = { blocks = {}, pads = {} }
	for _, block in map.blocks do
		Scenery.obstacle(make, id, placed(block[1], block[2]))
		table.insert(course.blocks, { s = block[1] * track.length, side = block[2] * half })
	end
	for _, pad in map.pads do
		table.insert(course.pads, { s = pad[1] * track.length, side = pad[2] * half })
	end

	-- Start line.
	local start = placed(0, 0)
	for column = 0, 11 do
		for row = 0, 1 do
			local width = map.width / 12
			make.decor(
				Vector3.new(width, 0.1, 3),
				start * CFrame.new(-half + (column + 0.5) * width, 0.06, (row - 0.5) * 3),
				if (column + row) % 2 == 0 then Palette.plum else Palette.cream
			)
		end
	end
	if not restyle then
		Scenery.arch(make, start, outer)
	end

	-- Floor (and sea).
	local floor = make.part(Vector3.new(2048, 4, 2048), CFrame.new(0, floorTop - 2, 0), theme.floor)
	floor.CanQuery = false

	-- Distance from a ground point to the track, for keeping scenery off the road.
	local function clearance(x: number, z: number): number
		local nearest = math.huge
		for i = 1, n, 2 do
			local p = track.samples[i]
			nearest = math.min(nearest, (p.x - x) ^ 2 + (p.z - z) ^ 2)
		end
		return math.sqrt(nearest) - outer
	end

	-- The old props stay out of the restyled section.
	local function clearOfCandy(x: number, z: number): number
		if restyle then
			for i = 1, n, 4 do
				local p = track.samples[i]
				if Candy.inside((i - 1) / n) and (p.x - x) ^ 2 + (p.z - z) ^ 2 < 190 ^ 2 then
					return -1
				end
			end
		end
		return clearance(x, z)
	end

	Scenery.decorate(make, id, {
		track = track,
		floor = floorTop,
		outer = outer,
		clearance = clearOfCandy,
		placed = placed,
		random = Random.new(2026),
	})

	if candy and id == Candy.section.map then
		CandyScenery.place(candy, model, track, outer, floorTop)
	end

	light(theme)
	model.Parent = workspace
	return { model = model, track = track, course = course, floor = floorTop }
end

return MapBuilder
