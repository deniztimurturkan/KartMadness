local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Arena = require(script.Arena)

-- The kart is the player; no Roblox avatar is spawned.
Players.CharacterAutoLoads = false

-- Remove the Baseplate template's floor and spawn so they don't overlap the arena.
for _, name in { "Baseplate", "SpawnLocation" } do
	local leftover = workspace:FindFirstChild(name)
	if leftover then
		leftover:Destroy()
	end
end

Lighting.ClockTime = 15.5
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(150, 130, 170)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 150, 185)

Arena.build()
