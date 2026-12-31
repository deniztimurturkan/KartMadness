-- Item boxes, bananas and gumballs on plain numbers, so a server can run the same rules later.
-- An entity is { x, y, z, yaw, speed, place, record }; record is what Items.record() returns.
local Items = {}

Items.kinds = { "berry", "banana", "gumball", "shield" }

local BOX_SIDES = { -0.6, -0.2, 0.2, 0.6 }

function Items.record()
	return { held = nil :: string?, ready = 0, shield = 0, safe = 0 }
end

-- rows: fractions of the lap that get a row of four boxes.
function Items.new(Track, track, rows)
	local state = { boxes = {}, bananas = {}, balls = {}, nextId = 0 }
	for _, fraction in rows do
		for _, side in BOX_SIDES do
			local x, y, z = Track.point(track, fraction * track.length, side * track.width / 2)
			table.insert(state.boxes, { x = x, y = y, z = z, wait = 0 })
		end
	end
	return state
end

-- random: 0..1. odds are percentages in the order of Items.kinds.
function Items.roll(config, place: number, random: number): string
	local odds = config.odds[math.clamp(place, 1, #config.odds)]
	local total = 0
	for index, kind in Items.kinds do
		total += odds[index]
		if random * 100 < total then
			return kind
		end
	end
	return Items.kinds[1]
end

-- Does any part of the kart reach the object? The kart is its whole outline, not just its middle.
function Items.touches(config, entity, object, reach: number): boolean
	if math.abs(object.y - entity.y) >= 6 then
		return false
	end
	local dx, dz = object.x - entity.x, object.z - entity.z
	local fx, fz = -math.sin(entity.yaw), -math.cos(entity.yaw)
	local along = math.abs(dx * fx + dz * fz)
	local across = math.abs(dz * fx - dx * fz)
	return along < config.halfLength + reach and across < config.halfWidth + reach
end

-- Uses the held item. Returns its kind, or nil if there is nothing ready. The caller applies
-- the berry's boost.
function Items.use(state, config, who: number, entity): string?
	local record = entity.record
	local kind = record.held
	if not kind or record.ready > 0 then
		return nil
	end
	record.held = nil
	state.nextId += 1
	local fx, fz = -math.sin(entity.yaw), -math.cos(entity.yaw)
	if kind == "shield" then
		record.shield = config.shield.duration
	elseif kind == "banana" then
		table.insert(state.bananas, {
			x = entity.x - fx * 7,
			y = entity.y,
			z = entity.z - fz * 7,
			owner = who,
			age = 0,
			id = state.nextId,
		})
	elseif kind == "gumball" then
		local speed = math.max(entity.speed, 0) + config.gumball.speed
		table.insert(state.balls, {
			x = entity.x + fx * 6,
			y = entity.y,
			z = entity.z + fz * 6,
			vx = fx * speed,
			vz = fz * speed,
			bounces = 0,
			owner = who,
			age = 0,
			index = nil :: number?,
			id = state.nextId,
		})
	end
	return kind
end

local function strike(config, events, who: number, entity, by: string)
	local record = entity.record
	if record.shield > 0 then
		record.shield, record.safe = 0, 0.5
		table.insert(events, { kind = "blocked", who = who, by = by })
	elseif record.safe <= 0 then
		local spin = config[by].spin
		record.safe = spin + config.protection
		table.insert(events, { kind = "hit", who = who, by = by, spin = spin })
	end
end

-- Moves everything on by dt. Returns a list of pickup / hit / blocked events.
function Items.step(state, Track, track, config, entities, random: () -> number, dt: number)
	local events = {}
	for _, entity in entities do
		local record = entity.record
		record.ready = math.max(0, record.ready - dt)
		record.shield = math.max(0, record.shield - dt)
		record.safe = math.max(0, record.safe - dt)
	end

	for _, box in state.boxes do
		box.wait = math.max(0, box.wait - dt)
		for who, entity in entities do
			if box.wait == 0 and Items.touches(config, entity, box, config.boxReach) then
				box.wait = config.respawn
				if not entity.record.held then
					entity.record.held = Items.roll(config, entity.place, random())
					entity.record.ready = config.roulette
					table.insert(events, { kind = "pickup", who = who })
				end
			end
		end
	end

	for index = #state.bananas, 1, -1 do
		local banana = state.bananas[index]
		banana.age += dt
		for who, entity in entities do
			if (who ~= banana.owner or banana.age > 0.7) and Items.touches(config, entity, banana, 1.2) then
				strike(config, events, who, entity, "banana")
				table.remove(state.bananas, index)
				break
			end
		end
	end

	local edge = track.width / 2 + 4
	for index = #state.balls, 1, -1 do
		local ball = state.balls[index]
		ball.age += dt
		ball.x += ball.vx * dt
		ball.z += ball.vz * dt
		local nearest, s, side = Track.locate(track, ball.x, ball.z, ball.index)
		ball.index = nearest
		local sample = track.samples[nearest]
		local _, y = Track.point(track, s, 0)
		ball.y = y
		if math.abs(side) > edge then
			-- Bounce: flip the part of the velocity that points off the road.
			local nx, nz = -sample.tz, sample.tx
			local out = ball.vx * nx + ball.vz * nz
			if out * side > 0 then
				ball.vx -= 2 * out * nx
				ball.vz -= 2 * out * nz
				ball.bounces += 1
			end
			ball.x, _, ball.z = Track.point(track, s, math.clamp(side, -edge, edge))
		end
		local gone = ball.bounces > config.gumball.bounces or ball.age > config.gumball.life
		for who, entity in entities do
			if
				not gone
				and (who ~= ball.owner or ball.age > 0.6)
				and Items.touches(config, entity, ball, 1.7)
			then
				strike(config, events, who, entity, "gumball")
				gone = true
			end
		end
		if gone then
			table.remove(state.balls, index)
		end
	end

	return events
end

return Items
