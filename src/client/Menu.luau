-- Every screen outside the race: front page, track pick, garage, settings, help, pause, results.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Palette = require(ReplicatedStorage.Shared.Palette)
local Theme = require(script.Parent.Theme)

local Menu = {}

local ORDINAL = { "st", "nd", "rd" }
local LEVELS = { 1, 0.7, 0.4, 0 }
local HOW = [[GAS  W / Up      BRAKE  S / Down      STEER  A D / arrows
DRIFT  Shift or Space, while steering. Hold longer for a bigger boost.
ITEM  E or Ctrl      RESCUE  R      PAUSE  P

Sharp corners need a drift. Press gas just before GO for a launch boost.
Collect coins on the road; they are paid when you finish.]]

local function clock(time: number): string
	return string.format("%d:%05.2f", time // 60, time % 60)
end

local function gauge(rating: number): string
	return string.rep("#", rating) .. string.rep("-", 5 - rating)
end

local function screenGui(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function Menu.new(config, maps, difficulties, audio, settings)
	-- Callbacks the game fills in.
	local menu = {
		onStart = nil,
		onAgain = nil,
		onMenu = nil,
		onResume = nil,
		onBuy = nil,
		onSelect = nil,
		onSettings = nil,
	}
	local gui = screenGui("Menu", 2)
	local theme = Theme.new(audio, settings, screenGui("Blasts", 10))

	-- Background: a dimmed view of the grid, a red wedge and a turning sunburst.
	local back = Theme.slab(gui, UDim2.new(), UDim2.fromScale(1, 1), Palette.night)
	back.BackgroundTransparency = 0.18
	back.ClipsDescendants = true
	local rays = {}
	for i = 1, 9 do
		local ray = Theme.slab(back, UDim2.fromScale(0.68, 0.5), UDim2.new(0, 46, 2.4, 0), Palette.butter)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.BackgroundTransparency = 0.9
		rays[i] = ray
	end
	local wedge =
		Theme.slab(back, UDim2.fromScale(-0.14, -0.3), UDim2.fromScale(0.36, 1.1), Palette.flash, 24)
	wedge.BackgroundTransparency = 0.1
	Theme.slab(back, UDim2.fromScale(-0.2, 0.86), UDim2.fromScale(0.7, 0.4), Palette.night, -8)

	-- Everything is laid out on a 1280 x 720 page and scaled to the window.
	local page = Instance.new("Frame")
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromOffset(1280, 720)
	page.BackgroundTransparency = 1
	page.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = page

	local screens, first = {}, {}
	local current, returnTo = "home", "home"
	local function screen(name: string): Frame
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.Visible = false
		frame.Parent = page
		screens[name] = frame
		return frame
	end

	-- boom: explodes on hover and click (pause and settings only).
	local function button(parent, name, title, note, x, y, w, h, tilt, clicked, boom)
		return theme.button(parent, {
			name = name,
			title = title,
			note = note,
			position = UDim2.fromOffset(x, y),
			size = UDim2.fromOffset(w, h),
			tilt = tilt,
			boom = boom,
		}, clicked)
	end

	local function heading(parent, text: string)
		Theme.slab(parent, UDim2.fromOffset(36, 34), UDim2.fromOffset(560, 92), Palette.flash, -3)
		Theme.text(parent, text, UDim2.fromOffset(52, 34), UDim2.fromOffset(540, 92), 58).Rotation = -3
	end

	-- A big two-line title: white word, then a word on a red slab.
	local function banner(parent, top: string, bottom: string)
		local word = Theme.text(parent, top, UDim2.fromOffset(50, 190), UDim2.fromOffset(330, 98), 100)
		word.TextXAlignment = Enum.TextXAlignment.Left
		word.Rotation = -5
		Theme.grow(word, 1.4)
		local plate =
			Theme.slab(parent, UDim2.fromOffset(30, 330), UDim2.fromOffset(520, 140), Palette.flash, -5)
		Theme.text(plate, bottom, UDim2.new(), UDim2.fromScale(1, 1), 100)
	end

	-- Front page
	local home = screen("home")
	Theme.slab(home, UDim2.fromOffset(52, 74), UDim2.fromOffset(290, 34), Palette.flash, -4)
	Theme.text(home, "THE PIP RACING DIVISION", UDim2.fromOffset(52, 74), UDim2.fromOffset(290, 34), 20).Rotation =
		-4
	local kartWord = Theme.text(home, "KART", UDim2.fromOffset(40, 112), UDim2.fromOffset(360, 98), 100)
	local kartSize = Theme.grow(kartWord, 1.7)
	kartWord.TextXAlignment = Enum.TextXAlignment.Left
	kartWord.Rotation = -4
	local slab = Theme.slab(home, UDim2.fromOffset(30, 268), UDim2.fromOffset(600, 150), Palette.flash, -5)
	local madness = Theme.text(slab, "MADNESS", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.7, 0.7), 100)
	madness.AnchorPoint = Vector2.new(0.5, 0.5)
	local madnessSize = Theme.grow(madness, 1.35)
	local boast = Theme.text(
		home,
		"PEDAL TO THE PASTEL",
		UDim2.fromOffset(42, 424),
		UDim2.fromOffset(640, 70),
		58,
		Palette.night
	)
	boast.TextStrokeColor3 = Palette.paper
	boast.TextStrokeTransparency = 0
	boast.TextXAlignment = Enum.TextXAlignment.Left
	boast.Rotation = -5
	local pitch = Theme.text(
		home,
		"Seven rivals. Three wild tracks. Zero working brakes on manners.",
		UDim2.fromOffset(56, 508),
		UDim2.fromOffset(600, 30),
		20
	)
	pitch.TextXAlignment = Enum.TextXAlignment.Left
	local wallet =
		Theme.text(home, "", UDim2.fromOffset(900, 30), UDim2.fromOffset(340, 40), 30, Palette.butter)
	wallet.TextXAlignment = Enum.TextXAlignment.Right

	local function open(name: string)
		menu.show(name)
	end
	local raceButton = button(home, "race", "RACE", "pick a track and go", 800, 130, 390, 82, -5, function()
		open("race")
	end)
	local garageButton = button(
		home,
		"garage",
		"GARAGE",
		"six karts to unlock",
		840,
		262,
		390,
		82,
		3,
		function()
			open("garage")
		end
	)
	local settingsButton = button(
		home,
		"settings",
		"SETTINGS",
		"sound, motion, graphics",
		790,
		394,
		390,
		82,
		-3,
		function()
			returnTo = "home"
			open("settings")
		end
	)
	local howButton = button(
		home,
		"how",
		"HOW TO PLAY",
		"drift or be left behind",
		830,
		526,
		390,
		82,
		5,
		function()
			open("how")
		end
	)

	first.home = raceButton
	local homeButtons = { raceButton, garageButton, settingsButton, howButton }

	-- The front page flies in: titles slam down to size and the buttons arrive one by one.
	local slam = 0

	-- Track and difficulty
	local race = screen("race")
	heading(race, "PICK YOUR TRACK")
	local chosenMap, chosenDifficulty = maps.order[1], "zippy"
	local mapButtons, difficultyButtons = {}, {}
	local function highlight()
		for id, made in mapButtons do
			made.chosen = id == chosenMap
		end
		for id, made in difficultyButtons do
			made.chosen = id == chosenDifficulty
		end
	end
	for i, id in maps.order do
		mapButtons[id] = button(
			race,
			"map_" .. id,
			string.upper(maps[id].name),
			maps[id].vibe,
			60 + (i - 1) * 400,
			180,
			360,
			190,
			if i == 2 then 3 else -3,
			function()
				chosenMap = id
				highlight()
			end
		)
	end
	for i, id in { "chill", "zippy", "zoomy" } do
		difficultyButtons[id] = button(
			race,
			"diff_" .. id,
			string.upper(difficulties[id].name),
			nil,
			260 + (i - 1) * 270,
			430,
			230,
			62,
			-4,
			function()
				chosenDifficulty = id
				highlight()
			end
		)
	end
	local driving =
		Theme.text(race, "", UDim2.fromOffset(340, 515), UDim2.fromOffset(600, 30), 22, Palette.butter)
	-- No blast on click: the race itself starts quietly.
	first.race = button(race, "start", "START RACE!", nil, 480, 565, 340, 92, -4, function()
		menu.onStart(chosenMap, chosenDifficulty)
	end)
	button(race, "back", "BACK", nil, 60, 610, 190, 60, 4, function()
		open("home")
	end)
	highlight()

	-- Garage
	local garage = screen("garage")
	heading(garage, "GARAGE")
	local purse =
		Theme.text(garage, "", UDim2.fromOffset(880, 40), UDim2.fromOffset(360, 44), 34, Palette.butter)
	purse.TextXAlignment = Enum.TextXAlignment.Right
	local kartButtons = {}
	for i, kart in config.karts do
		local column, row = (i - 1) % 3, (i - 1) // 3
		kartButtons[kart.id] = button(
			garage,
			"kart_" .. kart.id,
			string.upper(kart.name),
			"",
			60 + column * 400,
			170 + row * 200,
			360,
			170,
			if (i % 2) == 0 then 2 else -2,
			function()
				if menu.profileData.owned[kart.id] then
					menu.onSelect(kart.id)
				else
					menu.onBuy(kart.id)
				end
			end
		)
	end
	first.garage = kartButtons.biscuit
	local notice = Theme.text(garage, "", UDim2.fromOffset(300, 590), UDim2.fromOffset(900, 30), 20)
	button(garage, "back", "BACK", nil, 60, 610, 190, 60, 4, function()
		open("home")
	end)

	-- Settings
	local options = screen("settings")
	banner(options, "GAME", "SETTINGS")
	local toggles = {}
	local function percent(value: number): string
		return `{math.round(value * 100)}%`
	end
	local function next(value: number): number
		local at = table.find(LEVELS, value) or 1
		return LEVELS[at % #LEVELS + 1]
	end
	local function relabel()
		toggles.sound.title.Text = `SOUND  {percent(settings.sound)}`
		toggles.music.title.Text = `MUSIC  {percent(settings.music)}`
		toggles.calm.title.Text = `REDUCE MOTION  {if settings.calm then "ON" else "OFF"}`
		toggles.low.title.Text = `GRAPHICS  {if settings.low then "FAST" else "PRETTY"}`
		toggles.fps.title.Text = `FRAME RATE  {if settings.fps then "SHOWN" else "HIDDEN"}`
	end
	local notes = {
		sound = "engines and effects",
		music = "the soundtrack",
		calm = "less shaking and flashing",
		low = "fewer effects, smoother",
		fps = "frames per second",
	}
	for i, key in { "sound", "music", "calm", "low", "fps" } do
		toggles[key] = button(
			options,
			key,
			key,
			notes[key],
			700 + (i % 2) * 40,
			60 + (i - 1) * 118,
			440,
			82,
			if i % 2 == 0 then 3 else -4,
			function()
				if key == "sound" or key == "music" then
					settings[key] = next(settings[key])
				else
					settings[key] = not settings[key]
				end
				relabel()
				menu.onSettings()
			end,
			true
		)
	end
	relabel()
	first.settings = toggles.sound
	button(options, "back", "BACK", nil, 60, 610, 220, 64, 4, function()
		open(returnTo)
	end, true)

	-- How to play
	local how = screen("how")
	heading(how, "HOW TO PLAY")
	local board = Theme.slab(how, UDim2.fromOffset(140, 180), UDim2.fromOffset(1000, 360), Palette.night, -1)
	local words = Theme.text(board, HOW, UDim2.fromOffset(30, 20), UDim2.new(1, -60, 1, -40), 26)
	words.TextWrapped = true
	words.TextXAlignment = Enum.TextXAlignment.Left
	first.how = button(how, "back", "BACK", nil, 60, 610, 190, 60, 4, function()
		open("home")
	end)

	-- Pause
	local paused = screen("paused")
	banner(paused, "GAME", "PAUSED")
	first.paused = button(paused, "resume", "RESUME", "back to the race", 720, 90, 440, 100, -5, function()
		menu.onResume()
	end, true)
	button(paused, "restart", "RESTART", "from the grid", 760, 232, 440, 100, 3, function()
		menu.onAgain()
	end, true)
	button(paused, "settings", "SETTINGS", "sound, motion, graphics", 710, 374, 440, 100, -3, function()
		returnTo = "paused"
		open("settings")
	end, true)
	button(paused, "quit", "QUIT", "to the front page", 750, 516, 440, 100, 5, function()
		menu.onMenu()
	end, true)

	-- Results
	local results = screen("results")
	heading(results, "RESULTS")
	local table_ =
		Theme.slab(results, UDim2.fromOffset(80, 160), UDim2.fromOffset(600, 420), Palette.night, -1)
	local list = Theme.text(table_, "", UDim2.fromOffset(24, 10), UDim2.new(1, -48, 1, -20), 30)
	list.TextXAlignment = Enum.TextXAlignment.Left
	local prize =
		Theme.slab(results, UDim2.fromOffset(740, 180), UDim2.fromOffset(460, 280), Palette.flash, 3)
	local loot = Theme.text(prize, "", UDim2.fromOffset(20, 10), UDim2.new(1, -40, 1, -20), 32)
	first.results = button(results, "again", "RACE AGAIN", nil, 760, 500, 420, 74, -3, function()
		menu.onAgain()
	end)
	button(results, "menu", "MENU", nil, 780, 600, 380, 66, 3, function()
		menu.onMenu()
	end)

	-- A line along the bottom of the front page.
	local tip =
		Theme.text(home, "", UDim2.fromOffset(40, 660), UDim2.fromOffset(1200, 30), 18, Palette.butter)
	function menu.hint(text: string)
		tip.Text = text
	end

	menu.profileData = { coins = 0, kart = "biscuit", owned = { biscuit = true }, best = {} }

	-- data: the server's profile. saves: whether progress is being kept.
	function menu.profile(data, saves: boolean)
		menu.profileData = data
		wallet.Text = `{data.coins} COINS`
		purse.Text = `{data.coins} COINS`
		notice.Text = if saves then "" else "Progress is kept once the game is published."
		for _, kart in config.karts do
			local made = kartButtons[kart.id]
			local status = if data.kart == kart.id
				then "DRIVING"
				elseif data.owned[kart.id] then "OWNED - click to drive"
				elseif data.coins >= kart.price then `BUY for {kart.price}`
				else `LOCKED - {kart.price} coins`
			made.chosen = data.kart == kart.id
			made.note.Text = `SPEED {gauge(kart.speed)}   ACCEL {gauge(kart.accel)}\nTURN {gauge(
				kart.handling
			)}   DRIFT {gauge(kart.drift)}\n\n{status}`
			if data.kart == kart.id then
				driving.Text = `Driving: {kart.name}`
			end
		end
		for _, id in maps.order do
			local best = data.best[id]
			mapButtons[id].note.Text = maps[id].vibe .. if best then `\n\nBest {clock(best)}` else ""
		end
	end

	-- rows: { { name, time } } in finishing order. reward comes from the server.
	function menu.results(rows, reward)
		local lines = {}
		for place, row in rows do
			table.insert(lines, `{place}{ORDINAL[place] or "th"}   {row.name}   {clock(row.time)}`)
		end
		list.Text = table.concat(lines, "\n")
		if reward then
			local parts =
				{ `+{reward.total} COINS`, "", `Finish {reward.finish}`, `Picked up {reward.picked}` }
			if reward.clear > 0 then
				table.insert(parts, `First top four {reward.clear}`)
			end
			if reward.newBest then
				table.insert(parts, `New best time! {if reward.best > 0 then reward.best else ""}`)
			end
			loot.Text = table.concat(parts, "\n")
		end
		menu.show("results")
	end

	-- name: a screen, or "none" while racing.
	function menu.show(name: string)
		if name == "home" and current ~= name or name == "home" and not screens.home.Visible then
			if not settings.calm then
				slam = 0.5
				for i, made in homeButtons do
					made.enter = 0.4 + i * 0.12
				end
			end
		end
		current = name
		for id, frame in screens do
			frame.Visible = id == name
		end
		back.Visible = name ~= "none"
		back.BackgroundTransparency = if name == "paused" or name == "results" then 0.35 else 0.18
		local start = first[name]
		GuiService.SelectedObject = if UserInputService.GamepadEnabled and start then start.face else nil
	end

	function menu.screen(): string
		return current
	end

	local turned = 0
	function menu.step(dt: number)
		local camera = workspace.CurrentCamera
		local view = camera.ViewportSize
		if view.X > 1 then
			scale.Scale = math.min(view.X / 1280, view.Y / 720)
		end
		if back.Visible and not settings.calm then
			turned = (turned + dt * 6) % 360
		end
		slam = math.max(0, slam - dt)
		local drop = 1 + 2 * (slam / 0.5) ^ 3
		kartSize.Scale, madnessSize.Scale = 1.7 * drop, 1.35 * drop
		for i, ray in rays do
			ray.Rotation = turned + i * 20
		end
		theme.step(dt)
	end

	menu.profile(menu.profileData, true)
	return menu
end

return Menu
