class_name Tune
## Every number worth tuning. Distances are metres, times are seconds, angles are degrees.

## Turns a gun's numbers from the top-down game into how it handles in the hand. The KR-5 is the yardstick.
## `fx` is what the hideout and skills give.
static func handling(stats: Dictionary, fx := {}) -> Dictionary:
	var reach: float = stats.range / 230.0
	var steady: float = stats.spread * float(fx.get("spread", 1.0))
	var reload: float = stats.reload * 0.875 * float(fx.get("reload", 1.0))
	var pellets: int = stats.pellets
	return {
		damage = float(stats.damage), pen = float(stats.pen), rate = float(stats.rate), mag = int(stats.mag), pellets = pellets, burst = int(stats.burst),
		reload = reload, reload_empty = reload * 1.28, noise = stats.noise / 6.0,
		hip_spread = 0.4 + steady * 57.0, aim_spread = steady * 3.3, pattern = 1.7 if pellets > 1 else 0.0, move_spread = 0.7, sway = stats.sway * float(fx.get("spread", 1.0)),
		kick_up = clampf(stats.recoil * 56.0, 0.25, 2.2), kick_side = clampf(stats.recoil * 27.0, 0.12, 0.8), aim_time = stats.aim * 0.34,
		near = NEAR * reach, far = FAR * reach,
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
	walk = 3.6, run = 5.9, sneak = 1.7, aiming = 0.6,
	stamina = 9.0, rest = 7.0, heal = 130.0, heal_time = 3.2, bandage = 15.0, swap = 0.55,
	## Share of a round's damage you take, so one bad second doesn't end a raid.
	toughness = 1.15,
	jump = 3.3,
}
## How far each kind of step can be heard.
const NOISE := { walk = 7.0, run = 15.0, sneak = 1.5 }

## What each kind of person wears. Their guns, reactions and aim come from the top-down game.
const WEARS := {
	scav = { armor = ["", "", "", "vest2", "vest2", "plate3"], helmet = ["", "", "", "cap2"] },
	deserter = { armor = ["vest2", "plate3", "plate3", "heavy4"], helmet = ["cap2", "helm3", "helm3", "helm4"] },
	guard = { armor = ["plate3", "plate3", "heavy4"], helmet = ["helm3", "helm3", "helm4"] },
	rival = { armor = ["plate3", "heavy4"], helmet = ["cap2", "helm3", "helm4"] },
	crew = { armor = ["plate3", "plate3", "heavy4"], helmet = ["cap2", "helm3"] },
	boss = { armor = ["heavy4"], helmet = ["helm4"] },
	butcher = { armor = ["fort5"], helmet = ["helm4"] },
	vesna = { armor = ["plate3"], helmet = ["helm3"] },
	harbor = { armor = ["heavy4"], helmet = ["cap2"] },
	heron = { armor = ["plate3"], helmet = ["cap2"] },
}
## Degrees of aim error for each point of `shake`.
const SHAKE := 0.24
const GRENADE := { fuse = 2.4, near = 2.0, far = 7.0, throw = 13.0 }
## `bare` is how often somebody has been through a container before you.
const SEARCH := { bare = 0.55, first = 0.5, empty = 1.6, reach = 1.9 }
## How far off you can tell a fellow scavenger on a clear day.
const KNOWN := 90.0
## Seconds to turn up each thing in a container, and to examine something new, by how rare it is.
const REVEAL := { common = 0.85, uncommon = 1.2, rare = 1.7, epic = 2.4, legendary = 3.4 }
const EXAMINE := { common = 0.8, uncommon = 1.1, rare = 1.6, epic = 2.2, legendary = 3.5 }

## Degrees the barrel wanders: standing still, walking, and as you swing it round. Shots go where it points.
const SWAY := { still = 0.13, walk = 1.15, turn = 1.1, hip = 1.7, crouch = 0.6, tired = 1.7, arm = 0.7 }
## How much harder a gun kicks at a walk.
const MOVING_KICK := 0.45

## A miss this close to your head can be heard going past.
const WHIZ := 3.2

## Leaning out: meters to the side and down, how far your view tips in radians, and how quickly.
const LEAN := { out = 0.4, drop = 0.07, tilt = 0.2, speed = 9.0 }

const SIGHT := 60.0
## Meters a gun is any good for in their hands, for each unit of its range: about 35 for a carbine, 19 for a pistol.
const WORKS_TO := 0.15
## How much wider they shoot at the end of that.
const FAR_SHAKE := 0.5
## How far off they place a sound, for each meter it is away.
const EARS := 0.14
## The most people who come after you at once. The rest get ready and hold.
const HUNTERS := 2
## Seconds before anyone else from farther off comes to see what the shooting is about.
const ANSWER := 45.0
## Nobody stands closer than this to where you begin.
const QUIET_START := 60.0
## Beyond this, people who have not noticed you think a few times a second instead of sixty.
const DOZE := 80.0
const HEAR_HELP := 20.0

const EXTRACT_TIME := 7.0
