local process = require("@lune/process")
local Config = require("../src/shared/Config")
local Boost = require("../src/shared/Boost")
local Drift = require("../src/shared/Drift")
local Physics = require("../src/shared/Physics")

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, message = pcall(body)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(message))
	end
end

local kart, drift, road = Config.kart, Config.drift, Config.surfaces.road
local DT = 1 / 60

local function drive(surface, speed, throttle, boost, seconds)
	for _ = 1, math.round(seconds / DT) do
		speed = Physics.forward(kart, surface, speed, throttle, boost, DT)
	end
	return speed
end

local function driftFor(seconds)
	local state = Drift.new()
	Drift.step(state, drift, true, 1, 60, true, DT)
	Drift.step(state, drift, true, 1, 60, true, seconds)
	return Drift.step(state, drift, false, 0, 60, true, DT)
end

test("gas reaches top speed and stops there", function()
	assert(drive(road, 0, 1, 0, 5) == kart.topSpeed)
end)
test("mud is slower than sand is slower than road", function()
	local mud = drive(Config.surfaces.mud, 0, 1, 0, 5)
	local sand = drive(Config.surfaces.sand, 0, 1, 0, 5)
	assert(mud < sand and sand < kart.topSpeed)
end)
test("boost exceeds top speed, then fades", function()
	local fast = drive(road, kart.topSpeed, 1, 0.3, 1)
	assert(fast > kart.topSpeed)
	assert(drive(road, fast, 1, 0, 3) == kart.topSpeed)
end)
test("brake stops, then reverses", function()
	assert(drive(road, 50, -1, 0, 5) == -kart.reverseSpeed)
end)
test("coasting stops", function()
	assert(drive(road, 50, 0, 0, 5) == 0)
end)
test("ice keeps more slide than road", function()
	assert(Physics.lateral(10, Config.surfaces.ice.grip, 0.5) > Physics.lateral(10, road.grip, 0.5))
end)
test("steering right turns right, and flips in reverse", function()
	assert(Physics.yawRate(kart, drift, 1, 40, 0) < 0)
	assert(Physics.yawRate(kart, drift, 1, -20, 0) > 0)
	assert(Physics.yawRate(kart, drift, 1, 0, 0) == 0)
end)
test("counter-steering widens a drift without reversing it", function()
	local tight = Physics.yawRate(kart, drift, 1, 60, 1)
	local wide = Physics.yawRate(kart, drift, -1, 60, 1)
	assert(tight < wide and wide < 0)
end)
test("drift tiers", function()
	assert(driftFor(drift.tiers[1].held - 0.1) == nil)
	for _, tier in drift.tiers do
		assert(driftFor(tier.held) == tier)
	end
end)
test("no drift when slow or going straight", function()
	local state = Drift.new()
	Drift.step(state, drift, true, 1, 5, true, DT)
	Drift.step(state, drift, true, 0, 60, true, DT)
	assert(state.direction == 0)
end)
test("slowing down cancels a drift", function()
	local state = Drift.new()
	Drift.step(state, drift, true, -1, 60, true, DT)
	assert(state.direction == -1)
	Drift.step(state, drift, true, -1, 5, true, DT)
	assert(state.direction == 0)
end)
test("rough ground ends a drift without a boost and blocks new ones", function()
	assert(Config.surfaces.sand.drift == false and Config.surfaces.mud.drift == false)
	local state = Drift.new()
	Drift.step(state, drift, true, 1, 60, true, DT)
	Drift.step(state, drift, true, 1, 60, true, 2)
	assert(Drift.step(state, drift, true, 1, 60, true, DT, false) == nil)
	assert(state.direction == 0 and state.charge == 0)
	Drift.step(state, drift, true, 1, 60, true, DT, false)
	assert(state.direction == 0)
end)
test("a weaker boost never replaces a stronger one", function()
	local state = Boost.new()
	Boost.apply(state, 1.5, 0.35)
	Boost.apply(state, 0.5, 0.25)
	assert(state.timeLeft == 1.5 and state.strength == 0.35)
	Boost.step(state, 2)
	assert(state.timeLeft == 0 and state.strength == 0)
end)

local Maps = require("../src/shared/Maps")
local Track = require("../src/shared/Track")
local Race = require("../src/shared/Race")
local Bot = require("../src/shared/Bot")

local function courseOf(map, track)
	local course = { blocks = {}, pads = {} }
	for key, list in course do
		for _, item in map[key] do
			table.insert(list, { s = item[1] * track.length, side = item[2] * map.width / 2 })
		end
	end
	return course
end

test("kart outlines touch side by side and nose to tail", function()
	local bump = Config.bump
	local width, length = bump.halfWidth * 2, bump.halfLength * 2
	assert(Physics.overlap(bump, 0, 0, 0, width + 0.1, 0, 0) == nil)
	local nx, nz, depth = Physics.overlap(bump, 0, 0, 0, width - 1, 0, 0)
	assert(nx == 1 and math.abs(nz) < 1e-6 and math.abs(depth - 1) < 1e-6)
	assert(Physics.overlap(bump, 0, 0, 0, 0, -length - 0.1, 0) == nil)
	local _, ahead = Physics.overlap(bump, 0, 0, 0, 0, -length + 1, 0)
	assert(math.abs(ahead + 1) < 1e-6)
	-- A kart turned sideways takes up its length across the road.
	assert(Physics.overlap(bump, 0, 0, 0, width + 0.1, 0, math.pi / 2))
end)
test("only a fast hit throws karts apart", function()
	local bump = Config.bump
	assert(Physics.bump(bump, 1, 0, -1, 0) == 0)
	assert(Physics.bump(bump, 1, 0, -20, 0) > 20)
	assert(Physics.bump(bump, 1, 0, 20, 0) == 0)
end)
test("normal steering cannot turn as tightly as a drift", function()
	local steering = math.abs(Physics.yawRate(kart, drift, 1, kart.topSpeed, 0))
	local drifting = math.abs(Physics.yawRate(kart, drift, 1, kart.topSpeed, 1))
	assert(drifting > steering * 1.5)
end)

for _, id in Maps.order do
	local map = Maps[id]
	local track = Track.new(map)
	test(id .. ": turns, slopes and spacing are drivable", function()
		local tightest, steepest = math.huge, 0
		for i, sample in track.samples do
			local following = track.samples[i % track.count + 1]
			tightest = math.min(tightest, sample.radius)
			steepest = math.max(steepest, math.abs(following.y - sample.y) / track.spacing)
		end
		print(`  {id}: tightest radius {math.floor(tightest)}, steepest {math.round(steepest * 1000) / 10}%`)
		assert(tightest > map.width / 2 + map.shoulder, "inner rail would fold: " .. tightest)
		assert(steepest < 0.14, "too steep: " .. steepest)
	end)
	test(id .. ": corners are flat, so road slabs can't make ledges", function()
		for i, sample in track.samples do
			if sample.radius < 400 then
				for _, offset in { -1, 1 } do
					local other = track.samples[(i - 1 + offset) % track.count + 1]
					assert(
						math.abs(other.y - sample.y) < 0.05,
						`slope in a corner at {sample.s / track.length}: {other.y - sample.y}`
					)
				end
			end
		end
	end)
	test(id .. ": road never crosses or touches itself", function()
		local clear = map.width + map.shoulder * 2
		for i, a in track.samples do
			for j, b in track.samples do
				local apart = math.min(math.abs(a.s - b.s), track.length - math.abs(a.s - b.s))
				if apart > clear * 2.5 then
					local distance = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
					assert(distance > clear, `samples {i} and {j} are {distance} apart`)
				end
			end
		end
	end)
	for key, difficulty in Bot.difficulties do
		test(`{id}: {key} bots finish three laps`, function()
			local state = 7
			local function random()
				state = (state * 48271) % 2147483647
				return state / 2147483647
			end
			local course = courseOf(map, track)
			local fastest, slowest = math.huge, 0
			for _, profile in Bot.roster do
				local bot = Bot.new(profile, difficulty, random)
				local start = track.length - 40
				local x, y, z, yaw = Track.point(track, start, 0)
				bot.x, bot.y, bot.z, bot.yaw = x, y, z, yaw
				local racer = Race.new(track.length)
				racer.s = start
				local time = 0
				while not racer.finishTime and time < 400 do
					time += DT
					Race.update(
						racer,
						Bot.step(bot, Track, Physics, Config, track, course, 0, random, DT),
						time
					)
				end
				assert(racer.finishTime, profile.name .. " never finished, lap " .. racer.lap)
				fastest, slowest = math.min(fastest, racer.finishTime), math.max(slowest, racer.finishTime)
			end
			print(`  {id} {key}: laps {math.round(fastest / 3)} to {math.round(slowest / 3)} s`)
			assert(slowest - fastest > 6, "bots finish in a bunch")
		end)
	end
end

local Items = require("../src/shared/Items")

local function entity(x: number, z: number, place: number?)
	return { x = x, y = 0, z = z, yaw = 0, speed = 60, place = place or 4, record = Items.record() }
end

test("item odds add to 100 and leaders never roll a berry-heavy mix", function()
	for place, odds in Config.items.odds do
		local total = 0
		for _, chance in odds do
			total += chance
		end
		assert(total == 100, "place " .. place)
	end
	assert(Items.roll(Config.items, 8, 0) == "berry")
	assert(Items.roll(Config.items, 8, 0.999) == "shield")
	assert(Items.roll(Config.items, 1, 0.2) == "banana")
end)
test("a box gives one item, then respawns", function()
	local track = Track.new(Maps.dunes)
	local state = Items.new(Track, track, { 0.03 })
	local box = state.boxes[1]
	local driver = entity(box.x, box.z)
	Items.step(state, Track, track, Config.items, { driver }, function()
		return 0
	end, DT)
	assert(driver.record.held == "berry" and box.wait == Config.items.respawn)
	assert(Items.use(state, Config.items, 1, driver) == nil, "usable during the roulette")
	driver.record.ready = 0
	assert(Items.use(state, Config.items, 1, driver) == "berry" and driver.record.held == nil)
end)
test("a box or coin counts if any part of the kart reaches it", function()
	local driver = entity(0, 0) -- facing -z
	local items = Config.items
	assert(Items.touches(items, driver, { x = 4.5, y = 0, z = 0 }, 1.8), "wheel on the box")
	assert(Items.touches(items, driver, { x = 0, y = 0, z = -5 }, 1.8), "nose on the box")
	assert(not Items.touches(items, driver, { x = 6, y = 0, z = 0 }, 1.8))
	driver.yaw = math.pi / 2
	assert(Items.touches(items, driver, { x = -5, y = 0, z = 0 }, 1.8), "nose follows the heading")
end)
test("a banana spins a rival once, and a shield blocks it", function()
	local track = Track.new(Maps.dunes)
	local function drop(victim)
		local state = Items.new(Track, track, {})
		local owner = entity(0, 0)
		owner.record.held = "banana"
		Items.use(state, Config.items, 1, owner)
		victim.x, victim.z = state.bananas[1].x, state.bananas[1].z
		local events = Items.step(state, Track, track, Config.items, { owner, victim }, math.random, DT)
		assert(#state.bananas == 0)
		return events
	end
	local victim = entity(0, 0)
	assert(drop(victim)[1].kind == "hit")
	assert(#drop(victim) == 0, "hit again while protected")
	local shielded = entity(0, 0)
	shielded.record.shield = 5
	assert(drop(shielded)[1].kind == "blocked" and shielded.record.shield == 0)
end)
test("a gumball bounces off the edges and then disappears", function()
	local track = Track.new(Maps.dunes)
	local state = Items.new(Track, track, {})
	local x, _, z, yaw = Track.point(track, 100, 0)
	local shooter = entity(x, z)
	shooter.yaw = yaw + 1
	shooter.record.held = "gumball"
	Items.use(state, Config.items, 1, shooter)
	local most = 0
	for _ = 1, 60 * 8 do
		local ball = state.balls[1]
		if ball then
			most = math.max(most, ball.bounces)
			local _, _, side = Track.locate(track, ball.x, ball.z)
			assert(math.abs(side) <= track.width / 2 + 6, "left the road")
		end
		Items.step(state, Track, track, Config.items, {}, math.random, DT)
	end
	assert(most >= 1 and #state.balls == 0)
end)

local Session = require("../src/shared/Session")
local lib = { Track = Track, Race = Race, Bot = Bot, Items = Items, Physics = Physics }

local function session()
	local state = 11
	return Session.new(lib, Config, Maps.dunes, Bot.difficulties.zippy, function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end)
end

local function run(race, seconds)
	local seen = {}
	for _ = 1, math.round(seconds / DT) do
		for _, event in Session.step(race, DT) do
			seen[event.kind] = event
		end
	end
	return seen
end

test("the server counts down, then starts", function()
	local race = session()
	local me = race.me
	assert(not Session.report(race, me.x + 1, me.y, me.z, me.yaw, 0, 0), "moved during the countdown")
	assert(run(race, 4).go and race.phase == "race")
end)
test("the server refuses positions no kart could reach", function()
	local race = session()
	run(race, 4)
	local me = race.me
	local x, z = me.x, me.z
	assert(not Session.report(race, x + 400, me.y, z, me.yaw, 0, 0))
	assert(not Session.report(race, 0 / 0, me.y, z, me.yaw, 0, 0))
	assert(not Session.report(race, "1", me.y, z, me.yaw, 0, 0))
	assert(not Session.report(race, x, me.y, z, nil, 0, 0), "a missing value got through")
	assert(me.x == x)
	run(race, 0.1)
	assert(Session.report(race, x + 5, me.y, z, me.yaw, 70, 0) and me.x == x + 5)
end)
test("jumping about the lap does not count as racing it", function()
	local race = session()
	run(race, 4)
	for _ = 1, 40 do
		for _, fraction in { 0.05, 0.55, 0.95 } do
			local x, y, z, yaw = Track.point(race.track, fraction * race.track.length, 0)
			Session.report(race, x, y + 2, z, yaw, 0, 0)
			run(race, DT)
		end
	end
	assert(race.me.racer.lap == 0 and race.phase == "race")
end)
test("rescue puts the kart back on the road and out of play", function()
	local race = session()
	run(race, 4)
	Session.rescue(race)
	local _, _, side = Track.locate(race.track, race.me.x, race.me.z)
	assert(math.abs(side) < 1 and race.me.away > 0)
end)

local Profile = require("../src/shared/Profile")

test("finishing pays by place and difficulty, with one-time bonuses", function()
	local profile = Profile.new()
	local first = Profile.finish(profile, Config, "dunes", "zoomy", 1, 120, 10)
	assert(first.finish == 156 and first.picked == 50 and first.clear == 250 and first.best == 0)
	assert(profile.coins == 456 and first.total == 456)
	local again = Profile.finish(profile, Config, "dunes", "chill", 8, 110, 0)
	assert(again.finish == 12 and again.clear == 0 and again.best == 25 and profile.best.dunes == 110)
end)
test("karts cost coins and must be owned to drive", function()
	local profile = Profile.new()
	assert(not Profile.buy(profile, Config, "cloud"))
	assert(not Profile.select(profile, "cloud"))
	profile.coins = 600
	assert(Profile.buy(profile, Config, "cloud") and profile.coins == 100 and profile.kart == "cloud")
	assert(not Profile.buy(profile, Config, "cloud"))
	assert(not Profile.buy(profile, Config, "nonsense"))
end)
test("a damaged save loads as something sensible", function()
	local profile = Profile.load(Config, { coins = -5, kart = "star", owned = { cloud = true, fake = true } })
	assert(
		profile.coins == 0 and profile.kart == "biscuit" and profile.owned.cloud and not profile.owned.fake
	)
	assert(Profile.load(Config, "junk").coins == 0)
end)
test("the best kart is only about 15% faster than the starter", function()
	local starter, best = Profile.tune(Config, "biscuit"), Profile.tune(Config, "star")
	assert(starter.topSpeed == kart.topSpeed)
	assert(best.topSpeed > starter.topSpeed and best.topSpeed <= starter.topSpeed * 1.15)
end)
test("track coins are picked up once a lap", function()
	local race = session()
	run(race, 4)
	local coin = race.coins[1]
	race.me.x, race.me.z, race.me.y = coin.x, coin.z, coin.y + 2
	run(race, DT)
	run(race, DT)
	assert(race.picked == 1)
end)

local Candy = require("../src/shared/Candy")

local function corners(mesh, face)
	return mesh.v[face[1]], mesh.v[face[2]], mesh.v[face[3]]
end

test("candy shapes face outwards and fit Roblox's mesh limits", function()
	for kind in Candy.kinds do
		if kind == "flag" then
			continue -- flat, one face each way
		end
		local mesh, volume = Candy.build(kind), 0
		for _, face in mesh.f do
			local a, b, c = corners(mesh, face)
			volume += a[1] * (b[2] * c[3] - b[3] * c[2]) - a[2] * (b[1] * c[3] - b[3] * c[1]) + a[3] * (b[1] * c[2] - b[2] * c[1])
		end
		assert(volume > 0, kind .. " is inside out")
		assert(#mesh.f < 20000 and #mesh.v < 60000, kind .. " is too big")
	end
end)
test("the candy road and banks face upwards", function()
	local track = Track.new(Maps.dunes)
	for index, mesh in Candy.ground(Track, track, 56, -5) do
		-- By area, so hair-thin slivers where ground meets the middle of a turn don't count much.
		local up, total = 0, 0
		for _, face in mesh.f do
			local a, b, c = corners(mesh, face)
			local area = (b[3] - a[3]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[3] - a[3])
			up += math.max(area, 0)
			total += math.abs(area)
		end
		assert(up > total * 0.98, `ground piece {index} faces down: {up / total}`)
		assert(#mesh.f < 20000)
	end
end)

test("cutting the track gives no lap", function()
	local racer = Race.new(800)
	for _, s in { 790, 10, 790, 10, 450, 5 } do
		Race.update(racer, s, 1)
	end
	assert(racer.lap == 0)
end)
test("full laps count and finish", function()
	local racer = Race.new(800)
	for step = 1, 3 * 80 + 1 do
		Race.update(racer, (step * 10) % 800, step)
	end
	assert(racer.lap == 3 and racer.finishTime == 240)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
