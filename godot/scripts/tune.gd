class_name Tune
## Every number worth tuning. Distances are metres, times are seconds, angles are degrees.

# The gun, with the KR-5 numbers from the top-down game.
const GUN := {
	damage = 40.0, pen = 3.0, rate = 10.0, mag = 30, reload = 2.1, reload_empty = 2.7, spare = 90,
	hip_spread = 2.1, aim_spread = 0.1, move_spread = 1.6,
	kick_up = 0.62, kick_side = 0.3, aim_time = 0.22,
}
## Rounds hit hardest up to NEAR and weaken until FAR, where this share of the damage and penetration is left.
const NEAR := 12.0
const FAR := 75.0
const FAR_DAMAGE := 0.5
const FAR_PEN := 0.75
## An arm in the way slows a round down before it reaches the body.
const THROUGH_ARM := 0.55
const BLEED_CHANCE := 0.3
## Health lost each second for every open wound.
const BLEED := 0.9

const PLAYER := {
	walk = 3.9, run = 6.4, sneak = 1.9, aiming = 0.6,
	stamina = 9.0, rest = 7.0, medkits = 1, heal = 130.0, heal_time = 3.2, bandages = 3, bandage = 15.0,
	armor = "plate3", helmet = "cap2",
	## Share of a round's damage you take, so one bad second doesn't end a raid.
	toughness = 0.95,
	jump = 3.6,
}
## How far each kind of step can be heard.
const NOISE := { walk = 7.0, run = 15.0, sneak = 1.5, shot = 70.0 }

## `react` is the pause between seeing someone and shooting. `spread` is their aim once settled.
const ENEMIES := {
	scavenger = { name = "Scavenger", react = 0.7, spread = 1.6, burst = 3,
		armor = ["", "", "", "vest2", "vest2", "plate3"], helmet = ["", "", "", "cap2"] },
	deserter = { name = "Deserter", react = 0.5, spread = 1.2, burst = 4,
		armor = ["vest2", "plate3", "plate3", "heavy4"], helmet = ["cap2", "helm3", "helm3", "helm4"] },
}
const SIGHT := 60.0
## The most people who come after you at once. The rest get ready and hold.
const HUNTERS := 2
const HEAR_HELP := 20.0

const EXTRACT_TIME := 7.0
