local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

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
	stroke.Color = Palette.flash
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = object
end

local function panel(parent: Instance, anchor: Vector2, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = Palette.night
	frame.Parent = parent
	round(frame, 0.02)
	return frame
end

local function label(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Position = position
	text.Size = size
	text.BackgroundTransparency = 1
	text.TextColor3 = Palette.paper
	text.Font = Enum.Font.Oswald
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

-- The display during a race. settings are shared with the menu.
function Hud.new(settings)
	local hud = { onPause = nil }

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

	local counter = label(race, UDim2.new(1, -196, 0, 116), UDim2.fromOffset(180, 30), 24)
	counter.TextColor3 = Palette.butter
	counter.TextStrokeTransparency = 0
	local rate = label(race, UDim2.new(0.5, -60, 1, -110), UDim2.fromOffset(120, 24), 18)
	rate.TextStrokeTransparency = 0
	local smooth = 60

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

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	function hud.show(visible: boolean)
		race.Visible = visible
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
		counter.Text = `{state.coins} coins`
		smooth += (1 / math.max(state.dt, 1e-3) - smooth) * 0.05
		rate.Text = if settings.fps then `{math.round(smooth)} FPS` else ""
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

	return hud
end

return Hud
