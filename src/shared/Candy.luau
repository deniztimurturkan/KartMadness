-- Rounded low-poly candy shapes and where they stand. Plain numbers only, so the same data makes
-- the meshes in the game and the preview picture outside it. All shapes are original.
local Candy = {}

-- The part of Sprinkle Dunes restyled as a test: start straight and first big turn.
Candy.section = { map = "dunes", from = 0.92, to = 0.2 }

function Candy.inside(fraction: number): boolean
	return fraction >= Candy.section.from or fraction <= Candy.section.to
end

local COLORS = {
	waffle = { 222, 158, 84 },
	waffleDark = { 184, 118, 62 },
	chocolate = { 112, 68, 62 },
	raspberry = { 224, 74, 112 },
	pink = { 244, 150, 180 },
	blush = { 250, 200, 214 },
	cream = { 250, 238, 222 },
	red = { 222, 52, 82 },
	butter = { 252, 206, 92 },
	gold = { 240, 180, 84 },
	mint = { 140, 214, 176 },
	grape = { 150, 108, 204 },
	sky = { 110, 190, 236 },
	white = { 255, 255, 255 }, -- tinted per copy in the game
}
Candy.colors = COLORS

local function newMesh()
	return { v = {}, n = {}, f = {} }
end

-- A surface from a grid of points: point(i, j) returns x, y, z for i = 0..across, j = 0..along.
-- color(i, j) paints each square, which gives crisp stripes on a smooth shape.
local function surface(mesh, across: number, along: number, point, color, wrap: boolean?)
	local first = #mesh.v
	local columns = if wrap then across else across + 1
	local function id(i, j)
		return first + j * columns + (if wrap then i % across else i) + 1
	end
	for j = 0, along do
		for i = 0, columns - 1 do
			table.insert(mesh.v, { point(i, j) })
			table.insert(mesh.n, { 0, 0, 0 })
		end
	end
	local function triangle(a, b, c, paint)
		local p, q, r = mesh.v[a], mesh.v[b], mesh.v[c]
		local ux, uy, uz = q[1] - p[1], q[2] - p[2], q[3] - p[3]
		local vx, vy, vz = r[1] - p[1], r[2] - p[2], r[3] - p[3]
		local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
		if nx * nx + ny * ny + nz * nz < 1e-9 then
			return -- collapsed to a line, as at the tip of a cone
		end
		-- Each corner's normal averages the faces round it, which rounds the shape off.
		for _, index in { a, b, c } do
			local n = mesh.n[index]
			n[1], n[2], n[3] = n[1] + nx, n[2] + ny, n[3] + nz
		end
		table.insert(mesh.f, { a, b, c, paint })
	end
	for j = 0, along - 1 do
		for i = 0, across - 1 do
			local paint = color(i, j)
			triangle(id(i, j), id(i, j + 1), id(i + 1, j + 1), paint)
			triangle(id(i, j), id(i + 1, j + 1), id(i + 1, j), paint)
		end
	end
end

local function finish(mesh)
	for _, n in mesh.n do
		local size = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
		if size > 0 then
			n[1], n[2], n[3] = n[1] / size, n[2] / size, n[3] / size
		else
			n[2] = 1
		end
	end
	return mesh
end

-- Spins a side view round the upright axis. profile is { radius, height } pairs, bottom first.
local function lathe(mesh, profile, segments: number, color, shape, dx: number?, dy: number?, dz: number?)
	surface(mesh, segments, #profile - 1, function(i, j)
		local angle = i / segments * math.pi * 2
		local radius, height = profile[j + 1][1], profile[j + 1][2]
		if shape then
			radius, height = shape(angle, radius, height, j)
		end
		-- Clockwise seen from above, so faces point outwards.
		return (dx or 0) + math.cos(angle) * radius,
			(dy or 0) + height,
			(dz or 0) - math.sin(angle) * radius * -1
	end, color, true)
end

local function ball(mesh, radius: number, x: number, y: number, z: number, color, segments: number?)
	local profile = {}
	for i = 0, 8 do
		local a = (i / 8 - 0.5) * math.pi
		table.insert(profile, { math.cos(a) * radius, math.sin(a) * radius })
	end
	lathe(mesh, profile, segments or 12, color, nil, x, y, z)
end

-- A round bar along a path of points.
local function tube(mesh, path, radius: number, segments: number, color)
	surface(mesh, segments, #path - 1, function(i, j)
		local p = path[j + 1]
		local a, b = path[math.max(j, 1)], path[math.min(j + 2, #path)]
		local tx, ty, tz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local size = math.sqrt(tx * tx + ty * ty + tz * tz)
		tx, ty, tz = tx / size, ty / size, tz / size
		-- Two directions at right angles to the path.
		local ux, uy, uz = -ty, tx, 0
		if math.abs(tz) > 0.9 then
			ux, uy, uz = 0, -tz, ty
		end
		local u = math.sqrt(ux * ux + uy * uy + uz * uz)
		ux, uy, uz = ux / u, uy / u, uz / u
		local vx, vy, vz = uy * tz - uz * ty, uz * tx - ux * tz, ux * ty - uy * tx
		local angle = i / segments * math.pi * 2
		local c, s = math.cos(angle) * radius, math.sin(angle) * radius
		return p[1] + ux * c + vx * s, p[2] + uy * c + vy * s, p[3] + uz * c + vz * s
	end, color, true)
end

local function solid(name)
	return function()
		return COLORS[name]
	end
end

-- The shapes. Each is built once and copied, standing on its own base at the origin.
Candy.shapes = {}

-- A tall upside-down waffle cone with a chocolate scoop dripping over the top.
function Candy.shapes.peak()
	local mesh = newMesh()
	local profile = {}
	for j = 0, 12 do
		local t = j / 12
		table.insert(profile, { 30 * (1 - t) ^ 0.85 + 7, t * 96 })
	end
	lathe(mesh, profile, 24, function(i, j)
		return if (i + j) % 2 == 0 then COLORS.waffle else COLORS.waffleDark
	end)
	local cap = { { 10, 84 }, { 13, 90 }, { 12, 99 }, { 8, 105 }, { 3, 108 }, { 0, 109 } }
	lathe(mesh, cap, 20, solid("chocolate"), function(angle, radius, height, j)
		if j == 0 then
			return radius, height - math.max(0, math.sin(angle * 5)) * 11
		end
		return radius, height
	end)
	ball(mesh, 4.5, 1, 112, 0, solid("raspberry"))
	return finish(mesh)
end

-- A swirled disc on a stick.
function Candy.shapes.lollipop(main: string)
	local mesh = newMesh()
	lathe(mesh, { { 0.55, 0 }, { 0.55, 13 } }, 8, solid("cream"))
	local rings, around = 7, 24
	for _, face in { 1, -1 } do
		surface(mesh, around, rings, function(i, j)
			local angle = -i / around * math.pi * 2 * face
			local t = j / rings
			local radius = 6 * (1 - t)
			local depth = face * 1.5 * math.sqrt(t * (2 - t))
			return math.cos(angle) * radius, 18 + math.sin(angle) * radius, depth
		end, function(i, j)
			return if (i + j * 2) % 8 < 4 then COLORS[main] else COLORS.cream
		end, true)
	end
	return finish(mesh)
end

function Candy.shapes.gumdrop(main: string)
	local mesh = newMesh()
	local profile = { { 0, 0 }, { 3.6, 0 }, { 4.1, 0.8 }, { 3.7, 3.4 }, { 2.8, 5.4 }, { 1.4, 6.6 }, { 0, 7 } }
	lathe(mesh, profile, 14, function(i, j)
		return if (i * 7 + j * 3) % 11 == 0 then COLORS.cream else COLORS[main]
	end)
	return finish(mesh)
end

function Candy.shapes.cane()
	local mesh = newMesh()
	local path = {}
	for j = 0, 10 do
		table.insert(path, { 0, j * 1.6, 0 })
	end
	for j = 1, 10 do
		local a = math.pi - j / 10 * math.pi * 1.15
		table.insert(path, { 3.2 + math.cos(a) * 3.2, 16 + math.sin(a) * 3.2, 0 })
	end
	tube(mesh, path, 0.9, 10, function(i, j)
		return if (i + j * 2) % 6 < 3 then COLORS.red else COLORS.cream
	end)
	return finish(mesh)
end

-- One length of candy-stripe rail, lying along z, 9 studs long.
function Candy.shapes.rail()
	local mesh = newMesh()
	local path = {}
	for j = 0, 6 do
		table.insert(path, { 0, 0, -4.5 + j * 1.5 })
	end
	tube(mesh, path, 0.85, 10, function(i, j)
		return if (i + j * 3) % 8 < 4 then COLORS.red else COLORS.cream
	end)
	return finish(mesh)
end

function Candy.shapes.cupcake(icing: string)
	local mesh = newMesh()
	lathe(mesh, { { 0, 0 }, { 4.6, 0 }, { 6.4, 6 }, { 0, 6 } }, 24, function(i)
		return if i % 2 == 0 then COLORS.butter else COLORS.gold
	end, function(angle, radius, height)
		return radius * (1 + 0.06 * math.cos(angle * 12)), height
	end)
	-- Three piped rings of icing, each smaller than the last.
	local profile = {
		{ 6.8, 5.6 },
		{ 7, 7 },
		{ 5, 8.4 },
		{ 5.6, 9.6 },
		{ 3.6, 11 },
		{ 4, 12 },
		{ 1.8, 13.6 },
		{ 0, 15 },
	}
	lathe(mesh, profile, 20, solid(icing), function(angle, radius, height)
		return radius * (1 + 0.07 * math.sin(angle * 5 + height)), height
	end)
	ball(mesh, 1.9, 0, 15.6, 0, solid("red"))
	return finish(mesh)
end

-- A soft rolling mound of frosting.
function Candy.shapes.mound(main: string)
	local mesh = newMesh()
	local profile = { { 22, 0 }, { 20, 4 }, { 15, 8 }, { 9, 10.5 }, { 4, 11.6 }, { 0, 12 } }
	lathe(mesh, profile, 20, function(i, j)
		return if (i + j * 3) % 10 < 2 then COLORS.blush else COLORS[main]
	end, function(angle, radius, height)
		return radius * (1 + 0.1 * math.sin(angle * 3)), height
	end)
	return finish(mesh)
end

-- A plain ball, tinted per copy.
function Candy.shapes.orb()
	local mesh = newMesh()
	ball(mesh, 4, 0, 0, 0, solid("white"), 16)
	return finish(mesh)
end

function Candy.shapes.flag()
	local mesh = newMesh()
	surface(mesh, 1, 1, function(i, j)
		return (i - 0.5) * 3.2 * (1 - j), -j * 3.6, 0
	end, solid("white"))
	surface(mesh, 1, 1, function(i, j)
		return (0.5 - i) * 3.2 * (1 - j), -j * 3.6, 0.02
	end, solid("white"))
	return finish(mesh)
end

-- Which shape and colour each name stands for.
Candy.kinds = {
	peak = { "peak" },
	cane = { "cane" },
	rail = { "rail" },
	orb = { "orb" },
	flag = { "flag" },
	lollipopRed = { "lollipop", "raspberry" },
	lollipopGrape = { "lollipop", "grape" },
	lollipopMint = { "lollipop", "mint" },
	gumdropPink = { "gumdrop", "raspberry" },
	gumdropMint = { "gumdrop", "mint" },
	gumdropGrape = { "gumdrop", "grape" },
	cupcakeMint = { "cupcake", "mint" },
	cupcakePink = { "cupcake", "pink" },
	moundPink = { "mound", "pink" },
	moundRaspberry = { "mound", "raspberry" },
}

function Candy.build(kind: string)
	local spec = Candy.kinds[kind]
	return Candy.shapes[spec[1]](spec[2])
end

-- Drops any triangle folded face-down. It lies over ground that already faces the right way.
local function upOnly(mesh)
	for i = #mesh.f, 1, -1 do
		local f = mesh.f[i]
		local a, b, c = mesh.v[f[1]], mesh.v[f[2]], mesh.v[f[3]]
		if (b[3] - a[3]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[3] - a[3]) <= 0 then
			table.remove(mesh.f, i)
		end
	end
	return mesh
end

-- The road's wafer checks and the frosting banks either side, as one-off meshes in track space.
-- outer is the distance from the middle of the road to its walls.
function Candy.ground(Track, track, outer: number, floor: number)
	local from = Candy.section.from * track.length
	local span = (Candy.section.to + 1 - Candy.section.from) * track.length
	local steps = math.floor(span / 4)
	local half = track.width / 2

	local function strip(mesh, across: number, offset, color)
		surface(mesh, across, steps, function(i, j)
			local s = from + j / steps * span
			-- Counted from the right-hand edge, so the surface faces up.
			local side, lift = offset(across - i, s)
			local x, y, z = Track.point(track, s, side)
			return x, math.max(y + lift, floor + 0.3), z
		end, color)
	end

	local road = newMesh()
	strip(road, 12, function(i)
		return -half + i / 12 * track.width, 0.06
	end, function(i, j)
		return if (i + j // 2) % 2 == 0 then COLORS.gold else COLORS.butter
	end)

	local verge, banks = newMesh(), {}
	for _, side in { -1, 1 } do
		strip(verge, 2, function(i)
			local across = if side > 0 then i else 2 - i
			return side * (half + across / 2 * (outer - half + 1)), 0.08
		end, function()
			return COLORS.raspberry
		end)
		-- Beyond the wall the ground rises in a soft lip, then rolls away downwards.
		local bank = newMesh()
		local shape = { { 0, -0.4 }, { 5, 2.6 }, { 12, 1.6 }, { 24, -1 }, { 40, -3 }, { 62, -9 } }
		strip(bank, 5, function(i, s)
			local point = shape[(if side > 0 then i else 5 - i) + 1]
			local wave = math.sin(s / 23 + point[1] / 9) * point[1] / 14
			local reach = outer + point[1]
			-- Inside a bend the ground would fold over itself, or spill onto the road further round.
			-- Pull each point in until no other part of the road is nearer than its own.
			while reach > outer do
				local x, _, z = Track.point(track, s, side * reach)
				local nearest = math.huge
				for index = 1, track.count do
					local sample = track.samples[index]
					nearest = math.min(nearest, (sample.x - x) ^ 2 + (sample.z - z) ^ 2)
				end
				if nearest >= (reach - 3) ^ 2 then
					break
				end
				reach = math.max(outer, reach - 4)
			end
			return side * reach, point[2] + wave
		end, function(i, j)
			return if (j + i * 4) % 14 < 3 then COLORS.pink else COLORS.raspberry
		end)
		table.insert(banks, upOnly(finish(bank)))
	end
	return { finish(road), finish(verge), banks[1], banks[2] }
end

-- Where everything in the section stands: { kind, x, y, z, yaw, scale, tint?, shadow? }.
function Candy.layout(Track, track, outer: number, floor: number)
	local list = {}
	local state = 41
	local function random(low: number, high: number): number
		state = (state * 48271) % 2147483647
		return low + (high - low) * state / 2147483647
	end

	local function add(kind, x, y, z, yaw, scale, tint)
		table.insert(
			list,
			{ kind = kind, x = x, y = y, z = z, yaw = yaw or 0, scale = scale or 1, tint = tint }
		)
	end

	-- Distance from the nearest part of the road's walls.
	local function clear(x, z): number
		local nearest = math.huge
		for i = 1, track.count, 2 do
			local p = track.samples[i]
			nearest = math.min(nearest, (p.x - x) ^ 2 + (p.z - z) ^ 2)
		end
		return math.sqrt(nearest) - outer
	end

	local from = Candy.section.from * track.length
	local span = (Candy.section.to + 1 - Candy.section.from) * track.length

	-- Rails: chubby lengths end to end along both walls.
	for _, side in { -1, 1 } do
		local at = 0
		while at < span do
			local s = from + at
			local x, y, z = Track.point(track, s, side * (outer - 0.6))
			local nx, _, nz = Track.point(track, s + 8, side * (outer - 0.6))
			local length = math.sqrt((nx - x) ^ 2 + (nz - z) ^ 2)
			add("rail", (x + nx) / 2, y + 1.3, (z + nz) / 2, math.atan2(x - nx, z - nz), length / 8.6)
			at += 8
		end
	end

	-- Scatter a kind over the ground beside the section.
	local function scatter(kind, count, near, far, low, high, sink)
		local made, tries = 0, 0
		while made < count and tries < count * 20 do
			tries += 1
			local s = from + random(0, span)
			local side = if random(0, 1) < 0.5 then -1 else 1
			local reach = random(near, far)
			local x, y, z = Track.point(track, s, side * (outer + reach))
			if clear(x, z) >= near then
				made += 1
				local ground = if reach < 34 then y - reach / 20 else y - 3 - (reach - 34) / 6
				add(kind, x, math.max(ground, floor) - (sink or 0), z, random(0, 6.28), random(low, high))
			end
		end
	end

	scatter("moundPink", 16, 40, 90, 0.8, 1.6, 2)
	scatter("moundRaspberry", 10, 36, 100, 0.7, 1.3, 2)
	scatter("gumdropPink", 14, 4, 30, 0.7, 1.5)
	scatter("gumdropMint", 12, 4, 30, 0.7, 1.4)
	scatter("gumdropGrape", 12, 4, 30, 0.7, 1.4)
	scatter("lollipopRed", 10, 8, 40, 0.8, 1.5)
	scatter("lollipopGrape", 9, 8, 40, 0.8, 1.5)
	scatter("lollipopMint", 9, 8, 40, 0.8, 1.5)
	scatter("cane", 14, 5, 28, 0.9, 1.6)
	scatter("cupcakeMint", 5, 18, 55, 1, 2.2)
	scatter("cupcakePink", 5, 18, 55, 1, 2.2)
	scatter("peak", 9, 70, 190, 0.7, 1.5, 8)

	-- The start: a balloon arch of giant sweets, and bunting down the straight.
	local arch =
		{ { 222, 52, 82 }, { 252, 206, 92 }, { 140, 214, 176 }, { 110, 190, 236 }, { 150, 108, 204 } }
	for i = 0, 16 do
		local a = math.pi * i / 16
		local x, y, z = Track.point(track, 0, math.cos(a) * (outer + 1))
		add("orb", x, y + 2 + math.sin(a) * 30, z, 0, 1.05, arch[i % #arch + 1])
	end
	for post = 1, 8 do
		local s = from + post * 52
		local ax, ay, az = Track.point(track, s, -(outer + 1))
		local bx, by, bz = Track.point(track, s, outer + 1)
		add("cane", ax, ay, az, 0, 1.3)
		add("cane", bx, by, bz, math.pi, 1.3)
		local _, _, _, yaw = Track.point(track, s, 0)
		for i = 1, 15 do
			local t = i / 16
			add(
				"flag",
				ax + (bx - ax) * t,
				ay + 22 - math.sin(t * math.pi) * 5,
				az + (bz - az) * t,
				yaw,
				0.75,
				arch[i % #arch + 1]
			)
		end
	end
	return list
end

return Candy
