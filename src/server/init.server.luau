-- Runs every player's race: bots, laps, items and results are decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Maps = require(Shared:WaitForChild("Maps"))
local Bot = require(Shared:WaitForChild("Bot"))
local Session = require(Shared:WaitForChild("Session"))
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
remotes.Parent = ReplicatedStorage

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
	races[player], lastStart[player] = nil, nil
end)

RunService.Heartbeat:Connect(function(dt: number)
	for player, entry in races do
		if entry.paused then
			continue
		end
		for _, event in Session.step(entry.session, dt) do
			raceEvent:FireClient(player, entry.run, event)
		end
		entry.unsent += dt
		if entry.unsent >= 1 / Config.net.snapshotRate then
			entry.unsent = 0
			raceState:FireClient(player, entry.run, Session.snapshot(entry.session))
		end
	end
end)
