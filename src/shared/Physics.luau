-- Arcade driving rules on plain numbers.
local Physics = {}

local function approach(value: number, target: number, amount: number): number
	if value < target then
		return math.min(value + amount, target)
	end
	return math.max(value - amount, target)
end

-- throttle: -1 (brake/reverse) to 1 (gas). boost: strength, 0 when not boosting.
function Physics.forward(kart, surface, speed: number, throttle: number, boost: number, dt: number): number
	local boosting = boost > 0
	local limit = kart.topSpeed * (if boosting then 1 + boost else surface.speed)

	if boosting and throttle >= 0 then
		return approach(speed, limit, kart.boostAccel * dt)
	elseif throttle > 0 then
		if speed > limit then
			return approach(speed, limit, kart.overspeedDecay * dt)
		end
		local rate = if speed < 0 then kart.brake else kart.accel * throttle
		return math.min(speed + rate * dt, limit)
	elseif throttle < 0 then
		if speed > 0 then
			return math.max(speed + kart.brake * throttle * dt, 0)
		end
		return approach(speed, -kart.reverseSpeed * surface.speed, kart.accel * dt)
	end
	return approach(speed, 0, kart.coast * dt)
end

-- Sideways speed fades with grip; low grip (ice, drifting) keeps the slide.
function Physics.lateral(speed: number, grip: number, dt: number): number
	return speed * math.exp(-grip * dt)
end

-- Yaw change in radians per second. Positive turns left.
function Physics.yawRate(kart, drift, steer: number, speed: number, driftDirection: number): number
	if driftDirection ~= 0 then
		local tighten = steer * driftDirection * drift.steerInfluence
		return -driftDirection * (drift.turnRate + tighten)
	end
	local authority = math.clamp(speed / kart.fullTurnSpeed, -1, 1)
	return -steer * kart.turnRate * authority
end

return Physics
