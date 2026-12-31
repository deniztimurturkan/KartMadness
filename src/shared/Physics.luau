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

-- Do two kart outlines overlap? Each kart is a rectangle at (x, z) facing yaw. Returns the unit
-- normal from the first to the second and how deep they overlap, or nil when they are apart.
function Physics.overlap(config, ax: number, az: number, ayaw: number, bx: number, bz: number, byaw: number)
	local dx, dz = bx - ax, bz - az
	local forwards = { { -math.sin(ayaw), -math.cos(ayaw) }, { -math.sin(byaw), -math.cos(byaw) } }
	local depth, nx, nz = math.huge, 0, 0
	-- Rectangles are apart if any of their side directions separates them.
	for _, f in forwards do
		for _, axis in { f, { -f[2], f[1] } } do
			local reach = 0
			for _, g in forwards do
				local along = math.abs(axis[1] * g[1] + axis[2] * g[2])
				local across = math.abs(axis[2] * g[1] - axis[1] * g[2])
				reach += along * config.halfLength + across * config.halfWidth
			end
			local apart = dx * axis[1] + dz * axis[2]
			local overlap = reach - math.abs(apart)
			if overlap <= 0 then
				return nil
			end
			if overlap < depth then
				local sign = if apart < 0 then -1 else 1
				depth, nx, nz = overlap, axis[1] * sign, axis[2] * sign
			end
		end
	end
	return nx, nz, depth
end

-- How fast each kart is thrown off after touching. (nx, nz) is the normal from the first to the
-- second and (vx, vz) is the second's velocity minus the first's. 0 for a gentle touch.
function Physics.bump(config, nx: number, nz: number, vx: number, vz: number): number
	local closing = -(vx * nx + vz * nz)
	if closing > config.speed then
		return closing * (1 + config.bounce) / 2 + config.kick
	end
	return 0
end

return Physics
