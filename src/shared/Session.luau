-- One race as the server sees it: countdown, bots, laps, items and results. Plain numbers only.
-- lib is { Track, Race, Bot, Items, Physics }, passed in because shared modules require nothing.
-- The player's own kart drives on their device; the server only accepts positions it could have
-- reached, and decides everything that follows from them.
local Session = {}

local PLAYER_SLOT = 6
local COUNTDOWN = 3.5
local AWAY = 2.5 -- seconds the rescue balloon takes

-- Grid of 4 rows by 2 columns behind the line. Returns x, y, z, yaw.
function Session.grid(Track, track, slot: number)
	local row, column = (slot - 1) // 2, (slot - 1) % 2
	return Track.point(track, track.length - 14 - row * 11 - column * 4, if column == 0 then -10 else 10)
end

Session.playerSlot = PLAYER_SLOT

-- Coins weave across the road, spread round the lap.
function Session.coinSpots(Track, track, config)
	local spots = {}
	for i = 1, config.economy.coinsPerLap do
		local fraction = (i - 0.5) / config.economy.coinsPerLap
		local x, y, z = Track.point(track, fraction * track.length, math.sin(i * 1.9) * track.width * 0.3)
		table.insert(spots, { x = x, y = y, z = z, taken = -1 }) -- taken: the lap it was collected on
	end
	return spots
end

function Session.new(lib, config, map, difficulty, random: () -> number)
	local track = lib.Track.new(map)
	local course = { blocks = {}, pads = {} }
	for key, list in course do
		for _, item in map[key] do
			table.insert(list, { s = item[1] * track.length, side = item[2] * map.width / 2 })
		end
	end
	local session = {
		lib = lib,
		config = config,
		random = random,
		track = track,
		course = course,
		phase = "countdown", -- countdown, race, results
		timer = -COUNTDOWN,
		bots = {},
		items = lib.Items.new(lib.Track, track, map.boxes),
		events = {},
		coins = Session.coinSpots(lib.Track, track, config), -- they come back every lap
		picked = 0, -- track coins collected
	}
	local profile = 0
	for slot = 1, #lib.Bot.roster + 1 do
		local x, y, z, yaw = Session.grid(lib.Track, track, slot)
		local racer = lib.Race.new(track.length)
		racer.s = track.length - 14 - (slot - 1) // 2 * 11 - (slot - 1) % 2 * 4
		if slot == PLAYER_SLOT then
			session.me = {
				racer = racer,
				record = lib.Items.record(),
				x = x,
				y = y + config.kart.ballRadius,
				z = z,
				yaw = yaw,
				vx = 0,
				vz = 0,
				index = nil :: number?,
				away = 0,
				spin = 0,
				since = 0, -- seconds since the last accepted position
			}
		else
			profile += 1
			local who = lib.Bot.roster[profile]
			local driver = lib.Bot.new(who, difficulty, random)
			driver.x, driver.y, driver.z, driver.yaw = x, y, z, yaw
			table.insert(session.bots, {
				driver = driver,
				racer = racer,
				name = who.name,
				record = lib.Items.record(),
				wait = nil :: number?,
				bumpWait = 0,
			})
		end
	end
	return session
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e5
end

-- A position and velocity from the player's device. Returns false if it could not be true.
function Session.report(session, x, y, z, yaw, vx, vz): boolean
	-- Each one by name: a loop over a list would skip over a missing value.
	if not (finite(x) and finite(y) and finite(z) and finite(yaw) and finite(vx) and finite(vz)) then
		return false
	end
	local me, net = session.me, session.config.net
	local moved = math.sqrt((x - me.x) ^ 2 + (z - me.z) ^ 2)
	if session.phase == "countdown" or me.away > 0 or moved > net.maxSpeed * me.since + net.slack then
		return false
	end
	local speed = math.sqrt(vx * vx + vz * vz)
	if speed > net.maxSpeed then
		vx, vz = vx * net.maxSpeed / speed, vz * net.maxSpeed / speed
	end
	me.x, me.y, me.z, me.yaw, me.vx, me.vz = x, y, z, yaw, vx, vz
	me.since = 0
	return true
end

-- The rescue balloon: back to the middle of the road at the last place reached.
function Session.rescue(session)
	local me = session.me
	if session.phase ~= "race" or me.away > 0 then
		return
	end
	local x, y, z, yaw = session.lib.Track.point(session.track, me.racer.s, 0)
	me.x, me.y, me.z, me.yaw = x, y + session.config.kart.ballRadius, z, yaw
	me.vx, me.vz, me.away = 0, 0, AWAY
end

local function place(session, racer): number
	local Race = session.lib.Race
	local result = 1
	if session.me.racer ~= racer and Race.ahead(session.me.racer, racer) then
		result += 1
	end
	for _, rival in session.bots do
		if rival.racer ~= racer and Race.ahead(rival.racer, racer) then
			result += 1
		end
	end
	return result
end

-- Entity 1 is the player; bot i is entity i + 1. Out of play means out of reach (y far away).
local function entities(session)
	local me = session.me
	local out = session.phase ~= "race" or me.away > 0
	local list = {
		{
			x = me.x,
			y = if out then 1e6 else me.y - session.config.kart.ballRadius,
			z = me.z,
			yaw = me.yaw,
			speed = -math.sin(me.yaw) * me.vx - math.cos(me.yaw) * me.vz,
			place = place(session, me.racer),
			record = me.record,
		},
	}
	for i, rival in session.bots do
		local driver = rival.driver
		list[i + 1] = {
			x = driver.x,
			y = if rival.racer.finishTime then 1e6 else driver.y,
			z = driver.z,
			yaw = driver.yaw,
			speed = driver.speed,
			place = place(session, rival.racer),
			record = rival.record,
		}
	end
	return list
end

local function useItem(session, who: number, list)
	local used = session.lib.Items.use(session.items, session.config.items, who, list[who])
	if used == "berry" then
		local berry = session.config.items.berry
		if who == 1 then
			table.insert(
				session.events,
				{ kind = "boost", duration = berry.duration, strength = berry.strength }
			)
		else
			session.lib.Bot.boost(session.bots[who - 1].driver, berry.duration, berry.strength)
		end
	end
end

-- The player pressed the item button.
function Session.use(session)
	local me = session.me
	if session.phase == "race" and me.away <= 0 and me.spin <= 0 then
		useItem(session, 1, entities(session))
	end
end

local function velocityOf(driver): (number, number)
	return -math.sin(driver.yaw) * driver.speed + driver.knockX,
		-math.cos(driver.yaw) * driver.speed + driver.knockZ
end

local function throwBot(session, index: number, x: number, z: number)
	local driver = session.bots[index].driver
	driver.knockX += x
	driver.knockZ += z
	driver.speed *= 0.9
	table.insert(session.events, { kind = "hop", bot = index })
end

local function bump(session, dt: number)
	local Physics, config = session.lib.Physics, session.config.bump
	local me, bots = session.me, session.bots
	for i, a in bots do
		local first = a.driver
		for j = i + 1, #bots do
			local second = bots[j].driver
			local nx, nz, overlap =
				Physics.overlap(config, first.x, first.z, first.yaw, second.x, second.z, second.yaw)
			if nx then
				local avx, avz = velocityOf(first)
				local bvx, bvz = velocityOf(second)
				first.x, first.z = first.x - nx * overlap / 2, first.z - nz * overlap / 2
				second.x, second.z = second.x + nx * overlap / 2, second.z + nz * overlap / 2
				local throw = Physics.bump(config, nx, nz, bvx - avx, bvz - avz)
				if throw > 0 then
					throwBot(session, i, -nx * throw, -nz * throw)
					throwBot(session, j, nx * throw, nz * throw)
				end
			end
		end

		a.bumpWait = math.max(0, a.bumpWait - dt)
		if session.phase == "countdown" or me.away > 0 then
			continue
		end
		if math.abs(first.y + session.config.kart.ballRadius - me.y) >= 6 then
			continue
		end
		local nx, nz, overlap = Physics.overlap(config, first.x, first.z, first.yaw, me.x, me.z, me.yaw)
		if nx then
			local vx, vz = velocityOf(first)
			-- The player's device pushes its own half of the overlap.
			first.x, first.z = first.x - nx * overlap / 2, first.z - nz * overlap / 2
			local throw = Physics.bump(config, nx, nz, me.vx - vx, me.vz - vz)
			-- Wait a moment so an out-of-date position can't count the same hit twice.
			if throw > 0 and a.bumpWait == 0 then
				a.bumpWait = 0.4
				throwBot(session, i, -nx * throw, -nz * throw)
				table.insert(session.events, { kind = "bump", x = nx * throw, z = nz * throw })
			end
		end
	end
end

local function finish(session)
	session.phase = "results"
	local Race = session.lib.Race
	local rows = { { name = "Pip (you)", time = session.timer } }
	for _, rival in session.bots do
		local time = rival.racer.finishTime
		if not time then
			local left = Race.LAPS * session.track.length - Race.progress(rival.racer)
			time = session.timer + left / math.max(rival.driver.speed, 50)
		end
		table.insert(rows, { name = rival.name, time = time })
	end
	table.sort(rows, function(a, b)
		return a.time < b.time
	end)
	local position = 1
	for index, row in rows do
		if row.name == "Pip (you)" then
			position = index
		end
	end
	table.insert(session.events, {
		kind = "finish",
		rows = rows,
		place = position,
		time = session.timer,
		picked = session.picked,
	})
end

local function race(session, dt: number)
	local lib, config, track, me = session.lib, session.config, session.track, session.me
	local random = session.random

	me.since += dt
	me.spin = math.max(0, me.spin - dt)
	if me.away > 0 then
		me.away = math.max(0, me.away - dt)
	else
		local index, s = lib.Track.locate(track, me.x, me.z, me.index)
		me.index = index
		lib.Race.update(me.racer, s, session.timer)
	end

	for _, rival in session.bots do
		local gap = lib.Race.progress(me.racer) - lib.Race.progress(rival.racer)
		local s =
			lib.Bot.step(rival.driver, lib.Track, lib.Physics, config, track, session.course, gap, random, dt)
		lib.Race.update(rival.racer, s, session.timer)
	end
	bump(session, dt)

	-- Bots wait a moment, then use what they hold.
	local list = entities(session)
	for i, rival in session.bots do
		local record, driver = rival.record, rival.driver
		if record.held and record.ready <= 0 and driver.spin <= 0 and not rival.racer.finishTime then
			if not rival.wait then
				local window = driver.difficulty.itemWait
				rival.wait = (window[1] + (window[2] - window[1]) * random()) * (driver.profile.patience or 1)
			end
			rival.wait -= dt
			if rival.wait <= 0 then
				rival.wait = nil
				useItem(session, i + 1, list)
			end
		end
	end

	for _, event in lib.Items.step(session.items, lib.Track, track, config.items, list, random, dt) do
		if event.kind == "hit" then
			if event.who == 1 then
				me.spin = event.spin
				table.insert(session.events, { kind = "spin", time = event.spin })
			else
				session.bots[event.who - 1].driver.spin = event.spin
			end
		end
	end

	local mine = list[1]
	for _, coin in session.coins do
		if coin.taken ~= me.racer.lap and lib.Items.touches(config.items, mine, coin, 1.5) then
			coin.taken = me.racer.lap
			session.picked += 1
			table.insert(session.events, { kind = "coin" })
		end
	end

	if session.phase == "race" and me.racer.finishTime then
		finish(session)
	end
end

-- Moves the race on by dt and returns what happened: go, boost, spin, bump, hop and finish.
function Session.step(session, dt: number)
	session.timer += dt
	if session.phase == "countdown" then
		if session.timer >= 0 then
			session.timer = 0
			session.phase = "race"
			for _, rival in session.bots do
				if session.random() > rival.driver.profile.mistakes * 0.4 then
					session.lib.Bot.boost(rival.driver, 0.6 + session.random() * 0.6, 0.3)
				end
			end
			table.insert(session.events, { kind = "go" })
		end
	else
		race(session, dt)
	end
	local events = session.events
	session.events = {}
	return events
end

-- Everything the player's device needs to draw the race.
function Session.snapshot(session)
	local me = session.me
	local snapshot = {
		phase = session.phase,
		timer = session.timer,
		place = place(session, me.racer),
		lap = math.min(me.racer.lap + 1, session.lib.Race.LAPS),
		s = me.racer.s,
		held = me.record.held,
		rolling = me.record.ready > 0,
		shields = { me.record.shield > 0 },
		bots = {},
		taken = {},
		bananas = {},
		balls = {},
		picked = session.picked,
		gone = {}, -- coins already collected this lap
	}
	for i, coin in session.coins do
		snapshot.gone[i] = coin.taken == me.racer.lap
	end
	for i, rival in session.bots do
		local driver = rival.driver
		local vx, vz = velocityOf(driver)
		snapshot.shields[i + 1] = rival.record.shield > 0
		snapshot.bots[i] = {
			x = driver.x,
			y = driver.y,
			z = driver.z,
			yaw = driver.yaw,
			speed = driver.speed,
			steer = driver.steer,
			spin = driver.spin,
			vx = vx,
			vz = vz,
		}
	end
	for i, box in session.items.boxes do
		snapshot.taken[i] = box.wait > 0
	end
	for _, kind in { "bananas", "balls" } do
		for i, object in session.items[kind] do
			snapshot[kind][i] = { id = object.id, x = object.x, y = object.y, z = object.z }
		end
	end
	return snapshot
end

return Session
