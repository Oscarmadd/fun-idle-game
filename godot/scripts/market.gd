class_name Market
## The flea market. There is no server: every other trader is simulated, with a name and a mood about prices.
## Times are in minutes.

const LISTINGS := 70
const FIRST := ["Mosin", "Rat", "Grim", "Salty", "Duct", "Cold", "Lucky", "Half", "Rusty", "Old", "Silent", "Wet", "Bush", "Tin", "Gravel", "Quiet", "Border", "Night", "Loot", "Broken"]
const LAST := ["Pavel", "Goblin", "Boots", "Marek", "Wizard", "Tape", "Badger", "Nomad", "Pockets", "Viper", "Otter", "Compass", "Kettle", "Ghost", "Jonas", "Heron", "Lantern", "Mags", "Dmitri", "Socks"]
const WEIGHT := { common = 6.0, uncommon = 6.0, rare = 4.0, epic = 1.6, legendary = 0.12 }

static func fresh() -> Dictionary:
	return { listings = [], mine = [], log = [], at = 0.0 }

static func trader() -> String:
	return FIRST.pick_random() + ["", "_", ""].pick_random() + LAST.pick_random() + (str(randi_range(1, 99)) if randf() < 0.45 else "")

## Going rate against an item's listed value. It drifts from hour to hour.
static func trend(id: String, now: float) -> float:
	var h := float(id.hash() % 9973)
	var t := now / 60.0
	return 1.0 + sin(t * 0.37 + h) * 0.11 + sin(t * 1.9 + h * 2.0) * 0.06

static func going_rate(item: Dictionary, now: float) -> int:
	return roundi(Data.value(item) * trend(item.id, now))

## What other people usually ask. Building supplies are hoarded, so they go for more than you can get for them.
static func asking_rate(item: Dictionary, now: float) -> int:
	return maxi(1, roundi(going_rate(item, now) * float(Data.all.scarcity[item.id])))

static func _listing(now: float) -> Dictionary:
	var table := {}
	for id: String in Data.items:
		var info: Dictionary = Data.items[id]
		if info.kind != "trophy" or info.rarity == "legendary":
			table[id] = WEIGHT[info.rarity]
	var item := Data.make(Data.pick(table), Data.random_mods(0.3))
	if item.has("points") and randf() < 0.4:
		item.points = roundi(item.points * randf_range(0.45, 0.95))
	if item.has("uses"):
		item.uses = randi_range(1, item.uses)
	# Now and then somebody misprices something, which is what makes browsing worth it.
	var mood := randf_range(0.55, 0.75) if randf() < 0.07 else (randf_range(1.3, 1.9) if randf() < 0.15 else randf_range(0.92, 1.22))
	return { item = item, seller = trader(), price = maxi(50, roundi(asking_rate(item, now) * mood / 10.0) * 10), until = now + randf_range(4.0, 90.0) }

## Moves the market on to `now`, after a break of any length. Returns your sales.
static func move(market: Dictionary, now: float) -> Array:
	var minutes: float = now - market.at if market.at > 0.0 else 90.0
	if minutes < 0.05:
		return []
	market.at = now
	market.listings = market.listings.filter(func(l: Dictionary) -> bool:
		var cheap: float = float(l.price) / asking_rate(l.item, now)
		return l.until > now and randf() > 1.0 - exp(-minutes * (0.22 if cheap < 0.8 else 0.03)))
	while market.listings.size() < LISTINGS:
		market.listings.append(_listing(now))
	var sold := []
	market.mine = market.mine.filter(func(offer: Dictionary) -> bool:
		# Fair prices sell in a few minutes, dear ones take far longer, silly ones never do.
		var ratio: float = float(offer.price) / maxi(1, going_rate(offer.item, now))
		var each := 0.0 if ratio > 1.8 else minf(2.0, 0.35 * exp(-5.5 * (ratio - 0.85)))
		if randf() > 1.0 - exp(-minutes * each):
			return true
		sold.append({ item = offer.item, price = offer.price, buyer = trader() })
		return false)
	return sold
