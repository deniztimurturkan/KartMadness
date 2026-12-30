-- Lap counting and finishing order. A lap counts only after every checkpoint, in order.
local Race = {}

Race.LAPS = 3
local CHECKPOINTS = 8

function Race.new(length: number)
	return { length = length, lap = 0, next = 1, s = 0, finishTime = nil :: number? }
end

function Race.update(racer, s: number, time: number)
	racer.s = s
	if racer.finishTime then
		return
	end
	local gate = (racer.next % CHECKPOINTS) * racer.length / CHECKPOINTS
	if (s - gate) % racer.length < racer.length / CHECKPOINTS / 2 then
		if racer.next == CHECKPOINTS then
			racer.lap += 1
			racer.next = 1
			if racer.lap >= Race.LAPS then
				racer.finishTime = time
			end
		else
			racer.next += 1
		end
	end
end

-- Total distance covered. The grid sits just behind the line, which counts as negative.
function Race.progress(racer): number
	local s = racer.s
	if racer.next == 1 and s > racer.length / 2 then
		s -= racer.length
	end
	return racer.lap * racer.length + s
end

-- True when a is ahead of b.
function Race.ahead(a, b): boolean
	if a.finishTime or b.finishTime then
		return (a.finishTime or math.huge) < (b.finishTime or math.huge)
	end
	return Race.progress(a) > Race.progress(b)
end

return Race
