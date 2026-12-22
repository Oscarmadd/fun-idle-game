class_name Workshop
## What goes on in the hideout while you are elsewhere: building, crafting, burning fuel, collecting water and mining.
## Everything counts in minutes and carries on while the game is closed. State lives in `profile.base`.

## Crafting without power still works, only slowly.
const SLOW := 0.25

static func fresh(now: float) -> Dictionary:
	return { at = now, on = true, fuel = 0.0, cards = 0, builds = {}, jobs = {}, farms = { water = { ready = 0, part = 0.0 }, crypto = { ready = 0, part = 0.0 } }, boost = {} }

static func can() -> float:
	return Data.all.can_hours * 60.0

static func powered(p: Profile) -> bool:
	return p.base.on and p.base.fuel > 0.0

static func tank(p: Profile) -> float:
	return p.effects().tank * can()

## Real minutes of power left, with solar panels counted in.
static func fuel_left(p: Profile) -> float:
	return p.base.fuel / p.effects().burn

static func refuel(p: Profile) -> int:
	var used := 0
	while p.base.fuel + can() <= tank(p) + 0.01 and p.count("fuel") > 0:
		p.spend({ fuel = 1 })
		p.base.fuel += can()
		used += 1
	return used

static func farm_hours(id: String, p: Profile) -> float:
	if p.room(id) == 0:
		return INF
	if id == "water":
		return [3.0, 2.0, 1.0][p.rooms.water - 1]
	return 9.0 / pow(p.base.cards, 0.72) if p.base.cards > 0 else INF

static func _run_jobs(p: Profile, minutes: float, rate: float, news: Array) -> void:
	for station: String in p.base.jobs:
		var job: Dictionary = p.base.jobs[station]
		if job.left <= 0.0:
			continue
		job.left -= minutes * (1.0 if station in Data.all.hand_powered else rate)
		if job.left > 0.001:
			continue
		job.left = 0.0
		job.items = _made(job)
		news.append("%s: %s %s" % [Data.all.rooms[station].name, job.name, "crew is back" if station == "crew" else "is ready"])

static func _run_farm(p: Profile, id: String, minutes: float) -> void:
	var farm: Dictionary = p.base.farms[id]
	var hours := farm_hours(id, p)
	var cap: int = Data.all.farms[id].cap
	if hours == INF or farm.ready >= cap:
		return
	farm.part += minutes / 60.0 / hours
	var made := mini(cap - farm.ready, floori(farm.part))
	farm.ready += made
	farm.part = 0.0 if farm.ready >= cap else farm.part - made

## Runs the hideout up to `now`. Returns a line of news for everything that finished.
static func run(p: Profile, now: float) -> Array:
	var base := p.base
	var news := []
	var minutes := maxf(0.0, now - base.at)
	base.at = now
	for id: String in base.builds.keys():
		base.builds[id].left -= minutes
		if base.builds[id].left <= 0.0:
			base.builds.erase(id)
			p.finish_build(id)
			news.append("%s is now level %d" % [Data.all.rooms[id].name, p.rooms[id]])
	# One pass for each stretch with power, then whatever is left without it.
	for i in 400:
		if minutes <= 0.0:
			break
		if base.on and base.fuel < 1.0 and p.settings.auto_fuel:
			refuel(p)
		var on := powered(p)
		var stretch := minf(minutes, fuel_left(p)) if on else minutes
		_run_jobs(p, stretch, 1.0 if on else SLOW, news)
		_run_farm(p, "water", stretch)
		if on:
			_run_farm(p, "crypto", stretch)
			base.fuel = maxf(0.0, base.fuel - stretch * p.effects().burn)
			if base.fuel < 0.01:
				base.fuel = 0.0
		minutes -= stretch
	return news

## Random items adding up to roughly `worth`.
static func _haul(worth: float) -> Array:
	var out := []
	var left := worth
	while out.size() < 8 and left > 400.0:
		var fit: Array = Data.items.keys().filter(func(id: String) -> bool:
			var v: int = Data.items[id].value
			return Data.kind(id) != "trophy" and v < 40000 and v <= left and v > left * 0.08)
		if fit.is_empty():
			break
		var item := Data.make(fit.pick_random())
		left -= Data.value(item)
		out.append(item)
	return out

static func _made(job: Dictionary) -> Array:
	if job.has("worth"):
		var items := _haul(job.worth)
		if job.get("gift", "") != "":
			items.append(Data.make(job.gift))
		return items
	var recipe := recipe_of(job.id)
	var out := []
	for i in recipe.count:
		out.append(Data.make(recipe.gives))
	return out

static func recipe_of(id: String) -> Dictionary:
	for c: Dictionary in Data.all.crafts:
		if c.id == id:
			return c
	return {}

static func recipes(station: String) -> Array:
	return Data.all.crafts.filter(func(c: Dictionary) -> bool: return c.station == station)

static func minutes_for(p: Profile, recipe: Dictionary) -> float:
	return recipe.minutes * p.effects().craftSpeed

static func _busy(p: Profile, station: String) -> String:
	if p.room(station) == 0:
		return "Build the %s first." % Data.all.rooms[station].name.to_lower()
	return "It is already busy." if p.base.jobs.has(station) else ""

static func craft(p: Profile, id: String) -> String:
	var recipe := recipe_of(id)
	var wrong := _busy(p, recipe.station)
	if wrong != "":
		return wrong
	if p.room(recipe.station) < recipe.level:
		return "Needs %s level %d." % [Data.all.rooms[recipe.station].name.to_lower(), recipe.level]
	if not p.has_all(recipe.needs):
		return "You are missing materials."
	p.spend(recipe.needs)
	var total := minutes_for(p, recipe)
	p.base.jobs[recipe.station] = { id = id, name = recipe.name, left = total, total = total }
	return ""

static func send_crew(p: Profile, id: String) -> String:
	var job: Dictionary = Data.all.crew_jobs.filter(func(c: Dictionary) -> bool: return c.id == id)[0]
	var wrong := _busy(p, "crew")
	if wrong != "":
		return wrong
	if p.room("crew") < job.level:
		return "Needs salvage crew level %d." % job.level
	if p.money < job.money:
		return "You can't afford that."
	if not p.has_all(job.needs):
		return "You are missing supplies."
	p.money -= job.money
	p.spend(job.needs)
	# Most trips are ordinary and a few are very good.
	p.base.jobs.crew = { id = id, name = job.name, left = float(job.minutes), total = float(job.minutes), worth = lerpf(job.worth[0], job.worth[1], pow(randf(), 1.7)) }
	return ""

## Leaves a few things from the stash on the shrine. They don't come back.
static func offer(p: Profile, uids: Array) -> String:
	var wrong := _busy(p, "shrine")
	if wrong != "":
		return wrong
	var gifts: Array = p.stash.items.filter(func(i: Dictionary) -> bool: return i.uid in uids).slice(0, Data.all.shrine.limit)
	if gifts.is_empty():
		return "Put something on it first."
	var total := 0
	for item: Dictionary in gifts:
		total += Data.value(item)
		Carry.remove(p.stash, item)
	var wishes: Array = Data.items.keys().filter(func(id: String) -> bool: return p.wants(id) > 0)
	var minutes := float(Data.all.shrine.minutes)
	p.base.jobs.shrine = { id = "shrine", name = "Offering", left = minutes, total = minutes, worth = total * randf_range(0.5, 1.6),
		gift = wishes.pick_random() if total >= 30000 and not wishes.is_empty() and randf() < 0.25 else "" }
	return ""

## Moves what a station has made to the stash. Whatever doesn't fit waits there.
static func collect(p: Profile, station: String) -> String:
	if Data.all.farms.has(station):
		var farm: Dictionary = p.base.farms[station]
		var got := 0
		while farm.ready > 0 and Carry.auto_put(p.stash, Data.make(Data.all.farms[station].item)):
			farm.ready -= 1
			got += 1
		return "" if got > 0 else "There is nothing to collect, or no room for it."
	var job: Dictionary = p.base.jobs.get(station, {})
	if job.is_empty() or job.left > 0.0:
		return "It isn't finished yet."
	job.items = job.items.filter(func(i: Dictionary) -> bool: return not Carry.auto_put(p.stash, i))
	if not job.items.is_empty():
		return "The stash is full, so some of it is still waiting."
	p.base.jobs.erase(station)
	p.upkeep(job.total)
	if not recipes(station).is_empty():
		p.count_job("craft", station)
	return ""

## Stations with something waiting to be picked up.
static func waiting(p: Profile) -> Array:
	return p.base.jobs.keys().filter(func(id: String) -> bool: return p.base.jobs[id].left <= 0.0) + p.base.farms.keys().filter(func(id: String) -> bool: return p.base.farms[id].ready > 0)

static func install_card(p: Profile) -> String:
	if p.base.cards >= p.effects().cards:
		return "There is no free slot. Upgrade the farm first."
	if p.count("gpu") == 0:
		return "You need a graphics card."
	p.spend({ gpu = 1 })
	p.base.cards += 1
	return ""
