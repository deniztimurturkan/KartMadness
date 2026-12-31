-- All sound. Effects use sounds that ship with Roblox; the music is a short original tune played
-- from one blip, unless Config.audio.music names your own audio.
local SoundService = game:GetService("SoundService")

local Audio = {}

local POOL = 4
-- Semitones above the blip's own pitch; false is a rest.
local TUNES = {
	menu = {
		step = 0.17,
		notes = { 0, false, 3, 5, false, 7, 5, false, -2, false, 2, 3, false, 5, 3, false },
	},
	dunes = { step = 0.15, notes = { 0, 4, 7, 4, 9, 7, 4, false, 2, 5, 9, 5, 11, 9, 7, false } },
	jungle = { step = 0.16, notes = { 0, false, 0, 3, 5, false, 7, 3, -2, false, -2, 2, 3, false, 5, 2 } },
	reef = {
		step = 0.2,
		notes = { 12, false, 7, false, 9, 4, false, 5, false, 0, 2, false, 7, false, 4, false },
	},
}

function Audio.new(config, settings)
	local audio = {}
	local pools, turn = {}, {}

	local function sound(id: string): Sound
		local made = Instance.new("Sound")
		made.SoundId = id
		made.Parent = SoundService
		return made
	end

	-- name is a key of Config.audio.
	function audio.play(name: string, pitch: number?, volume: number?)
		local pool = pools[name]
		if not pool then
			pool, turn[name] = {}, 0
			for i = 1, POOL do
				pool[i] = sound(config.audio[name])
			end
			pools[name] = pool
		end
		turn[name] = turn[name] % POOL + 1
		local chosen = pool[turn[name]]
		chosen.PlaybackSpeed = pitch or 1
		chosen.Volume = (volume or 0.6) * settings.sound
		chosen:Play()
	end

	local engine = sound(config.audio.engine)
	engine.Looped = true
	engine.Volume = 0
	engine:Play()

	-- speed: 0 (still) to 1 (top speed); nil silences it.
	function audio.engine(speed: number?)
		local amount = if speed then math.clamp(speed, 0, 1.4) else 0
		engine.Volume = amount * 0.35 * settings.sound
		engine.PlaybackSpeed = 0.6 + amount * 0.9
	end

	local own = sound("")
	own.Looped = true
	local playing: string? = nil
	local index, wait = 0, 0

	-- name: "menu" or a map id. Call every frame.
	function audio.music(name: string, dt: number)
		local id = config.audio.music[name]
		if name ~= playing then
			playing, index, wait = name, 0, 0
			own:Stop()
			if id and id ~= "" then
				own.SoundId = id
				own:Play()
			end
		end
		own.Volume = 0.5 * settings.music
		if id and id ~= "" then
			return
		end
		local tune = TUNES[name]
		wait -= dt
		if wait > 0 or not tune or settings.music <= 0 then
			return
		end
		wait += tune.step
		wait = math.max(wait, 0)
		index = index % #tune.notes + 1
		local note = tune.notes[index]
		local loud = if settings.sound > 0 then settings.music / settings.sound else 0
		if note then
			audio.play("blip", 2 ^ (note / 12), 0.22 * loud)
		end
		if index % 4 == 1 then
			audio.play("blip", 0.5 * 2 ^ ((tune.notes[1] or 0) / 12), 0.3 * loud)
		end
	end

	return audio
end

return Audio
