-- Runs every player's race: bots, laps, items and results are decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Maps = require(Shared:WaitForChild("Maps"))
local Bot = require(Shared:WaitForChild("Bot"))
local Session = require(Shared:WaitForChild("Session"))
local Profile = require(Shared:WaitForChild("Profile"))
local lib = {
	Track = require(Shared:WaitForChild("Track")),
	Race = require(Shared:WaitForChild("Race")),
	Items = require(Shared:WaitForChild("Items")),
	Physics = require(Shared:WaitForChild("Physics")),
	Bot = Bot,
}

-- The kart is the player; no Roblox avatar is spawned.
Players.CharacterAutoLoads = false

-- Remove the Baseplate template's floor and spawn so they don't poke through the tracks.
for _, name in { "Baseplate", "SpawnLocation" } do
	local leftover = workspace:FindFirstChild(name)
	if leftover then
		leftover:Destroy()
	end
end

-- Names are listed in AGENTS.md.
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local made = Instance.new("RemoteEvent")
	made.Name = name
	made.Parent = remotes
	return made
end
local raceRequest = remote("RaceRequest") -- client: start, pause, quit, rescue, item
local kartState = remote("KartState") -- client: where its own kart is
local raceState = remote("RaceState") -- server: snapshot of the race
local raceEvent = remote("RaceEvent") -- server: go, boost, spin, bump, hop, finish
local profileRequest = remote("ProfileRequest") -- client: get, buy, select
local profileState = remote("ProfileState") -- server: coins, karts, best times
remotes.Parent = ReplicatedStorage

-- Saving works once the game is published (or Studio has API access turned on). Without it,
-- progress lasts until the server closes.
local opened, store = pcall(function()
	return DataStoreService:GetDataStore("KartProfiles1")
end)
local profiles = {} -- [player] = { data, canSave }

local function entryFor(player)
	if not profiles[player] then
		local ok, data = false, nil
		if opened then
			ok, data = pcall(function()
				return store:GetAsync(tostring(player.UserId))
			end)
		end
		-- Another call may have finished while this one waited.
		-- If loading failed, never save: that would overwrite the real profile with an empty one.
		profiles[player] = profiles[player]
			or { data = Profile.load(Config, if ok then data else nil), canSave = ok }
	end
	return profiles[player]
end

local function save(player)
	local entry = profiles[player]
	if entry and entry.canSave then
		local ok, message = pcall(function()
			store:SetAsync(tostring(player.UserId), entry.data)
		end)
		if not ok then
			warn("Could not save " .. player.Name .. ": " .. tostring(message))
		end
	end
end

local function tell(player)
	local entry = entryFor(player)
	profileState:FireClient(player, entry.data, entry.canSave)
end

profileRequest.OnServerEvent:Connect(function(player, action, id)
	local entry = entryFor(player)
	local changed = (action == "buy" and Profile.buy(entry.data, Config, id))
		or (action == "select" and Profile.select(entry.data, id))
	tell(player)
	if changed then
		save(player)
	end
end)

game:BindToClose(function()
	for player in profiles do
		save(player)
	end
end)

local random = Random.new()
local function roll(): number
	return random:NextNumber()
end

local races = {} -- [player] = { session, run, paused, unsent }
local lastStart = {} -- [player] = clock time, so races cannot be spammed

raceRequest.OnServerEvent:Connect(function(player, action, first, second, run)
	local entry = races[player]
	if action == "start" then
		-- Only maps and difficulties that exist.
		if type(first) ~= "string" or not table.find(Maps.order, first) then
			return
		end
		if type(second) ~= "string" or not Bot.difficulties[second] or type(run) ~= "number" then
			return
		end
		if os.clock() - (lastStart[player] or -1) < 0.3 then
			return
		end
		lastStart[player] = os.clock()
		races[player] = {
			session = Session.new(lib, Config, Maps[first], Bot.difficulties[second], roll),
			run = run,
			map = first,
			difficulty = second,
			paused = false,
			unsent = 0,
		}
	elseif not entry then
		return
	elseif action == "pause" then
		entry.paused = first == true
	elseif action == "quit" then
		races[player] = nil
	elseif action == "rescue" then
		Session.rescue(entry.session)
	elseif action == "item" then
		Session.use(entry.session)
	end
end)

kartState.OnServerEvent:Connect(function(player, x, y, z, yaw, vx, vz)
	local entry = races[player]
	if entry and not entry.paused then
		Session.report(entry.session, x, y, z, yaw, vx, vz)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	save(player)
	profiles[player] = nil
	races[player], lastStart[player] = nil, nil
end)

RunService.Heartbeat:Connect(function(dt: number)
	for player, entry in races do
		if entry.paused then
			continue
		end
		for _, event in Session.step(entry.session, dt) do
			if event.kind == "finish" then
				-- Only the server pays out, from its own record of the race.
				local data = entryFor(player).data
				event.reward = Profile.finish(
					data,
					Config,
					entry.map,
					entry.difficulty,
					event.place,
					event.time,
					event.picked
				)
				tell(player)
				task.spawn(save, player)
			end
			raceEvent:FireClient(player, entry.run, event)
		end
		entry.unsent += dt
		if entry.unsent >= 1 / Config.net.snapshotRate then
			entry.unsent = 0
			raceState:FireClient(player, entry.run, Session.snapshot(entry.session))
		end
	end
end)
