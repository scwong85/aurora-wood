class_name CharacterData
extends RefCounted
## Everything that is saved about a hero, plus the rules that change it.
## Has no scene dependencies, so all progression logic runs in unit tests.

const STATS: Array[String] = ["str", "dex", "int", "luk"]
const EQUIP_SLOTS: Array[String] = [
	"weapon", "shield", "hat", "top", "bottom", "shoes", "gloves", "cape", "earring", "ring1", "ring2", "pendant",
]
## Stats only class sets give. Each changes how one job line plays.
const PERKS: Array[String] = [
	"gauge_keep", "dive_power", "charge_speed", "relight", "refreeze", "shield_size", "pet_speed", "aim_speed", "moon_luck", "ambush_kill",
]
const AP_PER_LEVEL: int = 5
const SP_PER_LEVEL: int = 3
const SKILL_SLOTS: int = 8
const ITEM_SLOTS: int = 4
## Skills that left the game, with the tier whose points they used. Loading a hero gives those points back.
const RETIRED: Dictionary = {
	"lunge": 2, "counter_stance": 2, "sword_garden": 3,
	"wild_heart": 2, "arrow_rain": 2, "ember_arrow": 2, "nimble_draw": 2, "thorn_snare": 3,
	"poison_mist": 2, "ember_veil": 2, "sea_of_embers": 3, "winter_circle": 3, "powder_trap": 3, "smoke_garden": 3, "magma_pool": 3,
}

var name: String = "Hero"
var difficulty: String = "relaxed"
var permadeath: bool = false
var look: Dictionary = {"skin": 0, "hair": 0, "hair_color": 0}
var level: int = 1
var exp_points: int = 0
var class_id: String = "novice"
var stats: Dictionary = {"str": 4, "dex": 4, "int": 4, "luk": 4}
var ap: int = 9
var sp: Dictionary = {"0": 0, "1": 0}  # one pool per job tier; pools never mix
var hp: int = 50
var mp: int = 20
var coins: int = 0
var inventory: Inventory = Inventory.new()
var equipment: Dictionary = {}
## Looks only, see Costumes: part -> what is worn over the gear, and the costumes bought.
var costume: Dictionary = {}
var wardrobe: Array = []
var skills: Dictionary = {}
var skill_keys: Array = []
var item_keys: Array = []
var quests: Dictionary = {}
var flags: Dictionary = {}
var map_id: String = "hearthwick"
var town_id: String = "hearthwick"
var playtime: float = 0.0

## Timed buffs: skill or item id -> {"time": float, "stats": Dictionary}. Not saved.
var buffs: Dictionary = {}
## Tells apart two heroes of the same name when saves from two places meet.
var born: String = ""


func _init() -> void:
	skill_keys.resize(SKILL_SLOTS)
	skill_keys.fill("")
	item_keys.resize(ITEM_SLOTS)
	item_keys.fill("")


static func create(hero_name: String, mode: String, hero_look: Dictionary = {}) -> CharacterData:
	var hero: CharacterData = CharacterData.new()
	hero.name = hero_name
	hero.difficulty = mode
	hero.look.merge(hero_look, true)
	for id: String in ["wooden_sword", "linen_shirt", "linen_trousers", "plain_shoes"]:
		hero.equipment[DB.item(id)["slot"]] = ItemFactory.create(id)
	hero.inventory.add_id("red_potion", 10)
	hero.inventory.add_id("blue_potion", 5)
	hero.item_keys[0] = "red_potion"
	hero.item_keys[1] = "blue_potion"
	hero.full_heal()
	return hero


# --- Class helpers -------------------------------------------------------------

func class_def() -> Dictionary:
	return DB.classes[class_id]


func tier() -> int:
	return int(class_def().get("tier", 0))


## The class and every class it advanced from, newest first.
func class_chain() -> Array[String]:
	var chain: Array[String] = []
	var current: String = class_id
	while current != "":
		chain.append(current)
		current = str(DB.classes[current].get("from", ""))
	return chain


# --- Levels --------------------------------------------------------------------

func exp_needed() -> int:
	return Formulas.exp_to_next(level, DB.exp_table)


## Adds EXP and returns how many levels were gained.
func gain_exp(amount: int) -> int:
	if level >= DB.level_cap():
		return 0
	exp_points += amount
	var gained: int = 0
	while level < DB.level_cap() and exp_points >= exp_needed():
		exp_points -= exp_needed()
		level += 1
		gained += 1
		ap += AP_PER_LEVEL
		# Once the next job is open, points belong to that job, which pays them on advancing.
		if tier() == 0:
			sp["0"] = int(sp["0"]) + 1
		elif not _next_job_open(level - 1):
			sp[str(tier())] = int(sp.get(str(tier()), 0)) + SP_PER_LEVEL
	if level >= DB.level_cap():
		exp_points = 0
	if gained > 0:
		full_heal()
	return gained


# --- Ability points --------------------------------------------------------------

func allocate(stat: String, amount: int = 1) -> bool:
	if amount <= 0 or ap < amount or not stats.has(stat):
		return false
	stats[stat] = int(stats[stat]) + amount
	ap -= amount
	return true


## Spends all AP: one in five into the secondary stat, the rest into the main stat.
func auto_assign() -> void:
	var secondary: int = floori(ap / 5.0)
	allocate(str(class_def()["secondary"]), secondary)
	allocate(str(class_def()["main"]), ap)


func reset_ap() -> void:
	for stat: String in STATS:
		ap += int(stats[stat]) - 4
		stats[stat] = 4
	clamp_vitals()


# --- Jobs and skills ---------------------------------------------------------------

## True when a hero of `at_level` already meets the level of their next job.
func _next_job_open(at_level: int) -> bool:
	for id: String in DB.classes:
		if DB.classes[id]["from"] == class_id and at_level >= int(DB.classes[id]["level"]):
			return true
	return false


## The jobs this hero may choose next. Samples are unfinished lines, for test heroes only.
func jobs_ahead() -> Array:
	return DB.classes.keys().filter(func(id: String) -> bool:
		return DB.classes[id]["from"] == class_id and (TestBench.active(self) or not DB.classes[id].get("sample", false)))


func can_advance(target: String) -> bool:
	var def: Dictionary = DB.classes.get(target, {})
	return not def.is_empty() and def.get("from", "") == class_id \
		and level >= int(def["level"])


## Advancing refunds AP once, so novice points are never wasted on the wrong stat.
func advance_job(target: String) -> bool:
	if not can_advance(target):
		return false
	class_id = target
	reset_ap()
	var pool: String = str(tier())
	# Levels gained past the requirement before advancing still pay out skill points.
	sp[pool] = int(sp.get(pool, 0)) + 1 + SP_PER_LEVEL * (level - int(class_def()["level"]))
	full_heal()
	return true


func skill_level(id: String) -> int:
	return int(skills.get(id, 0))


func skill_points_for(skill: Dictionary) -> int:
	return int(sp.get(str(int(skill["tier"])), 0))


func can_learn(id: String) -> bool:
	var skill: Dictionary = DB.skills.get(id, {})
	if skill.is_empty() or not (skill["class"] in class_chain()):
		return false
	if skill_level(id) >= int(skill["maxLevel"]) or skill_points_for(skill) <= 0:
		return false
	var needs: Variant = skill.get("requires")
	return not (needs is Dictionary) or skill_level(str(needs["skill"])) >= int(needs["level"])


func learn(id: String) -> bool:
	if not can_learn(id):
		return false
	var pool: String = str(int(DB.skills[id]["tier"]))
	sp[pool] = int(sp[pool]) - 1
	skills[id] = skill_level(id) + 1
	if skill_level(id) == 1 and DB.skills[id]["type"] != "passive" and not (id in skill_keys):
		var free: int = skill_keys.find("")
		if free >= 0:
			skill_keys[free] = id
	return true


func reset_skills() -> void:
	for id: String in skills:
		var pool: String = str(int(DB.skills[id]["tier"]))
		sp[pool] = int(sp.get(pool, 0)) + skill_level(id)
	skills.clear()
	skill_keys.fill("")


# --- Equipment -----------------------------------------------------------------------

func equip_problem(id: String) -> String:
	var def: Dictionary = DB.item(id)
	if level < int(def.get("level", 0)):
		return "Requires level %d" % int(def["level"])
	var allowed: Array = def.get("classes", [])
	if not allowed.is_empty():
		var fits: bool = false
		for owned: String in class_chain():
			fits = fits or owned in allowed
		if not fits:
			var names: PackedStringArray = []
			for entry: String in allowed:
				names.append(str(DB.classes[entry]["name"]))
			return "Only for: " + ", ".join(names)
	var needs: Dictionary = def.get("requires", {})
	for stat: String in needs:
		if int(stats[stat]) < int(needs[stat]):
			return "Requires %d %s" % [int(needs[stat]), stat.to_upper()]
	return ""


## Equips from an inventory slot, swapping whatever was worn. Returns "" or the reason it failed.
func equip_from(index: int) -> String:
	var item: Dictionary = inventory.slots("equip")[index]
	if item.is_empty():
		return "Nothing there"
	var id: String = str(item["id"])
	var problem: String = equip_problem(id)
	if problem != "":
		return problem
	var slot: String = str(DB.item(id)["slot"])
	if slot == "ring":
		slot = "ring2" if equipment.has("ring1") and not equipment.has("ring2") else "ring1"
	var two_handed: bool = slot == "weapon" and weapon_type_of(id).get("two_handed", false)
	var removed: Array[Dictionary] = []
	if equipment.has(slot):
		removed.append(equipment[slot])
	if two_handed and equipment.has("shield"):
		removed.append(equipment["shield"])
	if slot == "shield" and equipment.has("weapon") \
			and weapon_type_of(str(equipment["weapon"]["id"])).get("two_handed", false):
		return "Both hands are holding your weapon"
	if removed.size() > inventory.free_slots("equip") + 1:
		return "Equip tab is full"
	inventory.take_slot("equip", index)
	if two_handed:
		equipment.erase("shield")
	equipment[slot] = item
	for old: Dictionary in removed:
		inventory.add(old)
	clamp_vitals()
	return ""


func unequip(slot: String) -> bool:
	if not equipment.has(slot) or not inventory.add(equipment[slot]):
		return false
	equipment.erase(slot)
	clamp_vitals()
	return true


static func weapon_type_of(id: String) -> Dictionary:
	return DB.weapon_types.get(DB.item(id).get("weapon_type", "fist"), DB.weapon_types["fist"])


func weapon_type() -> Dictionary:
	return weapon_type_of(str(equipment["weapon"]["id"])) if equipment.has("weapon") else DB.weapon_types["fist"]


# --- Derived stats --------------------------------------------------------------------

func derived() -> Dictionary:
	var total: Dictionary = {
		"wa": 0.0, "ma": 0.0, "def": 0.0, "mdef": 0.0, "acc": 0.0, "avd": 0.0, "speed": 0.0, "jump": 0.0,
		"hp": 0.0, "mp": 0.0, "crit_rate": 5.0, "crit_damage": 50.0, "mastery": 50.0, "hp_pct": 0.0,
		"mp_pct": 0.0, "def_pct": 0.0, "hp_regen": 0.0, "mp_regen": 0.0, "barrier": 0.0, "attack_speed": 0.0,
		"final_attack": 0.0, "coin_find": 0.0, "edge_power": 0.0, "parry_heal": 0.0, "pet_damage": 0.0,
		"pillar_power": 0.0, "shatter_power": 0.0, "far_power": 0.0, "shadow_power": 0.0, "back_power": 0.0,
		"gauge_bonus": 0.0,
		"gauge_keep": 0.0, "dive_power": 0.0, "charge_speed": 0.0, "relight": 0.0, "refreeze": 0.0, "shield_size": 0.0,
		"pet_speed": 0.0, "aim_speed": 0.0, "moon_luck": 0.0, "ambush_kill": 0.0,
	}
	for stat: String in STATS:
		total[stat] = float(stats[stat])
	for slot: String in equipment:
		_add(total, ItemFactory.total_stats(equipment[slot]))
	for id: String in set_counts():
		for step: String in DB.sets[id]["bonus"]:
			if int(set_counts()[id]) >= int(step):
				_add(total, DB.sets[id]["bonus"][step])
	var held: String = str(DB.item(str(equipment["weapon"]["id"])).get("weapon_type", "fist")) if equipment.has("weapon") else "fist"
	for id: String in skills:
		var skill: Dictionary = DB.skills[id]
		if skill["type"] == "passive" and (not skill.has("weapon") or held in skill["weapon"]):
			_add(total, scaled_stats(skill, skill_level(id)))
	for id: String in buffs:
		_add(total, buffs[id]["stats"])

	var def: Dictionary = class_def()
	var weapon: Dictionary = weapon_type()
	var magic: bool = weapon.get("magic", false)
	total["max_hp"] = floori((_base_vital("hp") + total["str"] + total["hp"]) * (1.0 + total["hp_pct"] / 100.0))
	total["max_mp"] = floori((_base_vital("mp") + total["int"] + total["mp"]) * (1.0 + total["mp_pct"] / 100.0))
	total["def"] = floorf((total["def"] + total["str"] * 0.1 + level * 0.5) * (1.0 + total["def_pct"] / 100.0))
	total["mdef"] = floorf(total["mdef"] + total["int"] * 0.2 + level * 0.5)
	total["acc"] = floorf(total["acc"] + 10.0 + level * 2.0 + total["dex"] * 0.8 + total["luk"] * 0.4)
	total["avd"] = floorf(total["avd"] + total["dex"] * 0.3 + total["luk"] * 0.5)
	var attack: float = maxf(total["ma"] if magic else total["wa"], 5.0)
	# The weapon decides which stats drive damage, so every weapon works for every job that may hold it.
	var main: String = str(weapon.get("main", def["main"]))
	var secondary: String = str(weapon.get("secondary", def["secondary"]))
	var span: Vector2 = Formulas.damage_range(total[main], total[secondary], float(weapon["mult"]), attack,
		total["mastery"] / 100.0)
	total["dmg_min"] = span.x
	total["dmg_max"] = span.y
	total["walk"] = clampf(140.0 * (1.0 + total["speed"] / 100.0), 60.0, 200.0)
	total["jump_velocity"] = clampf(520.0 * (1.0 + total["jump"] / 100.0), 520.0, 640.0)
	total["attack_delay"] = float(weapon["delay"]) * (1.0 - clampf(total["attack_speed"], 0.0, 40.0) / 100.0)
	return total


## Pieces worn from each gear set: {set id: count}.
func set_counts() -> Dictionary:
	var counts: Dictionary = {}
	for slot: String in equipment:
		var id: String = str(DB.item(str(equipment[slot]["id"])).get("set", ""))
		if id != "":
			counts[id] = int(counts.get(id, 0)) + 1
	return counts


## The gear set made for this hero's job line, or "" before the second job.
func class_set() -> String:
	var chain: Array[String] = class_chain()
	for id: String in DB.sets:
		if str(DB.sets[id].get("job", "-")) in chain:
			return id
	return ""


static func scaled_stats(skill: Dictionary, skill_lvl: int) -> Dictionary:
	var result: Dictionary = {}
	var source: Dictionary = skill.get("stats", {})
	for key: String in source:
		result[key] = Scaling.value(source[key], skill_lvl)
	return result


static func _add(total: Dictionary, extra: Dictionary) -> void:
	for key: String in extra:
		total[key] = float(total.get(key, 0.0)) + float(extra[key])


## Class base plus per-level gains, walking the advancement chain so tiers 2-4 work without new code.
func _base_vital(kind: String) -> float:
	var total: float = 0.0
	var top: int = level
	for id: String in class_chain():
		var def: Dictionary = DB.classes[id]
		var start: int = int(def["level"])
		total += float(def["base_" + kind]) + float(def["gain_" + kind]) * (top - start)
		top = start
	return total


func full_heal() -> void:
	var total: Dictionary = derived()
	hp = int(total["max_hp"])
	mp = int(total["max_mp"])


func clamp_vitals() -> void:
	var total: Dictionary = derived()
	hp = clampi(hp, 0, int(total["max_hp"]))
	mp = clampi(mp, 0, int(total["max_mp"]))


## Towns the hero has visited, for the wagon service.
func remember_town(id: String) -> void:
	var towns: Array = flags.get("towns", ["hearthwick"])
	if not (id in towns):
		towns.append(id)
	flags["towns"] = towns


# --- Death -----------------------------------------------------------------------------

## Applies the difficulty's death penalty. Returns {exp, item, charm}.
func apply_death(rules: DifficultyRules, rng: RandomNumberGenerator) -> Dictionary:
	var report: Dictionary = {"exp": 0, "item": "", "charm": false}
	buffs.clear()
	if rules.death_exp_loss <= 0.0 and not rules.death_drops_item:
		return report
	if inventory.remove("respawn_charm"):
		report["charm"] = true
		return report
	var lost: int = mini(exp_points, floori(exp_needed() * rules.death_exp_loss))
	exp_points -= lost
	report["exp"] = lost
	if rules.death_drops_item:
		var filled: Array[int] = []
		for i: int in inventory.slots("equip").size():
			if not (inventory.slots("equip")[i] as Dictionary).is_empty():
				filled.append(i)
		if not filled.is_empty():
			var gone: Dictionary = inventory.take_slot("equip", filled[rng.randi_range(0, filled.size() - 1)])
			report["gone"] = gone
			report["item"] = ItemFactory.display_name(gone)
	return report


# --- Serialisation ------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"name": name, "difficulty": difficulty, "permadeath": permadeath, "look": look.duplicate(),
		"level": level, "exp": exp_points, "class": class_id, "stats": stats.duplicate(), "ap": ap,
		"sp": sp.duplicate(), "hp": hp, "mp": mp, "coins": coins, "inventory": inventory.to_dict(),
		"equipment": equipment.duplicate(true), "costume": costume.duplicate(), "wardrobe": wardrobe.duplicate(), "skills": skills.duplicate(),
		"skill_keys": skill_keys.duplicate(), "item_keys": item_keys.duplicate(),
		"quests": quests.duplicate(true), "flags": flags.duplicate(true), "map": town_id if DungeonMaps.is_dungeon(map_id) else map_id, "town": town_id,
		"playtime": playtime, "born": born,
	}


static func from_dict(data: Dictionary) -> CharacterData:
	var hero: CharacterData = CharacterData.new()
	hero.name = str(data.get("name", "Hero"))
	hero.difficulty = str(data.get("difficulty", "relaxed"))
	hero.permadeath = bool(data.get("permadeath", false))
	hero.look.merge(data.get("look", {}), true)
	hero.level = clampi(int(data.get("level", 1)), 1, DB.level_cap())
	hero.exp_points = maxi(0, int(data.get("exp", 0)))
	var saved_class: String = str(data.get("class", "novice"))
	hero.class_id = saved_class if DB.classes.has(saved_class) else "novice"
	for stat: String in STATS:
		hero.stats[stat] = int((data.get("stats", {}) as Dictionary).get(stat, 4))
	hero.ap = int(data.get("ap", 0))
	hero.sp.merge(data.get("sp", {}), true)
	hero.coins = int(data.get("coins", 0))
	hero.inventory.from_dict(data.get("inventory", {}))
	var worn: Dictionary = data.get("equipment", {})
	for slot: String in worn:
		if slot in EQUIP_SLOTS and DB.items.has(worn[slot].get("id", "")):
			hero.equipment[slot] = worn[slot]
	var known: Dictionary = data.get("skills", {})
	for id: String in known:
		var points: int = int(known[id])
		if DB.skills.has(id):
			hero.skills[id] = mini(points, int(DB.skills[id]["maxLevel"]))
			points -= hero.skills[id]
		elif not RETIRED.has(id):
			continue
		if points > 0:
			var pool: String = str(int(DB.skills[id]["tier"] if DB.skills.has(id) else RETIRED[id]))
			hero.sp[pool] = int(hero.sp.get(pool, 0)) + points
	var saved_skill_keys: Array = data.get("skill_keys", [])
	for i: int in mini(SKILL_SLOTS, saved_skill_keys.size()):
		var key: String = str(saved_skill_keys[i])
		hero.skill_keys[i] = key if hero.skills.has(key) and DB.skills[key]["type"] != "passive" else ""
	var saved_item_keys: Array = data.get("item_keys", [])
	for i: int in mini(ITEM_SLOTS, saved_item_keys.size()):
		hero.item_keys[i] = saved_item_keys[i] if DB.items.has(saved_item_keys[i]) else ""
	hero.quests = data.get("quests", {})
	hero.flags = data.get("flags", {})
	Costumes.restore(hero, data.get("costume"), data.get("wardrobe"))
	var saved_map: String = str(data.get("map", ""))
	hero.map_id = saved_map if DB.maps.has(saved_map) else "hearthwick"
	var saved_town: String = str(data.get("town", ""))
	hero.town_id = saved_town if DB.maps.has(saved_town) else "hearthwick"
	hero.playtime = float(data.get("playtime", 0.0))
	hero.born = str(data.get("born", ""))
	hero.hp = int(data.get("hp", 1))
	hero.mp = int(data.get("mp", 0))
	hero.clamp_vitals()
	hero.hp = maxi(1, hero.hp)
	return hero
