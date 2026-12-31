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
	surfaces = {
		road = { speed = 1, grip = 9 },
		sand = { speed = 0.7, grip = 8, drift = false },
		mud = { speed = 0.45, grip = 9, drift = false },
		ice = { speed = 1, grip = 1.2 },
	},
}
