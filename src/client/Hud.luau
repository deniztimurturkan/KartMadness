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
	stroke.Color = Palette.plum
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = object
end

local function holdButton(parent: Instance, text: string, position: UDim2, field: string)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position
	button.Size = UDim2.fromOffset(76, 76)
	button.BackgroundColor3 = Palette.bubblegum
	button.TextColor3 = Palette.ink
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.Text = text
	button.Parent = parent
	round(button, 0.5)

	button.InputBegan:Connect(function(input)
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

function Hud.new()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	local shapes = {}
	for index, shape in TIER_SHAPES do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, (index - 2) * 52, 1, -44)
		frame.Size = UDim2.fromOffset(30, 30)
		frame.Rotation = shape.rotation
		frame.BackgroundColor3 = Palette.cream
		frame.Parent = gui
		round(frame, shape.corner)
		shapes[index] = frame
	end

	local speed = Instance.new("TextLabel")
	speed.AnchorPoint = Vector2.new(1, 0)
	speed.Position = UDim2.new(1, -16, 0, 16)
	speed.Size = UDim2.fromOffset(150, 40)
	speed.BackgroundColor3 = Palette.cream
	speed.TextColor3 = Palette.ink
	speed.Font = Enum.Font.FredokaOne
	speed.TextSize = 22
	speed.Parent = gui
	round(speed, 0.3)

	local touch = Instance.new("Frame")
	touch.Size = UDim2.fromScale(1, 1)
	touch.BackgroundTransparency = 1
	touch.Parent = gui
	holdButton(touch, "LEFT", UDim2.new(0, 70, 1, -90), "left")
	holdButton(touch, "RIGHT", UDim2.new(0, 165, 1, -90), "right")
	holdButton(touch, "DRIFT", UDim2.new(1, -70, 1, -90), "drift")
	holdButton(touch, "BRAKE", UDim2.new(1, -165, 1, -90), "brake")
	holdButton(touch, "RESET", UDim2.new(1, -54, 0, 110), "reset")

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local hud = {}

	function hud.update(forwardSpeed: number, tier: number)
		speed.Text = `Speed {math.round(math.abs(forwardSpeed))}`
		for index, frame in shapes do
			frame.BackgroundColor3 = if index <= tier then TIER_COLORS[index] else Palette.cream
		end
		touch.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end

	return hud
end

return Hud
