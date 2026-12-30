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
test("a weaker boost never replaces a stronger one", function()
	local state = Boost.new()
	Boost.apply(state, 1.5, 0.35)
	Boost.apply(state, 0.5, 0.25)
	assert(state.timeLeft == 1.5 and state.strength == 0.35)
	Boost.step(state, 2)
	assert(state.timeLeft == 0 and state.strength == 0)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
