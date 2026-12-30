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
		turnRate = 2.1, -- radians per second
		fullTurnSpeed = 18, -- below this, steering weakens
		ballRadius = 2,
	},
	drift = {
		minSpeed = 30,
		minSteer = 0.3,
		turnRate = 1.9,
		steerInfluence = 0.7,
		grip = 5,
		tiers = {
			{ held = 0.9, duration = 0.55, strength = 0.25 },
			{ held = 1.8, duration = 1.0, strength = 0.30 },
			{ held = 2.8, duration = 1.5, strength = 0.35 },
		},
	},
	boostPad = { duration = 0.8, strength = 0.35 },
	surfaces = {
		road = { speed = 1, grip = 9 },
		sand = { speed = 0.7, grip = 8, drift = false },
		mud = { speed = 0.45, grip = 9, drift = false },
		ice = { speed = 1, grip = 1.2 },
	},
}
