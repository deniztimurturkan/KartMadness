-- Bot drivers: same driving rules as the player, steering along the track. No Roblox types.
local Bot = {}

-- speed: share of the kart's top speed. catch / ease: how much a bot speeds up when well behind
-- the player, or slows when well ahead.
Bot.difficulties = {
	chill = {
		name = "Chill",
		speed = { 0.95, 0.98 },
		boost = 0.35, -- share of a drift boost a bot gets
		mistakes = 0.2,
		tier = 2,
		catch = 0.02,
		itemWait = { 2, 5 },
		ease = 0.05,
	},
	zippy = {
		name = "Zippy",
		speed = { 1.0, 1.03 },
		boost = 0.6,
		mistakes = 0.08,
		tier = 3,
		catch = 0.05,
		itemWait = { 1, 3 },
		ease = 0.02,
	},
	zoomy = {
		name = "Zoomy",
		speed = { 1.05, 1.07 },
		boost = 0.75,
		mistakes = 0.02,
		tier = 3,
		catch = 0.07,
		itemWait = { 0.5, 1.5 },
		ease = 0,
	},
}

-- pace spreads the field out. patience multiplies the wait before using an item. line: preferred side of the road (-1..1). drifts: how often a
-- corner is drifted.
Bot.roster = {
	{ name = "Mochi", color = "peach", pace = 1.04, line = -0.15, drifts = 1.0, mistakes = 0.7 },
	{ name = "Pudding", color = "butter", pace = 0.975, line = 0.2, drifts = 0.7, mistakes = 0.8 },
	{ name = "Sprout", color = "mint", pace = 0.99, patience = 0, line = 0.55, drifts = 0.8, mistakes = 1.2 },
	{ name = "Bubbles", color = "aqua", pace = 0.96, line = 0, drifts = 0.5, mistakes = 1.0 },
	{ name = "Maple", color = "apricot", pace = 1.01, line = -0.4, drifts = 0.9, mistakes = 1.0 },
	{ name = "Tofu", color = "cream", pace = 0.945, line = 0.35, drifts = 0.6, mistakes = 1.8 },
	{
		name = "Nimbus",
		color = "lavender",
		pace = 1.025,
		patience = 3,
		line = -0.55,
		drifts = 0.9,
		mistakes = 0.6,
	},
}

function Bot.new(profile, difficulty, random: () -> number)
	local low, high = difficulty.speed[1], difficulty.speed[2]
	return {
		profile = profile,
		difficulty = difficulty,
		skill = (low + (high - low) * random()) * profile.pace,
		speed = 0,
		x = 0,
		y = 0,
		z = 0,
		yaw = 0,
		steer = 0, -- -1 left to 1 right, for the front wheels
		knockX = 0, -- velocity from being bumped, fades out
		knockZ = 0,
		index = nil :: number?,
		cornering = 0, -- seconds spent in the current corner
		willDrift = false,
		fumble = 0, -- seconds left of a mistake
		spin = 0, -- seconds left spinning from an item
		boost = 0,
		boostStrength = 0,
	}
end

function Bot.boost(bot, duration: number, strength: number)
	bot.boostStrength = math.max(if bot.boost > 0 then bot.boostStrength else 0, strength)
	bot.boost = math.max(bot.boost, duration)
end

-- course: { blocks, pads } as lists of { s, side }. gap: studs the player is ahead.
function Bot.step(bot, Track, Physics, config, track, course, gap: number, random: () -> number, dt: number)
	local kart = config.kart
	local index, s, side = Track.locate(track, bot.x, bot.z, bot.index)
	bot.index = index

	local ahead = Track.at(track, s + 40)
	if ahead.radius < 160 then
		if bot.cornering == 0 then
			bot.willDrift = random() < bot.profile.drifts
			if random() < bot.difficulty.mistakes * bot.profile.mistakes then
				bot.fumble = 0.8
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
				local reward = config.drift.tiers[tier]
				Bot.boost(bot, reward.duration, reward.strength * bot.difficulty.boost)
			end
		end
		bot.cornering = 0
	end

	for _, pad in course.pads do
		local past = (s - pad.s) % track.length
		if past < 8 and math.abs(side - pad.side) < 10 then
			Bot.boost(bot, config.boostPad.duration, config.boostPad.strength)
		end
	end

	-- Aim for the preferred side on straights and cut towards the inside of corners.
	local half = track.width / 2 - 5
	local line = bot.profile.line * half
	if ahead.radius < 160 then
		line = line * 0.4 - ahead.bend * half * 0.5
	end
	if bot.fumble > 0 then
		line = if bot.profile.line < 0 then -half - 8 else half + 8
	end
	for _, block in course.blocks do
		local distance = (block.s - s) % track.length
		if distance < 80 and math.abs(line - block.side) < 14 then
			line = if block.side > 0 then block.side - 16 else block.side + 16
		end
	end

	local x, _, z = Track.point(track, s + 18 + bot.speed * 0.3, line)
	local wanted = math.atan2(-(x - bot.x), -(z - bot.z))
	local difference = (wanted - bot.yaw + math.pi) % (2 * math.pi) - math.pi
	local steer = math.clamp(-difference * 3, -1, 1)
	bot.steer = steer
	-- Bots turn as tightly as a drifting player can.
	local agility = config.drift.turnRate + config.drift.steerInfluence
	bot.yaw -= steer * agility * math.clamp(bot.speed / kart.fullTurnSpeed, 0, 1) * dt

	local rubber = 1
	if gap > 150 then
		rubber += math.min((gap - 150) / 3000, bot.difficulty.catch)
	elseif gap < -400 then
		rubber -= math.min((-gap - 400) / 3000, bot.difficulty.ease)
	end
	local skill = bot.skill * rubber * (if bot.fumble > 0 then 0.75 else 1)
	local cornerLimit = math.min(ahead.radius * 1.4, kart.topSpeed * skill)
	local surface = { speed = cornerLimit / kart.topSpeed }
	if ahead.radius < 160 and not bot.willDrift then
		surface.speed *= 0.95
	end
	if math.abs(side) > track.width / 2 then
		surface.speed *= 0.75
	end
	local boost = if bot.boost > 0 then bot.boostStrength else 0
	if bot.spin > 0 then
		surface.speed, boost = 0.25, 0
		bot.speed = math.min(bot.speed, kart.topSpeed * 0.4)
	end
	bot.speed = Physics.forward(kart, surface, bot.speed, 1, boost, dt)
	bot.boost = math.max(0, bot.boost - dt)
	bot.fumble = math.max(0, bot.fumble - dt)
	bot.spin = math.max(0, bot.spin - dt)

	bot.x += (-math.sin(bot.yaw) * bot.speed + bot.knockX) * dt
	bot.z += (-math.cos(bot.yaw) * bot.speed + bot.knockZ) * dt
	local fade = math.exp(-config.bump.decay * dt)
	bot.knockX *= fade
	bot.knockZ *= fade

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
