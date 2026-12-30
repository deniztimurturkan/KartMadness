-- A closed track sampled evenly from a map's outline. Plain numbers only.
local Track = {}

local SPACING = 8

local function spline(a, b, c, d, t)
	return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ^ 3)
end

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

function Track.new(map)
	local points, count = map.points, #map.points
	local dense, lengths, total = {}, {}, 0
	for i = 1, count do
		local a, b = points[(i - 2) % count + 1], points[i]
		local c, d = points[i % count + 1], points[(i + 1) % count + 1]
		for step = 0, 19 do
			local t = step / 20
			table.insert(dense, { spline(a[1], b[1], c[1], d[1], t), spline(a[2], b[2], c[2], d[2], t) })
		end
	end
	for i, p in dense do
		local q = dense[i % #dense + 1]
		lengths[i] = total
		total += math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
	end

	local scale = map.length / total
	local centreX, centreY = 0, 0
	for _, p in points do
		centreX += p[1] / count
		centreY += p[2] / count
	end

	local n = math.round(map.length / SPACING)
	local track =
		{ samples = {}, count = n, length = map.length, spacing = map.length / n, width = map.width }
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
			x = (p[1] + (q[1] - p[1]) * t - centreX) * scale,
			z = (p[2] + (q[2] - p[2]) * t - centreY) * scale,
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
		local turn = math.abs((b.yaw - a.yaw + math.pi) % (2 * math.pi) - math.pi)
		sample.radius = 6 * track.spacing / math.max(turn, 1e-4)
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
