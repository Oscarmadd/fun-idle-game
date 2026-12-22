class_name Body
extends RefCounted
## What a round does to someone. The player and the enemies follow the same rules:
## losing the head or chest is fatal, a lost limb slows you or spoils your aim, and
## armor may stop a round, wearing out as it does.

const PARTS := {
	head = { name = "head", hp = 35.0 }, chest = { name = "chest", hp = 85.0 }, stomach = { name = "stomach", hp = 70.0 },
	arm_l = { name = "arm", hp = 55.0 }, arm_r = { name = "arm", hp = 55.0 }, leg_l = { name = "leg", hp = 60.0 }, leg_r = { name = "leg", hp = 60.0 },
}
const ARMORS := {
	vest2 = { name = "Soft vest", grade = 2.0, points = 40.0, slow = 1.0 },
	plate3 = { name = "Plate carrier", grade = 3.0, points = 60.0, slow = 0.96 },
	heavy4 = { name = "Assault armor", grade = 4.0, points = 80.0, slow = 0.9 },
	fort5 = { name = "Bulwark armor", grade = 5.0, points = 105.0, slow = 0.84 },
}
const HELMETS := {
	cap2 = { name = "Bump helmet", grade = 2.0, points = 18.0 },
	helm3 = { name = "Combat helmet", grade = 3.0, points = 30.0 },
	helm4 = { name = "Assault helmet", grade = 4.0, points = 40.0 },
}

var hp := {}
## Which armor and helmet are worn, or nothing, and how much is left in each.
var armor := ""
var armor_left := 0.0
var helmet := ""
var helmet_left := 0.0
var bleeding := 0
## Bosses take more killing. It counts half for the head.
var tough := 1.0

## For you alone: one round never kills you outright if you were unhurt there.
var spared := false

func _init(with_armor := "", with_helmet := "", toughness := 1.0) -> void:
	tough = toughness
	for part: String in PARTS:
		hp[part] = full(part)
	wear(with_armor, with_helmet)

func wear(with_armor: String, with_helmet: String) -> void:
	armor = with_armor
	armor_left = ARMORS[armor].points if armor != "" else 0.0
	helmet = with_helmet
	helmet_left = HELMETS[helmet].points if helmet != "" else 0.0

func full(part: String) -> float:
	return PARTS[part].hp * (lerpf(1.0, tough, 0.5) if part == "head" else tough)

func dead() -> bool:
	return hp.head <= 0.0 or hp.chest <= 0.0

## All of it together, out of 100.
func health() -> float:
	if dead():
		return 0.0
	var left := 0.0
	var most := 0.0
	for part: String in PARTS:
		left += hp[part]
		most += full(part)
	return maxf(1.0, 100.0 * left / most)

func lost(kind: String) -> int:
	return int(hp[kind + "_l"] <= 0.0) + int(hp[kind + "_r"] <= 0.0)

## Damage left after flying `far` metres from this gun, as a share.
static func carry(gun: Dictionary, far: float) -> float:
	return lerpf(1.0, Tune.FAR_DAMAGE, smoothstep(gun.near, gun.far, far))

static func bite(gun: Dictionary, far: float) -> float:
	return gun.pen * lerpf(1.0, Tune.FAR_PEN, smoothstep(gun.near, gun.far, far))

## Chance for a round to get through, from its penetration against the armor's class and wear.
static func chance(pen: float, grade: float, worn: float) -> float:
	return clampf(0.45 + 0.4 * (pen - grade * (0.4 + 0.6 * worn)), 0.05, 0.95)

## Takes a round and says what it did: { dealt, stopped, broke, dead }.
func hit(part: String, damage: float, pen: float) -> Dictionary:
	var out := { dealt = damage, stopped = false, broke = "", dead = false }
	if part == "head" and helmet_left > 0.0:
		var gear: Dictionary = HELMETS[helmet]
		out.stopped = randf() > chance(pen, gear.grade, helmet_left / gear.points)
		helmet_left -= damage * (0.32 if out.stopped else 0.2)
		if helmet_left <= 0.0:
			out.broke = gear.name
	elif part in ["chest", "stomach"] and armor_left > 0.0:
		var gear: Dictionary = ARMORS[armor]
		out.stopped = randf() > chance(pen, gear.grade, armor_left / gear.points)
		armor_left -= damage * (0.32 if out.stopped else 0.2)
		if armor_left <= 0.0:
			out.broke = gear.name
	armor_left = maxf(0.0, armor_left)
	helmet_left = maxf(0.0, helmet_left)
	if out.stopped:
		out.dealt = damage * 0.12
	elif randf() < Tune.BLEED_CHANCE:
		bleeding = mini(3, bleeding + 1)
	if spared and hp[part] >= full(part) * 0.9:
		out.dealt = minf(out.dealt, hp[part] * 0.85)
	wound(part, out.dealt)
	out.dead = dead()
	return out

## Damage past what a limb has left is felt everywhere else.
func wound(part: String, damage: float) -> void:
	var taken := minf(hp[part], damage)
	hp[part] -= taken
	# A ruined stomach is worse news than a ruined arm.
	var spill := (damage - taken) * (1.6 if part == "stomach" else 0.8)
	if spill <= 0.0 or dead():
		return
	var rest := 0.0
	for other: String in hp:
		rest += hp[other]
	if rest > 0.0:
		spill = minf(spill, rest)
		for other: String in hp:
			hp[other] -= spill * hp[other] / rest

func bleed(dt: float) -> void:
	if bleeding > 0:
		wound("stomach" if hp.stomach > 0.0 else "chest", bleeding * Tune.BLEED * dt)

## Mends the worst parts first.
func mend(amount: float) -> void:
	bleeding = 0
	var parts := hp.keys()
	parts.sort_custom(func(a: String, b: String) -> bool: return hp[a] / full(a) < hp[b] / full(b))
	for part: String in parts:
		var dose := minf(amount, full(part) - hp[part])
		hp[part] += dose
		amount -= dose
