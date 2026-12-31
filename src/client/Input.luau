-- Merges keyboard, gamepad and touch into one input table.
local UserInputService = game:GetService("UserInputService")

local Input = {}

-- Set by the on-screen buttons in Hud.
Input.touch = { left = false, right = false, brake = false, drift = false, reset = false, item = false }

local Key = Enum.KeyCode
local Pad = Enum.UserInputType.Gamepad1
local DEADZONE = 0.15

local function down(...: Enum.KeyCode): boolean
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

local function padDown(...: Enum.KeyCode): boolean
	for _, key in { ... } do
		if UserInputService:IsGamepadButtonDown(Pad, key) then
			return true
		end
	end
	return false
end

function Input.read()
	local touch = Input.touch
	local gas, brake, steer = 0, 0, 0

	if down(Key.W, Key.Up) then
		gas = 1
	end
	if down(Key.S, Key.Down) then
		brake = 1
	end
	if down(Key.D, Key.Right) or touch.right then
		steer += 1
	end
	if down(Key.A, Key.Left) or touch.left then
		steer -= 1
	end

	if UserInputService:GetGamepadConnected(Pad) then
		for _, object in UserInputService:GetGamepadState(Pad) do
			if object.KeyCode == Key.Thumbstick1 and math.abs(object.Position.X) > DEADZONE then
				steer += object.Position.X
			elseif object.KeyCode == Key.ButtonR2 then
				gas = math.max(gas, object.Position.Z)
			elseif object.KeyCode == Key.ButtonL2 then
				brake = math.max(brake, object.Position.Z)
			end
		end
	end

	-- Brake wins over gas, so S slows you even while W is still held.
	local throttle = if brake > 0.05 then -brake else gas

	-- Touch drives automatically unless braking.
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		throttle = if touch.brake then -1 else 1
	end

	return {
		throttle = math.clamp(throttle, -1, 1),
		steer = math.clamp(steer, -1, 1),
		drift = down(Key.LeftShift, Key.RightShift, Key.Space)
			or padDown(Key.ButtonA, Key.ButtonR1)
			or touch.drift,
		reset = down(Key.R) or padDown(Key.ButtonY) or touch.reset,
		item = down(Key.E, Key.LeftControl, Key.RightControl)
			or padDown(Key.ButtonX, Key.ButtonB)
			or touch.item,
	}
end

return Input
