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
	assert(driftFor(0.5) == nil)
	assert(driftFor(0.9) == drift.tiers[1])
	assert(driftFor(1.8) == drift.tiers[2])
	assert(driftFor(2.8) == drift.tiers[3])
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
			local blocks = {}
			for _, block in map.blocks do
				table.insert(blocks, { s = block[1] * track.length, side = block[2] * map.width / 2 })
			end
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
						Bot.step(bot, Track, Physics, Config, track, blocks, 0, random, DT),
						time
					)
				end
				assert(racer.finishTime, profile.name .. " never finished, lap " .. racer.lap)
				if profile.name == "Mochi" then
					print(`  {id} {key}: Mochi lap about {math.round(racer.finishTime / 3)} s`)
				end
			end
		end)
	end
end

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
