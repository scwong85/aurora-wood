class_name DungeonRun
extends RefCounted
## One visit to the Shifting Wood: which areas it has, how strong its monsters are, how many revives are left and what
## the last chest holds. Everything random about its shape comes from `seed_value`.

const CHAMPION_HP: float = 7.0
const GEAR_CHANCE: float = 0.03
const DUST_CHANCE: float = 0.22
## Health of a boss far above its own level, in ordinary monsters for each level. Early bosses would fall in seconds without it.
const BOSS_WORTH: float = 0.9

static var _curves: Dictionary = {}

var step: Dictionary = {}
var depth: int = 1
var level: int = 30
var seed_value: int = 0
var party: int = 1
## In a shared run every hero meets monsters of their own level.
var shared: bool = false
var omens: Array[String] = []
var areas: Array[Dictionary] = []
var kinds: Array[String] = []  # "hunt", "champion", "vault" or "boss" for each area
var number: int = 0
var revives: int = 3
var time: float = 0.0
var cleared: bool = false
## The day it belongs to, if it is the wood of the day.
var daily: int = -1
## The hero has never been faster.
var record: bool = false


static func steps() -> Array:
	return DB.dungeons["steps"]


## `at_depth` only matters in the Endless Wood. `heroes` makes monsters sturdier for a party.
static func create(step_id: String, hero_level: int, at_depth: int, run_seed: int, heroes: int = 1, together: bool = false) -> DungeonRun:
	var run: DungeonRun = DungeonRun.new()
	run.step = steps().filter(func(s: Dictionary) -> bool: return s["id"] == step_id)[0]
	run.depth = maxi(1, at_depth) if run.endless() else 1
	run.shared = together
	run.level = clampi(hero_level, int(run.step["level"]), int(run.step["top"]) if not together else DB.level_cap())
	run.seed_value = run_seed
	run.party = heroes
	run._plan()
	return run


func endless() -> bool:
	return step["id"] == "endless"


func title() -> String:
	if daily >= 0:
		return "Wood of the Day"
	return "%s, depth %d" % [step["name"], depth] if endless() else str(step["name"])


func _plan() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var amount: int = 0 if not endless() or depth < 3 else 1 if depth < 6 else 2 if depth < 10 else 3
	var signs: Array = (DB.dungeons["omens"] as Dictionary).keys()
	DungeonMaps._shuffle(signs, rng)
	omens.assign(signs.slice(0, amount))
	revives = int(step["revives"]) + int(omen("revives", 0.0))
	var lands: Array[String] = DungeonMaps.themes()
	DungeonMaps._shuffle(lands, rng)
	var special: int = rng.randi_range(0, int(step["areas"]) - 1)
	for i: int in int(step["areas"]):
		var natives: Array[String] = DungeonMaps.natives(lands[i])
		DungeonMaps._shuffle(natives, rng)
		natives = natives.slice(0, 3)
		var kind: String = "hunt" if i != special else ["champion", "vault"][rng.randi_range(0, 1)]
		var crowd: int = roundi(int(step["crowd"]) * omen("crowd", 1.0) * (0.6 if kind == "champion" else 1.0))
		var area: Dictionary = DungeonMaps.area(i, lands[i], natives, crowd, rng)
		area["name"] = "%s  %d/%d" % [title(), i + 1, int(step["areas"]) + 1]
		if kind == "champion":
			area["spawns"].append({"monster": natives[0], "x": area["gate"][0] - 8, "y": _ground(area, area["gate"][0] - 8), "max": 1, "once": true, "champion": true})
		areas.append(area)
		kinds.append(kind)
	var bosses: Array = (DB.dungeons["bosses"] as Dictionary).keys().filter(func(id: String) -> bool: return int(DB.dungeons["bosses"][id]) <= int(step["level"]))
	var last: Dictionary = DungeonMaps.arena(areas.size(), str(bosses[rng.randi_range(0, bosses.size() - 1)]), rng)
	last["name"] = "%s  %d/%d" % [title(), int(step["areas"]) + 1, int(step["areas"]) + 1]
	areas.append(last)
	kinds.append("boss")


static func _ground(area: Dictionary, x: int) -> int:
	for rect: Array in area["solids"]:
		if x >= int(rect[0]) and x < int(rect[0]) + int(rect[2]):
			return int(rect[1])
	return int(area["size"][1]) - 4


## Makes the areas known to the game, so travelling to them works like any other map.
func open() -> void:
	close()
	for area: Dictionary in areas:
		DB.maps[area["id"]] = area


static func close() -> void:
	for id: String in DB.maps.keys():
		if DungeonMaps.is_dungeon(id):
			DB.maps.erase(id)


func map_id(index: int = -1) -> String:
	return DungeonMaps.PREFIX + str(number if index < 0 else index)


# --- Monsters -----------------------------------------------------------------------------------

## The product (or, for revives, the sum) of what the omens change.
func omen(key: String, start: float) -> float:
	var value: float = start
	for id: String in omens:
		if DB.dungeons["omens"][id].has(key):
			value = value + float(DB.dungeons["omens"][id][key]) if key == "revives" else value * float(DB.dungeons["omens"][id][key])
	return value


## A monster with the strength of another level. Its place in the order of monsters of its own level stays.
static func at_level(id: String, to: int) -> Dictionary:
	var def: Dictionary = (DB.monsters[id] as Dictionary).duplicate(true)
	var from: int = int(def["level"])
	for stat: String in ["hp", "exp", "attack", "defense", "avoid", "accuracy"]:
		def[stat] = float(def[stat]) * curve(stat, to) / maxf(1.0, curve(stat, from))
	if def.has("boss") and to > from:
		var worth: float = lerpf(1.0, maxf(1.0, BOSS_WORTH * to * curve("hp", to) / float(def["hp"])), minf((to - from) / 30.0, 1.0))
		def["hp"] = float(def["hp"]) * worth
		def["exp"] = float(def["exp"]) * worth
	if def.has("inflict") and def["inflict"].has("power"):
		def["inflict"]["power"] = float(def["inflict"]["power"]) * curve("attack", to) / curve("attack", from)
	def["hp"] = maxi(1, roundi(def["hp"]))
	def["exp"] = maxi(1, roundi(def["exp"]))
	def["attack"] = roundf(def["attack"])
	def["level"] = to
	return def


## A monster from anywhere in the world, brought to the level of this run.
func scaled(id: String, champion: bool = false) -> Dictionary:
	var def: Dictionary = at_level(id, level)
	var growth: Dictionary = DB.dungeons["growth"]
	var deeper: int = depth - 1
	def["hp"] = maxi(1, roundi(def["hp"] * pow(float(growth["hp"]), deeper) * omen("hp", 1.0) * (1.0 + 0.7 * (party - 1)) * (CHAMPION_HP if champion else 1.0)))
	def["attack"] = roundf(def["attack"] * pow(float(growth["attack"]), deeper) * omen("attack", 1.0) * (1.25 if champion else 1.0))
	def["exp"] = maxi(1, roundi(def["exp"] * (5.0 if champion else 1.0)))
	def["speed"] = float(def["speed"]) * omen("speed", 1.0)
	if def.has("move"):
		def["move"]["cooldown"] = float(def["move"]["cooldown"]) * omen("haste", 1.0)
	if champion:
		def["name"] = "Champion " + str(def["name"])
		def["scale"] = float(def.get("scale", 1.0)) * 1.55
		def["champion"] = true
	return def


## A typical value of one stat for ordinary monsters of a level, read off the monsters the game has.
static func curve(stat: String, at: int) -> float:
	if not _curves.has(stat):
		var sums: Dictionary = {}
		for id: String in DB.monsters:
			var def: Dictionary = DB.monsters[id]
			if def.has("boss") or def.has("summoned") or def.has("sprite"):
				continue
			sums[int(def["level"])] = sums.get(int(def["level"]), []) + [float(def[stat])]
		var points: Array[Vector2] = []
		var levels: Array = sums.keys()
		levels.sort()
		for one: int in levels:
			var total: float = 0.0
			for value: float in sums[one]:
				total += value
			points.append(Vector2(one, total / sums[one].size()))
		_curves[stat] = points
	var points: Array[Vector2] = _curves[stat]
	for i: int in range(1, points.size()):
		if at <= points[i].x:
			return maxf(1.0, remap(at, points[i - 1].x, points[i].x, points[i - 1].y, points[i].y))
	return maxf(1.0, points[-1].y * at / points[-1].x)


# --- Rewards ------------------------------------------------------------------------------------

## Deeper runs, omens and friends fill the chest better.
func richness() -> float:
	return 1.0 + float(DB.dungeons["growth"]["loot"]) * (depth - 1) + 0.12 * omens.size() + 0.1 * (party - 1)


## What a fallen monster leaves here, next to the materials it always carries.
func loot(monster: Monster, rng: RandomNumberGenerator, hero: CharacterData) -> Array:
	var items: Array = []
	if monster is Ward:
		return items
	var base: Dictionary = DB.monsters[monster.id]
	var ratio: float = curve("exp", level) / curve("exp", int(base["level"]))
	var coins: Array = DB.drops[monster.id]["coins"]
	if not base.has("boss") and rng.randf() < 0.7:
		items.append({"id": "", "qty": maxi(1, roundi(rng.randf_range(float(coins[0]), float(coins[1])) * sqrt(ratio)))})
	for entry: Dictionary in DB.drops[monster.id]["items"]:
		if DB.item(entry["id"]).get("tab", "") == "misc" and rng.randf() < float(entry["chance"]):
			items.append({"id": entry["id"], "qty": 1})
	if monster.def.has("champion"):
		items.append({"id": "dream_dust", "qty": rng.randi_range(4, 7)})
		items.append({"id": gear(rng, hero), "qty": 1})
	elif rng.randf() < DUST_CHANCE * richness():
		items.append({"id": "dream_dust", "qty": 1})
	elif rng.randf() < GEAR_CHANCE:
		items.append({"id": gear(rng, hero), "qty": 1})
	return items


## Gear of this run's level that the hero can wear.
func gear(rng: RandomNumberGenerator, hero: CharacterData, unique: bool = false) -> String:
	var fits: Array = DB.items.keys().filter(func(id: String) -> bool:
		var def: Dictionary = DB.item(id)
		if def["tab"] != "equip" or int(def.get("level", 0)) > level or int(def.get("level", 0)) < level - 14 or def.get("set", "") == hero.class_set():
			return false
		return (def["rarity"] == "unique") == unique and hero.equip_problem(id).begins_with("Only") == false)
	return str(fits[rng.randi_range(0, fits.size() - 1)]) if not fits.is_empty() else "protection_charm"


## The chest of a vault or, `last`, the one behind the boss.
func chest(rng: RandomNumberGenerator, hero: CharacterData, last: bool) -> Array:
	var rich: float = richness() * (1.0 if last else 0.4)
	var items: Array = [{"id": "", "qty": roundi(curve("exp", level) * rng.randf_range(9.0, 13.0) * rich)},
		{"id": "dream_dust", "qty": maxi(1, roundi(rng.randi_range(int(step["dust"][0]), int(step["dust"][1])) * rich))},
		{"id": ["weapon_scroll_60", "armor_scroll_60", "glove_scroll_60", "accessory_scroll_60"][rng.randi_range(0, 3)], "qty": 1 + int(last)}]
	if not last:
		items.append({"id": gear(rng, hero), "qty": 1})
		return items
	var thread: int = roundi(rng.randi_range(int(step["thread"][0]), int(step["thread"][1])) * rich)
	if thread > 0:
		items.append({"id": "dream_thread", "qty": thread})
	if rng.randf() < float(step["heart"]) * rich:
		items.append({"id": "dream_heart", "qty": 1})
	items.append({"id": gear(rng, hero), "qty": 1})
	if rng.randf() < 0.3 * rich:
		items.append({"id": gear(rng, hero, true), "qty": 1})
	if rng.randf() < 0.35 * rich:
		items.append({"id": ["weapon_scroll_10", "armor_scroll_10", "clean_slate_scroll", "protection_charm"][rng.randi_range(0, 3)], "qty": 1})
	if endless() and hero.class_set() != "" and rng.randf() < 0.3 * rich:
		var pieces: Array = DB.sets[hero.class_set()]["pieces"]
		items.append({"id": pieces[rng.randi_range(0, pieces.size() - 1)], "qty": 1})
	return items


# --- Progress of a hero --------------------------------------------------------------------------

## The deepest endless run a hero may start.
static func open_depth(hero: CharacterData) -> int:
	return maxi(int(hero.flags.get("deepest", 0)) + 1, TestBench.DEPTH if TestBench.active(hero) else 1)


func finish(hero: CharacterData) -> void:
	cleared = true
	hero.flags["runs"] = int(hero.flags.get("runs", 0)) + 1
	if endless() and daily < 0:
		hero.flags["deepest"] = maxi(int(hero.flags.get("deepest", 0)), depth)
	record = Records.note(hero, self)
	Game.record_quest("do", "wood")


## Three sizes of number for the counter at the top of the screen.
func clock() -> String:
	return Records.clock(time)
