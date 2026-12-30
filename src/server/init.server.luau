-- The race runs on the player's device (single player). The server only clears the template.
local Players = game:GetService("Players")

-- The kart is the player; no Roblox avatar is spawned.
Players.CharacterAutoLoads = false

-- Remove the Baseplate template's floor and spawn so they don't poke through the tracks.
for _, name in { "Baseplate", "SpawnLocation" } do
	local leftover = workspace:FindFirstChild(name)
	if leftover then
		leftover:Destroy()
	end
end
