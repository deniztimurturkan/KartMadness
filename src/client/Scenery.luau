-- Props for the three maps, built from balls, cylinders and blocks in the pastel palette.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Shared.Palette)

local Scenery = {}

local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright

function Scenery.maker(parent: Instance)
	local make = {}

	function make.part(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Parent = parent
		return p
	end

	-- A flat triangle, one stud thick, with its top at a, b and c. Triangles that share corners meet
	-- edge to edge without overlapping, which is how the bends in the road are built.
	function make.triangle(a: Vector3, b: Vector3, c: Vector3, color: Color3): { BasePart }
		local ab, ac, bc = b - a, c - a, c - b
		-- Turn the corners so that bc is the longest side.
		if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
			c, a = a, c
		elseif ac:Dot(ac) > bc:Dot(bc) then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab).Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local down = Vector3.new(0, 0.5, 0)
		local made = {}
		-- Two right-angled wedges; one is skipped when the triangle is itself right-angled.
		for _, half in
			{
				{ corner = b, length = math.abs(ab:Dot(back)), x = right, z = back },
				{ corner = c, length = math.abs(ac:Dot(back)), x = -right, z = -back },
			}
		do
			if half.length > 0.05 and height > 0.05 then
				local wedge = Instance.new("WedgePart")
				wedge.Anchored = true
				wedge.Material = Enum.Material.SmoothPlastic
				wedge.Size = Vector3.new(1, height, half.length)
				wedge.CFrame = CFrame.fromMatrix((a + half.corner) / 2 - down, half.x, up, half.z)
				wedge.Color = color
				wedge.Parent = parent
				table.insert(made, wedge)
			end
		end
		return made
	end

	-- Looks only: nothing drives into it and the ground ray ignores it.
	function make.decor(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = make.part(size, cframe, color, shape)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		return p
	end

	function make.ball(diameter: number, position: Vector3, color: Color3): Part
		return make.decor(Vector3.one * diameter, CFrame.new(position), color, Enum.PartType.Ball)
	end

	-- Upright cylinder whose base sits at `foot`.
	function make.post(diameter: number, height: number, foot: Vector3, color: Color3): Part
		return make.decor(
			Vector3.new(height, diameter, diameter),
			CFrame.new(foot + Vector3.new(0, height / 2, 0)) * UP,
			color,
			Enum.PartType.Cylinder
		)
	end

	return make
end

local function pick(random: Random, list)
	return list[random:NextInteger(1, #list)]
end

local function cactus(make, at: Vector3, random: Random)
	local height = random:NextNumber(9, 18)
	make.post(4, height, at, Palette.mint)
	make.ball(4, at + Vector3.new(0, height, 0), Palette.mint)
	for _, side in { -1, 1 } do
		if random:NextNumber() < 0.7 then
			local y = height * random:NextNumber(0.35, 0.65)
			make.decor(
				Vector3.new(4, 2.4, 2.4),
				CFrame.new(at + Vector3.new(side * 3, y, 0)),
				Palette.mint,
				Enum.PartType.Cylinder
			)
			make.post(2.4, 4, at + Vector3.new(side * 4.5, y - 1, 0), Palette.mint)
			make.ball(2.4, at + Vector3.new(side * 4.5, y + 3, 0), Palette.mint)
		end
	end
	make.ball(2, at + Vector3.new(0, height + 2, 0), Palette.bubblegum)
end

local function mesa(make, at: Vector3, random: Random)
	local width = random:NextNumber(40, 70)
	local y = 0
	for layer, color in { Palette.apricot, Palette.cream, Palette.blush, Palette.peach } do
		local height = random:NextNumber(9, 14)
		make.post(width - layer * 6, height, at + Vector3.new(0, y, 0), color)
		y += height
	end
	make.post(width - 27, 4, at + Vector3.new(0, y, 0), Palette.bubblegum)
	for drip = 1, 7 do
		local angle = drip / 7 * math.pi * 2
		local radius = (width - 27) / 2
		make.ball(
			5,
			at + Vector3.new(math.cos(angle) * radius, y - random:NextNumber(0, 4), math.sin(angle) * radius),
			Palette.bubblegum
		)
	end
end

local function palm(make, at: Vector3, random: Random)
	local height = random:NextNumber(16, 24)
	local lean = random:NextNumber(-0.25, 0.25)
	for step = 0, 5 do
		make.ball(3.4, at + Vector3.new(lean * step * step, step * height / 6 + 1.5, 0), Palette.cocoa)
		make.post(2.6, height / 6, at + Vector3.new(lean * step * step, step * height / 6, 0), Palette.cocoa)
	end
	local top = at + Vector3.new(lean * 36, height, 0)
	for leaf = 1, 6 do
		local turn = CFrame.new(top)
			* CFrame.Angles(0, leaf / 6 * math.pi * 2, 0)
			* CFrame.Angles(-0.45, 0, 0)
		make.decor(Vector3.new(3.5, 0.6, 10), turn * CFrame.new(0, 0, -5), Palette.pistachio)
	end
	make.ball(3, top, Palette.butter)
end

local function balloon(make, at: Vector3, random: Random)
	local color = pick(random, { Palette.bubblegum, Palette.butter, Palette.lavender, Palette.aqua })
	make.ball(22, at, color)
	make.ball(12, at + Vector3.new(0, -9, 0), color:Lerp(Palette.cream, 0.5))
	make.decor(Vector3.new(6, 5, 6), CFrame.new(at + Vector3.new(0, -21, 0)), Palette.cocoa)
end

local function parasol(make, at: Vector3, random: Random)
	make.post(0.8, 9, at, Palette.cream)
	make.post(
		10,
		0.8,
		at + Vector3.new(0, 9, 0),
		pick(random, { Palette.bubblegum, Palette.aqua, Palette.butter })
	)
	make.post(5, 0.8, at + Vector3.new(0, 9.8, 0), Palette.cream)
	make.ball(1.5, at + Vector3.new(0, 11, 0), Palette.plum)
end

local function rock(make, at: Vector3, random: Random)
	local size = random:NextNumber(4, 11)
	make.ball(
		size,
		at + Vector3.new(0, size * 0.2, 0),
		Palette.lavender:Lerp(Palette.peach, random:NextNumber())
	)
	for _ = 1, 4 do
		local offset =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.5, 1), random:NextNumber(-1, 1)).Unit
		make.ball(
			0.8,
			at + Vector3.new(0, size * 0.2, 0) + offset * size / 2,
			pick(random, { Palette.bubblegum, Palette.aqua, Palette.butter })
		)
	end
end

local function mushroom(make, at: Vector3, random: Random)
	local scale = random:NextNumber(0.6, 1.5)
	make.post(9 * scale, 12 * scale, at, Palette.cream)
	make.post(22 * scale, 4 * scale, at + Vector3.new(0, 12 * scale, 0), Palette.bubblegum)
	make.ball(15 * scale, at + Vector3.new(0, 15 * scale, 0), Palette.bubblegum)
	for spot = 1, 5 do
		local angle = spot / 5 * math.pi * 2
		make.ball(
			2.6 * scale,
			at + Vector3.new(math.cos(angle) * 6 * scale, 19 * scale, math.sin(angle) * 6 * scale),
			Palette.cream
		)
	end
	make.decor(
		Vector3.new(3, 5, 1) * scale,
		CFrame.new(at + Vector3.new(0, 2.5 * scale, 4.5 * scale)),
		Palette.cocoa
	)
end

local function gumdropTree(make, at: Vector3, random: Random)
	local height = random:NextNumber(14, 30)
	local color = pick(random, { Palette.mint, Palette.aqua, Palette.pistachio, Palette.lavender })
	make.post(4, height, at, Palette.cocoa)
	make.ball(16, at + Vector3.new(0, height + 3, 0), color)
	make.ball(11, at + Vector3.new(0, height + 11, 0), color:Lerp(Palette.cream, 0.25))
	for _ = 1, 6 do
		local direction =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.4, 1), random:NextNumber(-1, 1)).Unit
		make.ball(
			1.4,
			at + Vector3.new(0, height + 3, 0) + direction * 8,
			pick(random, { Palette.bubblegum, Palette.butter, Palette.cream })
		)
	end
end

local function flower(make, at: Vector3, random: Random)
	make.post(0.8, 3, at, Palette.mint)
	local color = pick(random, { Palette.bubblegum, Palette.butter, Palette.lavender, Palette.blush })
	for petal = 1, 5 do
		local angle = petal / 5 * math.pi * 2
		make.ball(2, at + Vector3.new(math.cos(angle) * 1.5, 3.4, math.sin(angle) * 1.5), color)
	end
	make.ball(1.6, at + Vector3.new(0, 3.6, 0), Palette.cream)
end

local function coral(make, at: Vector3, random: Random)
	local color = pick(random, { Palette.bubblegum, Palette.apricot, Palette.lavender, Palette.butter })
	for _ = 1, 5 do
		local lean = CFrame.new(at)
			* CFrame.Angles(random:NextNumber(-0.6, 0.6), 0, random:NextNumber(-0.6, 0.6))
		local height = random:NextNumber(6, 16)
		make.decor(
			Vector3.new(height, 2, 2),
			lean * CFrame.new(0, height / 2, 0) * UP,
			color,
			Enum.PartType.Cylinder
		)
		make.ball(3, (lean * CFrame.new(0, height, 0)).Position, color)
	end
end

local function kelp(make, at: Vector3, random: Random)
	for step = 0, random:NextInteger(5, 9) do
		local sway = math.sin(step * 0.9) * 1.8
		make.decor(
			Vector3.new(2.6, 4.4, 0.6),
			CFrame.new(at + Vector3.new(sway, step * 4 + 2, 0)) * CFrame.Angles(0, step * 0.6, sway * 0.12),
			Palette.mint
		)
	end
end

local function fish(make, at: Vector3, random: Random, scale: number, color: Color3)
	local turn = CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	make.decor(Vector3.new(2, 2.6, 4.5) * scale, turn, color)
	make.ball(2.6 * scale, (turn * CFrame.new(0, 0, -2 * scale)).Position, color)
	make.decor(Vector3.new(0.4, 3, 1.6) * scale, turn * CFrame.new(0, 0, 3 * scale), color)
	for _, side in { -1, 1 } do
		make.ball(
			0.5 * scale,
			(turn * CFrame.new(side * 1.1 * scale, 0.3 * scale, -2.4 * scale)).Position,
			Palette.ink
		)
	end
end

local function jellyfish(make, at: Vector3)
	local bell = make.ball(6, at, Palette.lavender)
	bell.Transparency = 0.25
	for strand = 1, 5 do
		local angle = strand / 5 * math.pi * 2
		make.post(0.4, 6, at + Vector3.new(math.cos(angle) * 1.8, -8, math.sin(angle) * 1.8), Palette.blush)
	end
end

local function igloo(make, at: Vector3)
	make.ball(20, at, Palette.cream)
	make.decor(Vector3.new(7, 6, 6), CFrame.new(at + Vector3.new(0, 2, 11)), Palette.cream)
	make.decor(Vector3.new(3.5, 4, 0.4), CFrame.new(at + Vector3.new(0, 1.5, 14.2)), Palette.plum)
end

local function snowCone(make, at: Vector3, random: Random)
	make.post(3, 8, at, Palette.cocoa)
	for step = 0, 3 do
		make.post(
			13 - step * 3,
			3.4,
			at + Vector3.new(0, 6 + step * 3.2, 0),
			Palette.aqua:Lerp(Palette.cream, step / 4)
		)
	end
	make.ball(3.5, at + Vector3.new(0, 19, 0), pick(random, { Palette.bubblegum, Palette.butter }))
end

local function penguin(make, at: Vector3)
	make.ball(7, at + Vector3.new(0, 3.5, 0), Palette.plum)
	make.ball(5.4, at + Vector3.new(0, 3.2, 1.2), Palette.cream)
	make.ball(5, at + Vector3.new(0, 8, 0), Palette.plum)
	make.ball(1.6, at + Vector3.new(0, 7.5, 2.6), Palette.apricot)
	for _, side in { -1, 1 } do
		make.ball(0.8, at + Vector3.new(side * 1.2, 8.8, 2.1), Palette.cream)
	end
end

function Scenery.obstacle(make, id: string, at: CFrame)
	local position = at.Position
	-- Wider than the prop, so the kart's outline stops at it rather than the ball inside.
	local shell = make.part(Vector3.new(10.5, 8, 10.5), at * CFrame.new(0, 4, 0), Palette.cream)
	shell.Transparency = 1
	if id == "dunes" then
		make.part(Vector3.new(7, 4, 7), at * CFrame.new(0, 2, 0), Palette.cream)
		make.decor(
			Vector3.new(5, 3.4, 5),
			at * CFrame.new(0.4, 5.6, 0) * CFrame.Angles(0, 0.5, 0),
			Palette.cream
		)
	elseif id == "jungle" then
		local stump = make.part(Vector3.new(5, 7, 7), at * CFrame.new(0, 2.5, 0) * UP, Palette.cocoa)
		stump.Shape = Enum.PartType.Cylinder
		make.post(5, 0.3, position + Vector3.new(0, 5, 0), Palette.peach)
	else
		make.part(Vector3.new(7, 6, 7), at * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0.6, 0), Palette.sky)
		make.ball(5, position + Vector3.new(0, 6.5, 0), Palette.cream)
	end
end

function Scenery.arch(make, start: CFrame, outer: number)
	for _, side in { -1, 1 } do
		local foot = (start * CFrame.new(side * outer, 0, 0)).Position
		make.post(4, 26, foot, Palette.cream)
		for band = 0, 3 do
			make.post(4.4, 2.5, foot + Vector3.new(0, 2 + band * 6, 0), Palette.bubblegum)
		end
		make.ball(7, foot + Vector3.new(0, 27, 0), Palette.butter)
	end
	for flag = 0, 15 do
		local x = -outer + (flag + 0.5) * outer / 8
		make.decor(
			Vector3.new(outer / 8, 5, 1),
			start * CFrame.new(x, 24 - (flag % 2), 0),
			if flag % 2 == 0 then Palette.bubblegum else Palette.butter
		)
	end
end

-- One hoop of the glass tunnel. at: on the road, facing along it.
function Scenery.tunnelRib(make, at: CFrame, edge: number, length: number, frame: boolean)
	local panels = 8
	for index = 0, panels - 1 do
		local angle = (index + 0.5) / panels * math.pi
		local chord = 2 * edge * math.sin(math.pi / panels / 2) + 0.3
		local place = at
			* CFrame.new(math.cos(angle) * edge, math.sin(angle) * edge * 0.85, -length / 2)
			* CFrame.Angles(0, 0, math.atan2(0.85 * math.cos(angle), -math.sin(angle)) - math.pi)
		local glass = make.decor(Vector3.new(chord, 0.4, length), place, Palette.aqua)
		glass.Transparency = 0.82
		glass.CastShadow = false
		if frame then
			local rib = make.decor(Vector3.new(chord, 0.9, 1.2), place, Palette.cream)
			rib.CastShadow = false
		end
	end
end

-- Spreads props over the ground away from the road.
local function scatter(context, count: number, gap: number, spread: number, place)
	local track, random = context.track, context.random
	local made, tries = 0, 0
	while made < count and tries < count * 12 do
		tries += 1
		local sample = track.samples[random:NextInteger(1, track.count)]
		local angle, distance =
			random:NextNumber(0, math.pi * 2), context.outer + gap + random:NextNumber(0, spread)
		local x, z = sample.x + math.cos(angle) * distance, sample.z + math.sin(angle) * distance
		if context.clearance(x, z) >= gap then
			made += 1
			place(Vector3.new(x, context.floor, z), sample)
		end
	end
end

-- A spot beside the road at `fraction` with at least `room` studs clear of every part of it.
local function besideRoad(context, fraction: number, distance: number, room: number)
	for extra = 0, 300, 20 do
		for _, side in { -1, 1 } do
			local at = context.placed(fraction, 0)
				* CFrame.new(side * (context.outer + distance + extra), 0, 0)
			if context.clearance(at.X, at.Z) >= room then
				return at
			end
		end
	end
	return context.placed(fraction, 0) * CFrame.new(context.outer + distance + 300, 0, 0)
end

local function clouds(make, context)
	for _ = 1, 22 do
		local random = context.random
		local at = Vector3.new(
			random:NextNumber(-700, 700),
			random:NextNumber(110, 180),
			random:NextNumber(-700, 700)
		)
		for puff = -1, 1 do
			local cloud = make.ball(
				random:NextNumber(20, 34) - math.abs(puff) * 8,
				at + Vector3.new(puff * 15, 0, 0),
				Palette.cream
			)
			cloud.CastShadow = false
		end
	end
end

function Scenery.decorate(make, id: string, context)
	local random = context.random
	clouds(make, context)

	if id == "dunes" then
		scatter(context, 90, 6, 120, function(at)
			cactus(make, at, random)
		end)
		scatter(context, 50, 4, 70, function(at)
			rock(make, at, random)
		end)
		scatter(context, 26, 8, 60, function(at)
			palm(make, at, random)
		end)
		scatter(context, 14, 4, 20, function(at)
			parasol(make, at, random)
		end)
		scatter(context, 10, 60, 160, function(at)
			mesa(make, at, random)
		end)
		scatter(context, 7, 30, 120, function(at)
			balloon(make, at + Vector3.new(0, random:NextNumber(70, 110), 0), random)
		end)
		-- Sugar-cube pyramid and an oasis with a duck.
		scatter(context, 1, 80, 60, function(at)
			for level = 0, 4 do
				for x = 0, 4 - level do
					for z = 0, 4 - level do
						local offset =
							Vector3.new((x - (4 - level) / 2) * 9, level * 8 + 4, (z - (4 - level) / 2) * 9)
						make.decor(Vector3.new(8.6, 8, 8.6), CFrame.new(at + offset), Palette.cream)
					end
				end
			end
		end)
		scatter(context, 1, 40, 60, function(at)
			make.post(60, 0.6, at, Palette.aqua)
			for pad = 1, 7 do
				make.post(
					6,
					0.3,
					at + Vector3.new(math.cos(pad * 2) * 20, 0.6, math.sin(pad * 2) * 20),
					Palette.mint
				)
			end
			make.ball(6, at + Vector3.new(0, 3, 0), Palette.butter)
			make.ball(3.6, at + Vector3.new(0, 7, 1.5), Palette.butter)
			make.ball(1.6, at + Vector3.new(0, 6.8, 3.6), Palette.apricot)
		end)
	elseif id == "jungle" then
		scatter(context, 130, 6, 110, function(at)
			gumdropTree(make, at, random)
		end)
		scatter(context, 24, 16, 80, function(at)
			mushroom(make, at, random)
		end)
		scatter(context, 60, 2, 45, function(at)
			flower(make, at, random)
		end)
		scatter(context, 60, 2, 50, function(at)
			local firefly = make.ball(0.8, at + Vector3.new(0, random:NextNumber(5, 22), 0), Palette.butter)
			firefly.Material = Enum.Material.Neon
		end)
		-- Waterfall beside the Treetop Bridge.
		local beside = besideRoad(context, 0.55, 40, 30)
		local top = beside.Position.Y + 30
		make.decor(
			Vector3.new(24, top - context.floor, 20),
			CFrame.new(beside.X, (top + context.floor) / 2, beside.Z),
			Palette.lavender
		)
		local fall = make.decor(
			Vector3.new(16, top - context.floor, 1),
			CFrame.new(beside.X, (top + context.floor) / 2, beside.Z + 10.6),
			Palette.aqua
		)
		fall.Transparency = 0.2
		make.post(44, 0.5, Vector3.new(beside.X, context.floor, beside.Z + 24), Palette.aqua)
	else
		local sea = make.decor(Vector3.new(2048, 0.5, 2048), CFrame.new(0, -1, 0), Palette.aqua)
		sea.Transparency = 0.55
		sea.CastShadow = false
		-- Under water, around the tunnel.
		scatter(context, 70, 3, 60, function(at)
			coral(make, at, random)
		end)
		scatter(context, 70, 3, 60, function(at)
			kelp(make, at, random)
		end)
		scatter(context, 60, 3, 45, function(at)
			local y = random:NextNumber(12, 36)
			fish(
				make,
				at + Vector3.new(0, y, 0),
				random,
				random:NextNumber(0.6, 1.2),
				pick(random, { Palette.butter, Palette.bubblegum, Palette.apricot, Palette.mint })
			)
		end)
		scatter(context, 18, 4, 40, function(at)
			jellyfish(make, at + Vector3.new(0, random:NextNumber(18, 38), 0))
		end)
		local whale = besideRoad(context, 0.5, 34, 24) * CFrame.new(0, 22, 0)
		make.decor(Vector3.new(20, 16, 34), whale, Palette.periwinkle)
		make.ball(21, (whale * CFrame.new(0, 0, -17)).Position, Palette.periwinkle)
		make.ball(14, (whale * CFrame.new(0, 0, 18)).Position, Palette.periwinkle)
		make.decor(Vector3.new(22, 2, 9), whale * CFrame.new(0, 2, 27), Palette.periwinkle)
		for _, side in { -1, 1 } do
			make.ball(2.4, (whale * CFrame.new(side * 9.6, 0, -21)).Position, Palette.ink)
		end
		-- Treasure chest beside the tunnel.
		local chest = besideRoad(context, 0.52, 12, 8)
		local bed = Vector3.new(chest.X, context.floor, chest.Z)
		make.decor(Vector3.new(10, 6, 7), CFrame.new(bed + Vector3.new(0, 3, 0)), Palette.cocoa)
		make.decor(Vector3.new(10, 1, 7.4), CFrame.new(bed + Vector3.new(0, 6.5, 0)), Palette.butter)
		-- On the surface: floes with igloos, snow-cone trees and penguins.
		local floes = {
			track = context.track,
			random = random,
			outer = context.outer,
			clearance = context.clearance,
			floor = 0,
		}
		local function onFloe(count, gap, spread, prop)
			scatter(floes, count, gap, spread, function(at)
				make.post(26, 2, at + Vector3.new(0, -1.4, 0), Palette.cream)
				prop(at + Vector3.new(0, 0.6, 0))
			end)
		end
		onFloe(12, 30, 90, function(at)
			igloo(make, at)
		end)
		onFloe(34, 20, 90, function(at)
			snowCone(make, at, random)
		end)
		onFloe(24, 18, 40, function(at)
			penguin(make, at)
		end)
	end
end

return Scenery
