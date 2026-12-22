class_name Tune
## Every number worth tuning. Distances are metres, times are seconds, angles are degrees.

# The gun, with the KR-5 numbers from the top-down game.
const GUN := {
	damage = 40.0, rate = 10.0, mag = 30, reload = 2.1, reload_empty = 2.7, spare = 90,
	hip_spread = 2.1, aim_spread = 0.1, move_spread = 1.6,
	kick_up = 0.62, kick_side = 0.3, aim_time = 0.22,
}
const HEAD := 3.0
const LEGS := 0.65

const PLAYER := {
	health = 100.0, walk = 3.9, run = 6.4, sneak = 1.9, aiming = 0.6,
	stamina = 9.0, rest = 7.0, medkits = 2, heal = 60.0, heal_time = 3.2,
	jump = 3.6,
}
## How far each kind of step can be heard.
const NOISE := { walk = 7.0, run = 15.0, sneak = 1.5, shot = 70.0 }

## `react` is the pause between seeing someone and shooting. `spread` is their aim once settled.
const ENEMIES := {
	scavenger = { name = "Scavenger", hp = 80.0, react = 0.7, spread = 1.6, burst = 3, damage = 27.0 },
	deserter = { name = "Deserter", hp = 115.0, react = 0.5, spread = 1.2, burst = 4, damage = 33.0 },
}
const SIGHT := 60.0
## The most people who come after you at once. The rest get ready and hold.
const HUNTERS := 2
const HEAR_HELP := 20.0

const EXTRACT_TIME := 7.0
