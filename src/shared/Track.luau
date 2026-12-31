-- A closed track sampled evenly from a map's corners. Plain numbers only.
local Track = {}

local SPACING = 8

local function height(keys, fraction)
	local count = #keys
	for index = 1, count do
		local from, to = keys[index], keys[index % count + 1]
		local start, finish = from[1], if index == count then to[1] + 1 else to[1]
		local f = if fraction < keys[1][1] then fraction + 1 else fraction
		if f >= start and f < finish then
			local t = (f - start) / (finish - start)
			return from[2] + (to[2] - from[2]) * t * t * (3 - 2 * t)
		end
	end
	return keys[1][2]
end

-- Straights joined by arcs. Returns closely spaced { x, z } points, starting at the first corner.
local function outline(corners)
	local count = #corners
	local arcs = {}
	for i, corner in corners do
		local before, after = corners[(i - 2) % count + 1], corners[i % count + 1]
		local ux, uz = before[1] - corner[1], before[2] - corner[2]
		local vx, vz = after[1] - corner[1], after[2] - corner[2]
		local u, v = math.sqrt(ux * ux + uz * uz), math.sqrt(vx * vx + vz * vz)
		ux, uz, vx, vz = ux / u, uz / u, vx / v, vz / v
		local radius = corner[3]
		local turn = math.acos(math.clamp(-(ux * vx + uz * vz), -1, 1))
		local reach = radius * math.tan(turn / 2)
		local arc = {
			reach = reach,
			edge = v, -- distance to the next corner
			from = { corner[1] + ux * reach, corner[2] + uz * reach },
			to = { corner[1] + vx * reach, corner[2] + vz * reach },
			points = {},
		}
		if reach > 0.01 then
			local bx, bz = ux + vx, uz + vz
			local size = math.sqrt(bx * bx + bz * bz)
			local away = radius / math.cos(turn / 2)
			local cx, cz = corner[1] + bx / size * away, corner[2] + bz / size * away
			local first = math.atan2(arc.from[2] - cz, arc.from[1] - cx)
			local last = math.atan2(arc.to[2] - cz, arc.to[1] - cx)
			local sweep = (last - first + math.pi) % (2 * math.pi) - math.pi
			local steps = math.max(2, math.ceil(radius * math.abs(sweep) / 2))
			for step = 0, steps do
				local angle = first + sweep * step / steps
				table.insert(arc.points, { cx + math.cos(angle) * radius, cz + math.sin(angle) * radius })
			end
		else
			arc.points = { { corner[1], corner[2] } }
		end
		arcs[i] = arc
	end

	local dense = {}
	for i, arc in arcs do
		local following = arcs[i % count + 1]
		assert(
			arc.reach + following.reach <= arc.edge + 0.01,
			"corner " .. i .. " is too wide for its straight"
		)
		for _, p in arc.points do
			table.insert(dense, p)
		end
		local ax, az, bx, bz = arc.to[1], arc.to[2], following.from[1], following.from[2]
		local steps = math.floor(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 2)
		for step = 1, steps - 1 do
			table.insert(dense, { ax + (bx - ax) * step / steps, az + (bz - az) * step / steps })
		end
	end
	return dense
end

function Track.new(map)
	local dense = outline(map.corners)
	local lengths, total = {}, 0
	for i, p in dense do
		local q = dense[i % #dense + 1]
		lengths[i] = total
		total += math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
	end

	-- Centre the track on the origin.
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in dense do
		minX, maxX = math.min(minX, p[1]), math.max(maxX, p[1])
		minZ, maxZ = math.min(minZ, p[2]), math.max(maxZ, p[2])
	end
	local centreX, centreZ = (minX + maxX) / 2, (minZ + maxZ) / 2

	local n = math.round(total / SPACING)
	local track = { samples = {}, count = n, length = total, spacing = total / n, width = map.width }
	local j = 1
	for i = 1, n do
		local target = (i - 1) / n * total
		while j < #dense and lengths[j + 1] <= target do
			j += 1
		end
		local p, q = dense[j], dense[j % #dense + 1]
		local span = (if j == #dense then total else lengths[j + 1]) - lengths[j]
		local t = (target - lengths[j]) / span
		track.samples[i] = {
			x = p[1] + (q[1] - p[1]) * t - centreX,
			z = p[2] + (q[2] - p[2]) * t - centreZ,
			y = height(map.heights, (i - 1) / n),
			s = (i - 1) * track.spacing,
		}
	end
	for i, sample in track.samples do
		local a, b = track.samples[(i - 2) % n + 1], track.samples[i % n + 1]
		local dx, dz = b.x - a.x, b.z - a.z
		local size = math.sqrt(dx * dx + dz * dz)
		sample.tx, sample.tz = dx / size, dz / size
		sample.yaw = math.atan2(-sample.tx, -sample.tz)
	end
	for i, sample in track.samples do
		local a, b = track.samples[(i - 4) % n + 1], track.samples[(i + 2) % n + 1]
		local turn = (b.yaw - a.yaw + math.pi) % (2 * math.pi) - math.pi
		sample.radius = 6 * track.spacing / math.max(math.abs(turn), 1e-4)
		sample.bend = math.sign(turn) -- 1 turns left, -1 right
	end
	return track
end

-- Sample at a distance along the lap (wraps).
function Track.at(track, s: number)
	return track.samples[math.floor((s % track.length) / track.spacing) % track.count + 1]
end

-- A point `side` studs right of the centre line at distance s. Returns x, y, z, yaw.
function Track.point(track, s: number, side: number)
	local i = math.floor((s % track.length) / track.spacing) % track.count + 1
	local a, b = track.samples[i], track.samples[i % track.count + 1]
	local t = (s % track.length) / track.spacing % 1
	local x, z = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
	return x - a.tz * side, a.y + (b.y - a.y) * t, z + a.tx * side, a.yaw
end

-- Nearest sample to (x, z). Returns index, distance along the lap, and signed offset (right is positive).
function Track.locate(track, x: number, z: number, hint: number?)
	local best, bestDistance = 1, math.huge
	local function try(i)
		local p = track.samples[i]
		local distance = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	if hint then
		for offset = -12, 12 do
			try((hint - 1 + offset) % track.count + 1)
		end
	end
	if not hint or bestDistance > track.width ^ 2 then
		for i = 1, track.count do
			try(i)
		end
	end
	local p = track.samples[best]
	local along = (x - p.x) * p.tx + (z - p.z) * p.tz
	local side = (x - p.x) * -p.tz + (z - p.z) * p.tx
	return best, (p.s + along) % track.length, side
end

return Track
