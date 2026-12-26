class_name TestBench
extends RefCounted
## Shortcuts for heroes made as test heroes: any level, any class, points and gear included.

const NEEDED: Array[String] = ["ascend", "release", "formation", "stance", "guard", "order"]
const FLAG: String = "test_hero"
const NO_FAINT: String = "no_faint"
const BOTTLES: int = 50
const DEPTH: int = 50  # endless depths open to test heroes from the start


static func active(hero: CharacterData) -> bool:
	return hero != null and bool(hero.flags.get(FLAG, false))


static func minimum_level(class_id: String) -> int:
	return maxi(1, int(DB.classes[class_id]["level"]))


## Replays the hero's career from level 1, so points and vitals match a hero who really got there.
## Coins, bag, quests and flags stay.
static func rebuild(hero: CharacterData, class_id: String, level: int, spend: bool, gear: bool) -> void:
	hero.buffs.clear()
	hero.class_id = "novice"
	hero.level = 1
	hero.exp_points = 0
	for stat: String in CharacterData.STATS:
		hero.stats[stat] = 4
	hero.ap = 9
	hero.sp = {"0": 0, "1": 0}
	hero.skills.clear()
	hero.skill_keys.fill("")
	var path: Array[String] = path_to(class_id)
	_advance(hero, path)
	while hero.level < clampi(level, minimum_level(class_id), DB.level_cap()):
		hero.gain_exp(hero.exp_needed() - hero.exp_points)
		_advance(hero, path)
	if spend:
		hero.auto_assign()
		spend_skill_points(hero)
		_free_keys(hero)
	if gear:
		dress(hero)
	else:
		_drop_unusable(hero)
	if hero.level >= 60 and hero.inventory.count(Player.MOUNT_ITEM) == 0:
		hero.inventory.add_id(Player.MOUNT_ITEM)
	if hero.level >= 98 and hero.inventory.count(Player.SEA_MOUNT_ITEM) == 0:
		hero.inventory.add_id(Player.SEA_MOUNT_ITEM)
	hero.full_heal()


static func path_to(class_id: String) -> Array[String]:
	var path: Array[String] = []
	while class_id != "novice":
		path.push_front(class_id)
		class_id = str(DB.classes[class_id]["from"])
	return path


static func _advance(hero: CharacterData, path: Array[String]) -> void:
	if not path.is_empty() and hero.advance_job(path[0]):
		path.pop_front()


## Spreads skill points evenly over each tree, newest job first so its skills get the hotbar.
static func spend_skill_points(hero: CharacterData) -> void:
	for owner_id: String in hero.class_chain():
		var learned: bool = true
		while learned:
			learned = false
			for skill: Dictionary in DB.skills_for(owner_id):
				learned = hero.learn(str(skill["id"])) or learned


## A line cannot play without its stance, wings or guard. They take the keys of main attacks that a later job replaced.
static func _free_keys(hero: CharacterData) -> void:
	var needed: Array = hero.skills.keys().filter(func(id: String) -> bool:
		return not (id in hero.skill_keys) and (DB.skills[id]["type"] in NEEDED or DB.skills[id].get("kind", "") in NEEDED))
	for i: int in hero.skill_keys.size():
		var skill: Dictionary = DB.skills.get(hero.skill_keys[i], {})
		var old: bool = skill.get("type", "") == "active" and skill["class"] != hero.class_id and Scaling.value(skill.get("cooldown"), 1) <= 0.0
		if old and not needed.is_empty():
			hero.skill_keys[i] = needed.pop_front()


## The set of the hero's job line, as far as the level allows it.
static func wear_class_set(hero: CharacterData) -> void:
	for id: String in DB.sets.get(hero.class_set(), {}).get("pieces", []):
		if hero.equip_problem(id) == "":
			hero.equipment[str(DB.item(id)["slot"])] = ItemFactory.create(id)
	hero.full_heal()


## Puts on the best gear shops and common drops offer at this level. Boss gear is left to be earned.
static func dress(hero: CharacterData) -> void:
	hero.equipment.clear()
	var starter: String = str(hero.class_def().get("starter", "wooden_sword"))
	var held: String = str(DB.item(starter)["weapon_type"])
	for slot: String in ["weapon", "shield", "hat", "top", "bottom", "shoes", "gloves", "cape", "earring", "ring", "pendant"]:
		var fits: Array = DB.items.keys().filter(func(id: String) -> bool:
			var def: Dictionary = DB.item(id)
			return def.get("slot", "") == slot and def["rarity"] != "unique" and hero.equip_problem(id) == "" \
				and (slot != "weapon" or def["weapon_type"] == held))
		if fits.is_empty() or (slot == "shield" and hero.weapon_type().get("two_handed", false)):
			continue
		fits.sort_custom(func(a: String, b: String) -> bool: return int(DB.item(a)["level"]) > int(DB.item(b)["level"]))
		if slot == "ring":
			for i: int in mini(2, fits.size()):
				hero.equipment["ring%d" % (i + 1)] = ItemFactory.create(fits[i])
		else:
			hero.equipment[slot] = ItemFactory.create(fits[0])


static func _drop_unusable(hero: CharacterData) -> void:
	for slot: String in hero.equipment.keys():
		if hero.equip_problem(str(hero.equipment[slot]["id"])) != "" and not hero.unequip(slot):
			hero.equipment.erase(slot)


static func add_levels(hero: CharacterData, amount: int) -> int:
	var gained: int = 0
	while gained < amount and hero.level < DB.level_cap():
		gained += hero.gain_exp(hero.exp_needed() - hero.exp_points)
	return gained


static func supply(hero: CharacterData) -> void:
	hero.coins += 1000000
	for i: int in 2:
		var id: String = (["sunfruit_juice", "moonmilk"] if hero.level >= 60 else ["golden_potion", "violet_potion"])[i]
		hero.inventory.add_id(id, maxi(0, BOTTLES - hero.inventory.count(id)))
		hero.item_keys[i] = id


## Lets every defeated boss be fought again at once.
static func wake_bosses(hero: CharacterData) -> void:
	for id: String in DB.monsters:
		if DB.monsters[id].has("boss"):
			hero.flags.erase("boss_" + id)
