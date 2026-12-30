local Drift = {}

export type State = { direction: number, charge: number, wasHeld: boolean }

function Drift.new(): State
	return { direction = 0, charge = 0, wasHeld = false }
end

function Drift.tier(config, charge: number): number
	local tier = 0
	for index, info in config.tiers do
		if charge >= info.held - 1e-6 then
			tier = index
		end
	end
	return tier
end

-- Returns the earned tier info on the frame a charged drift is released, otherwise nil.
-- A drift starts when the button is held while steering at speed.
function Drift.step(
	state: State,
	config,
	held: boolean,
	steer: number,
	speed: number,
	grounded: boolean,
	dt: number,
	allowed: boolean?
)
	local reward = nil
	-- Rough ground ends a drift with no boost, and none can start there.
	if allowed == false then
		state.direction, state.charge = 0, 0
		state.wasHeld = held
		return nil
	end
	if state.direction == 0 then
		if held and grounded and speed >= config.minSpeed and math.abs(steer) >= config.minSteer then
			state.direction = if steer > 0 then 1 else -1
			state.charge = 0
		end
	elseif speed < config.minSpeed * 0.7 then
		state.direction, state.charge = 0, 0
	elseif not held then
		reward = config.tiers[Drift.tier(config, state.charge)]
		state.direction, state.charge = 0, 0
	elseif grounded then
		state.charge += dt
	end
	state.wasHeld = held
	return reward
end

return Drift
