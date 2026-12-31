local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Palette = require(ReplicatedStorage.Shared.Palette)
local Input = require(script.Parent.Input)

local Hud = {}

local TIER_COLORS = { Palette.mint, Palette.butter, Palette.bubblegum }
-- Shape as well as color: circle, diamond, square.
local TIER_SHAPES =
	{ { corner = 0.5, rotation = 0 }, { corner = 0.1, rotation = 45 }, { corner = 0.2, rotation = 0 } }

local function round(object: GuiObject, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = object

	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.plum
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = object
end

local function panel(parent: Instance, anchor: Vector2, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = Palette.cream
	frame.Parent = parent
	round(frame, 0.08)
	return frame
end

local function label(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Position = position
	text.Size = size
	text.BackgroundTransparency = 1
	text.TextColor3 = Palette.ink
	text.Font = Enum.Font.FredokaOne
	text.TextSize = textSize
	text.Text = ""
	text.Parent = parent
	return text
end

local function button(parent: Instance, text: string, position: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Position = position
	b.Size = size
	b.BackgroundColor3 = Palette.blush
	b.TextColor3 = Palette.ink
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 18
	b.TextWrapped = true
	b.Text = text
	b.Parent = parent
	round(b, 0.25)
	return b
end

local function holdButton(parent: Instance, text: string, position: UDim2, field: string)
	local b = button(parent, text, position, UDim2.fromOffset(76, 76))
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = Palette.bubblegum
	b.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			Input.touch[field] = true
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					Input.touch[field] = false
				end
			end)
		end
	end)
end

local function clock(time: number): string
	return string.format("%d:%05.2f", time // 60, time % 60)
end

local ORDINAL = { "st", "nd", "rd" }
local ITEMS = {
	berry = { name = "Zoom Berry", color = Palette.bubblegum },
	banana = { name = "Banana Peel", color = Palette.butter },
	gumball = { name = "Gumball", color = Palette.apricot },
	shield = { name = "Bubble Shield", color = Palette.aqua },
}

-- maps: the Maps table. difficulties: Bot.difficulties.
function Hud.new(maps, difficulties)
	local hud = { onStart = nil, onAgain = nil, onMenu = nil, onPause = nil, calm = false }

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	local race = Instance.new("Frame")
	race.Size = UDim2.fromScale(1, 1)
	race.BackgroundTransparency = 1
	race.Parent = gui

	local badge = panel(race, Vector2.zero, UDim2.fromOffset(16, 70), UDim2.fromOffset(100, 70))
	local position = label(badge, UDim2.new(), UDim2.fromScale(1, 1), 40)
	local stats = panel(race, Vector2.new(1, 0), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(180, 92))
	local statsText = label(stats, UDim2.new(), UDim2.fromScale(1, 1), 20)
	local banner = label(race, UDim2.fromScale(0, 0.2), UDim2.fromScale(1, 0.2), 80)
	banner.TextColor3 = Palette.cream
	banner.TextStrokeColor3 = Palette.plum
	banner.TextStrokeTransparency = 0
	local map = panel(race, Vector2.new(0, 0.5), UDim2.new(0, 16, 0.5, 0), UDim2.fromOffset(150, 150))
	map.BackgroundTransparency = 0.25

	local slot = panel(race, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 14), UDim2.fromOffset(170, 56))
	local slotText = label(slot, UDim2.new(), UDim2.fromScale(1, 1), 20)

	local shapes = {}
	for index, shape in TIER_SHAPES do
		local frame = panel(
			race,
			Vector2.new(0.5, 0.5),
			UDim2.new(0.5, (index - 2) * 52, 1, -44),
			UDim2.fromOffset(30, 30)
		)
		frame.Rotation = shape.rotation
		frame:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(shape.corner, 0)
		shapes[index] = frame
	end

	local touch = Instance.new("Frame")
	touch.Size = UDim2.fromScale(1, 1)
	touch.BackgroundTransparency = 1
	touch.Parent = race
	holdButton(touch, "LEFT", UDim2.new(0, 70, 1, -90), "left")
	holdButton(touch, "RIGHT", UDim2.new(0, 165, 1, -90), "right")
	holdButton(touch, "DRIFT", UDim2.new(1, -70, 1, -90), "drift")
	holdButton(touch, "BRAKE", UDim2.new(1, -165, 1, -90), "brake")
	local pause = button(race, "II", UDim2.fromOffset(16, 150), UDim2.fromOffset(44, 44))
	pause.Activated:Connect(function()
		hud.onPause()
	end)

	holdButton(touch, "ITEM", UDim2.new(1, -70, 1, -185), "item")
	holdButton(touch, "RESCUE", UDim2.new(1, -54, 0, 150), "reset")

	local chosenMap, chosenDifficulty = maps.order[1], "zippy"

	-- Main menu
	local menu = panel(gui, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(520, 320))
	label(menu, UDim2.fromOffset(0, 10), UDim2.new(1, 0, 0, 50), 40).Text = "Kart Madness"
	local mapButtons, difficultyButtons = {}, {}
	local function highlight()
		for id, b in mapButtons do
			b.BackgroundColor3 = if id == chosenMap then Palette.butter else Palette.blush
		end
		for id, b in difficultyButtons do
			b.BackgroundColor3 = if id == chosenDifficulty then Palette.butter else Palette.lavender
		end
	end
	for index, id in maps.order do
		local b = button(
			menu,
			`{maps[id].name}\n{maps[id].vibe}`,
			UDim2.fromOffset(20 + (index - 1) * 164, 76),
			UDim2.fromOffset(152, 90)
		)
		b.TextSize = 16
		mapButtons[id] = b
		b.Activated:Connect(function()
			chosenMap = id
			highlight()
		end)
	end
	for index, id in { "chill", "zippy", "zoomy" } do
		local b = button(
			menu,
			difficulties[id].name,
			UDim2.fromOffset(20 + (index - 1) * 164, 184),
			UDim2.fromOffset(152, 44)
		)
		difficultyButtons[id] = b
		b.Activated:Connect(function()
			chosenDifficulty = id
			highlight()
		end)
	end
	local start = button(menu, "START RACE", UDim2.fromOffset(160, 250), UDim2.fromOffset(200, 52))
	start.BackgroundColor3 = Palette.mint
	start.TextSize = 24
	start.Activated:Connect(function()
		hud.onStart(chosenMap, chosenDifficulty)
	end)
	highlight()

	-- Results
	local results = panel(gui, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(380, 400))
	label(results, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 40), 30).Text = "Results"
	local list = label(results, UDim2.fromOffset(20, 56), UDim2.new(1, -40, 0, 260), 22)
	local again = button(results, "Race again", UDim2.fromOffset(20, 336), UDim2.fromOffset(165, 48))
	local back = button(results, "Menu (M)", UDim2.fromOffset(195, 336), UDim2.fromOffset(165, 48))
	again.Activated:Connect(function()
		hud.onAgain()
	end)
	back.Activated:Connect(function()
		hud.onMenu()
	end)

	-- Speed lines round the edge of the screen while boosting.
	local streaks, flicker = {}, Random.new()
	for index = 1, 22 do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Palette.cream
		line.BorderSizePixel = 0
		line.Visible = false
		line.Parent = race
		streaks[index] = line
	end

	-- Pause and settings
	local paused = panel(gui, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(300, 300))
	label(paused, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 40), 30).Text = "Paused"
	local function option(text: string, row: number): TextButton
		return button(paused, text, UDim2.fromOffset(30, 58 + row * 58), UDim2.fromOffset(240, 46))
	end
	local resume = option("Resume (P)", 0)
	resume.BackgroundColor3 = Palette.mint
	resume.Activated:Connect(function()
		hud.onPause()
	end)
	option("Restart race", 1).Activated:Connect(function()
		hud.onAgain()
	end)
	local calm = option("Reduce motion: off", 2)
	calm.Activated:Connect(function()
		hud.calm = not hud.calm
		calm.Text = `Reduce motion: {if hud.calm then "on" else "off"}`
	end)
	option("Quit to menu (M)", 3).Activated:Connect(function()
		hud.onMenu()
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function focus(object: GuiObject?)
		GuiService.SelectedObject = if UserInputService.GamepadEnabled then object else nil
	end

	-- screen: "menu", "race", "paused" or "results"
	function hud.show(screen: string)
		menu.Visible = screen == "menu"
		race.Visible = screen == "race" or screen == "paused"
		paused.Visible = screen == "paused"
		results.Visible = screen == "results"
		focus(
			if screen == "menu"
				then start
				elseif screen == "results" then again
				elseif screen == "paused" then resume
				else nil
		)
	end

	-- Minimap dots
	local dots, scale = {}, 1
	local function dot(x: number, z: number, size: number, color: Color3): Frame
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, x * scale, 0.5, z * scale)
		frame.Size = UDim2.fromOffset(size, size)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		frame.Parent = map
		return frame
	end

	function hud.setTrack(track, colors: { Color3 })
		map:ClearAllChildren()
		round(map, 0.08)
		local reach = 1
		for _, sample in track.samples do
			reach = math.max(reach, math.abs(sample.x), math.abs(sample.z))
		end
		scale = 65 / reach
		for i = 1, track.count, 3 do
			dot(track.samples[i].x, track.samples[i].z, 4, Palette.lavender)
		end
		dots = {}
		for index, color in colors do
			dots[index] = dot(0, 0, if index == 1 then 11 else 7, color)
			dots[index].ZIndex = if index == 1 then 3 else 2
		end
	end

	function hud.moveDot(index: number, x: number, z: number)
		dots[index].Position = UDim2.new(0.5, x * scale, 0.5, z * scale)
	end

	-- strength: the running boost, 0 to hide the lines.
	function hud.rush(strength: number)
		for index, line in streaks do
			line.Visible = strength > 0
			if strength > 0 then
				local angle = (index + flicker:NextNumber()) / #streaks * math.pi * 2
				local reach = flicker:NextNumber(0.38, 0.5)
				line.Position = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.5 + math.sin(angle) * reach)
				line.Size = UDim2.fromOffset(flicker:NextNumber(50, 90) + strength * 200, 3)
				line.Rotation = math.deg(angle)
				line.BackgroundTransparency = flicker:NextNumber(0.25, 0.6)
			end
		end
	end

	function hud.update(state)
		local place = state.place
		position.Text = `{place}{ORDINAL[place] or "th"}`
		statsText.Text =
			`Lap {state.lap}/{state.laps}\n{clock(state.time)}\nSpeed {math.round(math.abs(state.speed))}`
		banner.Text = state.banner
		local item = state.item and ITEMS[state.item]
		if state.rolling then
			-- Flick through the names before settling.
			local keys = { "berry", "banana", "gumball", "shield" }
			item = ITEMS[keys[math.floor(os.clock() * 12) % 4 + 1]]
		end
		slot.BackgroundColor3 = if item then item.color else Palette.cream
		slotText.Text = if item then item.name else "No item"
		for index, frame in shapes do
			frame.BackgroundColor3 = if index <= state.tier then TIER_COLORS[index] else Palette.cream
		end
		touch.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end

	-- rows: { { name, time } } in finishing order
	function hud.results(rows)
		local lines = {}
		for place, row in rows do
			table.insert(lines, `{place}{ORDINAL[place] or "th"}   {row.name}   {clock(row.time)}`)
		end
		list.Text = table.concat(lines, "\n")
		hud.show("results")
	end

	return hud
end

return Hud
