-- Bot drivers: same driving rules as the player, steering along the track. No Roblox types.
local Bot = {}

Bot.difficulties = {
	chill = { name = "Chill", speed = { 0.84, 0.92 }, mistakes = 0.25, tier = 1 },
	zippy = { name = "Zippy", speed = { 0.92, 0.98 }, mistakes = 0.12, tier = 2 },
	zoomy = { name = "Zoomy", speed = { 0.98, 1.04 }, mistakes = 0.04, tier = 3 },
}

-- line: preferred side of the road (-1..1). drifts: how often a corner is drifted.
Bot.roster = {
	{ name = "Mochi", color = "peach", line = -0.15, drifts = 1.0, mistakes = 0.7 },
	{ name = "Pudding", color = "butter", line = 0.2, drifts = 0.5, mistakes = 0.8 },
	{ name = "Sprout", color = "mint", line = 0.55, drifts = 0.7, mistakes = 1.2 },
	{ name = "Bubbles", color = "aqua", line = 0, drifts = 0.2, mistakes = 1.0 },
	{ name = "Maple", color = "apricot", line = -0.4, drifts = 0.8, mistakes = 1.0 },
	{ name = "Tofu", color = "cream", line = 0.35, drifts = 0.5, mistakes = 1.8 },
	{ name = "Nimbus", color = "lavender", line = -0.55, drifts = 0.8, mistakes = 0.6 },
}

function Bot.new(profile, difficulty, random: () -> number)
	local low, high = difficulty.speed[1], difficulty.speed[2]
	return {
		profile = profile,
		difficulty = difficulty,
		skill = low + (high - low) * random(),
		speed = 0,
		x = 0,
		y = 0,
		z = 0,
		yaw = 0,
		index = nil :: number?,
		cornering = 0, -- seconds spent in the current corner
		willDrift = false,
		fumble = 0, -- seconds left of a mistake
		boost = 0,
		boostStrength = 0,
	}
end

-- blocks: { { s, side } } obstacles to steer round. gap: studs the player is ahead (rubber band).
function Bot.step(bot, Track, Physics, config, track, blocks, gap: number, random: () -> number, dt: number)
	local kart = config.kart
	local index, s, side = Track.locate(track, bot.x, bot.z, bot.index)
	bot.index = index

	local ahead = Track.at(track, s + 40)
	if ahead.radius < 160 then
		if bot.cornering == 0 then
			bot.willDrift = random() < bot.profile.drifts
			if random() < bot.difficulty.mistakes * bot.profile.mistakes then
				bot.fumble = 0.9
			end
		end
		bot.cornering += dt
	else
		if bot.willDrift and bot.cornering > 0 then
			local tier = 0
			for i = 1, bot.difficulty.tier do
				if bot.cornering >= config.drift.tiers[i].held then
					tier = i
				end
			end
			if tier > 0 then
				bot.boost = config.drift.tiers[tier].duration
				bot.boostStrength = config.drift.tiers[tier].strength
			end
		end
		bot.cornering = 0
	end

	local half = track.width / 2 - 5
	local line = bot.profile.line * half
	if bot.fumble > 0 then
		line = if bot.profile.line < 0 then -half - 8 else half + 8
	end
	for _, block in blocks do
		local distance = (block.s - s) % track.length
		if distance < 70 and math.abs(line - block.side) < 12 then
			line = if block.side > 0 then block.side - 14 else block.side + 14
		end
	end

	local x, _, z = Track.point(track, s + 18 + bot.speed * 0.3, line)
	local wanted = math.atan2(-(x - bot.x), -(z - bot.z))
	local difference = (wanted - bot.yaw + math.pi) % (2 * math.pi) - math.pi
	local steer = math.clamp(-difference * 3, -1, 1)
	bot.yaw += Physics.yawRate(kart, config.drift, steer, bot.speed, 0) * dt

	local rubber = 1 + math.clamp(gap / 2500, -0.05, 0.06)
	local skill = bot.skill * rubber * (if bot.fumble > 0 then 0.75 else 1)
	-- Slow for corners tighter than the kart can follow.
	local cornerLimit = math.min(ahead.radius * kart.turnRate * 0.8, kart.topSpeed * skill)
	local surface = { speed = cornerLimit / kart.topSpeed }
	if math.abs(side) > track.width / 2 then
		surface.speed *= 0.75
	end
	local boost = if bot.boost > 0 then bot.boostStrength else 0
	bot.speed = Physics.forward(kart, surface, bot.speed, 1, boost, dt)
	bot.boost = math.max(0, bot.boost - dt)
	bot.fumble = math.max(0, bot.fumble - dt)

	bot.x -= math.sin(bot.yaw) * bot.speed * dt
	bot.z -= math.cos(bot.yaw) * bot.speed * dt
	local nextIndex, nextS, nextSide = Track.locate(track, bot.x, bot.z, bot.index)
	-- Never leave the road's shoulder.
	local limit = track.width / 2 + 6
	if math.abs(nextSide) > limit then
		bot.x, _, bot.z = Track.point(track, nextS, math.clamp(nextSide, -limit, limit))
	end
	local _, y = Track.point(track, nextS, 0)
	bot.y, bot.index = y, nextIndex
	return nextS
end

return Bot
