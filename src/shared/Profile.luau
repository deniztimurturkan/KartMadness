-- A player's coins, karts and best times, and how a kart changes the driving. Plain data only.
local Profile = {}

function Profile.new()
	return { coins = 0, kart = "biscuit", owned = { biscuit = true }, best = {}, cleared = {} }
end

function Profile.find(config, id: any)
	for _, kart in config.karts do
		if kart.id == id then
			return kart
		end
	end
	return nil
end

-- Rebuilds a saved profile, dropping anything that is missing or makes no sense.
function Profile.load(config, data: any)
	local profile = Profile.new()
	if type(data) ~= "table" then
		return profile
	end
	if type(data.coins) == "number" and data.coins >= 0 then
		profile.coins = math.floor(data.coins)
	end
	if type(data.owned) == "table" then
		for _, kart in config.karts do
			if data.owned[kart.id] == true then
				profile.owned[kart.id] = true
			end
		end
	end
	if type(data.kart) == "string" and profile.owned[data.kart] then
		profile.kart = data.kart
	end
	for _, key in { "best", "cleared" } do
		if type(data[key]) == "table" then
			for map, value in data[key] do
				profile[key][map] = value
			end
		end
	end
	return profile
end

function Profile.buy(profile, config, id: any): boolean
	local kart = Profile.find(config, id)
	if not kart or profile.owned[id] or profile.coins < kart.price then
		return false
	end
	profile.coins -= kart.price
	profile.owned[id] = true
	profile.kart = id
	return true
end

function Profile.select(profile, id: any): boolean
	if type(id) ~= "string" or not profile.owned[id] then
		return false
	end
	profile.kart = id
	return true
end

-- Pays out a finished race. difficulty is its key; picked is the track coins collected.
function Profile.finish(
	profile,
	config,
	map: string,
	difficulty: string,
	place: number,
	time: number,
	picked: number
)
	local economy = config.economy
	local reward = {
		finish = math.floor((economy.finish[place] or 0) * economy.multiplier[difficulty] + 0.5),
		picked = picked * economy.coin,
		clear = 0,
		best = 0,
		total = 0,
		newBest = false,
	}
	if place <= 4 and not profile.cleared[map] then
		profile.cleared[map] = true
		reward.clear = economy.firstClear
	end
	local previous = profile.best[map]
	if not previous or time < previous then
		profile.best[map] = time
		reward.newBest = true
		-- The first time on a map is a record by default, so it pays nothing extra.
		reward.best = if previous then economy.newBest else 0
	end
	reward.total = reward.finish + reward.picked + reward.clear + reward.best
	profile.coins += reward.total
	return reward
end

-- The kart numbers for this kart. A rating of 3 drives like Config.kart.
function Profile.tune(config, id: string)
	local kart = Profile.find(config, id) or config.karts[1]
	local step = config.kartStep
	local tuned = table.clone(config.kart)
	tuned.topSpeed *= 1 + (kart.speed - 3) * step.speed
	tuned.accel *= 1 + (kart.accel - 3) * step.accel
	tuned.turnRate *= 1 + (kart.handling - 3) * step.handling
	return tuned, 1 + (kart.drift - 3) * step.drift -- second value: how long drift boosts last
end

return Profile
