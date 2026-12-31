-- Every tuning number. Speeds are studs per second, times are seconds.
return {
	kart = {
		topSpeed = 70,
		reverseSpeed = 25,
		accel = 45,
		boostAccel = 140,
		brake = 90,
		coast = 20,
		overspeedDecay = 40, -- how fast you slow after a boost or onto sand
		turnRate = 1.5, -- radians per second; sharp corners need a drift
		fullTurnSpeed = 18, -- below this, steering weakens
		ballRadius = 2,
	},
	drift = {
		minSpeed = 30,
		minSteer = 0.3,
		turnRate = 1.9,
		steerInfluence = 0.8,
		grip = 5,
		tiers = {
			{ held = 0.6, duration = 0.8, strength = 0.30 },
			{ held = 1.3, duration = 1.3, strength = 0.38 },
			{ held = 2.2, duration = 1.9, strength = 0.45 },
		},
	},
	boostPad = { duration = 0.8, strength = 0.35 },
	-- Karts collide as rectangles this size. Closing faster than speed throws both apart.
	bump = { halfWidth = 3.5, halfLength = 3.7, speed = 6, bounce = 0.9, kick = 14, decay = 3.5 },
	items = {
		boxReach = 1.8, -- half a box
		halfWidth = 3.5, -- the kart's outline, as in bump
		halfLength = 3.7,
		respawn = 5,
		roulette = 0.8, -- seconds before a picked-up item can be used
		protection = 1.5, -- seconds you cannot be hit again after spinning
		berry = { duration = 1.5, strength = 0.4 },
		banana = { spin = 1.1 },
		gumball = { spin = 1.4, speed = 60, bounces = 3, life = 6 },
		shield = { duration = 8 },
		-- Percent chance of berry, banana, gumball, shield for 1st..8th place.
		odds = {
			{ 10, 45, 10, 35 },
			{ 15, 35, 25, 25 },
			{ 25, 25, 30, 20 },
			{ 30, 20, 30, 20 },
			{ 40, 10, 30, 20 },
			{ 45, 5, 30, 20 },
			{ 50, 5, 30, 15 },
			{ 55, 0, 30, 15 },
		},
	},
	-- What the server accepts from a player's device, and how often it reports back.
	net = { maxSpeed = 170, slack = 15, snapshotRate = 20, reportRate = 30 },
	-- Ratings 1-5; 3 matches the numbers above. color and body name palette colors.
	karts = {
		{
			id = "biscuit",
			name = "Biscuit Buggy",
			price = 0,
			color = "apricot",
			speed = 3,
			accel = 3,
			handling = 3,
			drift = 3,
		},
		{
			id = "cloud",
			name = "Cloud Puff",
			price = 500,
			color = "sky",
			speed = 2,
			accel = 3,
			handling = 5,
			drift = 3,
		},
		{
			id = "jelly",
			name = "Jelly Bean",
			price = 1200,
			color = "bubblegum",
			speed = 3,
			accel = 4,
			handling = 3,
			drift = 4,
		},
		{
			id = "waffle",
			name = "Waffle Wagon",
			price = 2400,
			color = "butter",
			speed = 5,
			accel = 3,
			handling = 3,
			drift = 4,
		},
		{
			id = "cupcake",
			name = "Cupcake Cruiser",
			price = 4500,
			color = "blush",
			speed = 3,
			accel = 5,
			handling = 4,
			drift = 4,
		},
		{
			id = "star",
			name = "Shooting Star Pudding",
			price = 8000,
			color = "lavender",
			speed = 5,
			accel = 4,
			handling = 4,
			drift = 4,
		},
	},
	kartStep = { speed = 0.04, accel = 0.08, handling = 0.06, drift = 0.1 }, -- per rating point
	economy = {
		finish = { 120, 90, 70, 55, 40, 30, 20, 15 },
		multiplier = { chill = 0.8, zippy = 1, zoomy = 1.3 },
		coin = 5,
		coinsPerLap = 12,
		firstClear = 250, -- first top-four finish on each map
		newBest = 25,
	},
	-- Sound ids. The music is from APM's library on Roblox; an empty entry plays the built-in tune.
	audio = {
		explosion = "rbxasset://sounds/impact_explosion_03.mp3",
		blip = "rbxasset://sounds/volume_slider.ogg",
		engine = "rbxasset://sounds/action_falling.ogg",
		jump = "rbxasset://sounds/action_jump.mp3",
		land = "rbxasset://sounds/action_jump_land.mp3",
		splash = "rbxasset://sounds/impact_water.mp3",
		music = {
			menu = "rbxassetid://1837015626", -- Tokyo Drift
			dunes = "rbxassetid://1837584347", -- Race
			jungle = "rbxassetid://1842763322", -- Tear It Up
			reef = "rbxassetid://1836500792", -- Upbeat Jazz
		},
	},
	surfaces = {
		road = { speed = 1, grip = 9 },
		sand = { speed = 0.7, grip = 8, drift = false },
		mud = { speed = 0.45, grip = 9, drift = false },
		ice = { speed = 1, grip = 1.2 },
	},
}
