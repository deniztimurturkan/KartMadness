local Boost = {}

export type State = { timeLeft: number, strength: number }

function Boost.new(): State
	return { timeLeft = 0, strength = 0 }
end

-- A new boost never weakens or shortens the one already running.
function Boost.apply(state: State, duration: number, strength: number)
	state.strength = math.max(state.strength, strength)
	state.timeLeft = math.max(state.timeLeft, duration)
end

function Boost.step(state: State, dt: number)
	state.timeLeft = math.max(0, state.timeLeft - dt)
	if state.timeLeft == 0 then
		state.strength = 0
	end
end

return Boost
