class_name Crafting
extends RefCounted
## Making things from materials, and taking old gear apart. Recipes are in data/recipes.json. The result is always what
## the recipe says, but gear gets up to 20% on top of each stat, so making it again can be worth it.

const BEST_ROLL: float = 0.2
const RARITY: Dictionary = {"common": 0.5, "uncommon": 1.0, "rare": 1.5, "unique": 3.0}


static func problem(hero: CharacterData, id: String) -> String:
	var recipe: Dictionary = DB.recipes[id]
	for need: String in recipe["needs"]:
		if hero.inventory.count(need) < int(recipe["needs"][need]):
			return "Needs more " + DB.item_name(need)
	if hero.coins < int(recipe["coins"]):
		return "Needs %d coins" % int(recipe["coins"])
	if not hero.inventory.can_add(str(recipe["item"]), int(recipe.get("qty", 1))):
		return "Your bag is full"
	return ""


## Returns what was made, or {} if something is missing.
static func craft(hero: CharacterData, id: String, rng: RandomNumberGenerator) -> Dictionary:
	if problem(hero, id) != "":
		return {}
	var recipe: Dictionary = DB.recipes[id]
	var made: Dictionary = ItemFactory.create(str(recipe["item"]), int(recipe.get("qty", 1)))
	if DB.item(made["id"])["tab"] == "equip":
		roll(made, rng)
	hero.coins -= int(recipe["coins"])
	for need: String in recipe["needs"]:
		hero.inventory.remove(need, int(recipe["needs"][need]))
	hero.inventory.add(made)
	return made


static func roll(item: Dictionary, rng: RandomNumberGenerator) -> void:
	var stats: Dictionary = DB.item(str(item["id"])).get("stats", {})
	var sum: float = 0.0
	for stat: String in stats:
		var luck: float = rng.randf()
		sum += luck
		var extra: int = roundi(float(stats[stat]) * BEST_ROLL * luck)
		if extra > 0:
			item["bonus"][stat] = extra
	item["roll"] = snappedf(sum / maxf(1.0, stats.size()), 0.01)


static func quality(item: Dictionary) -> String:
	var luck: float = float(item.get("roll", -1.0))
	return "" if luck < 0.0 else "Crafted" if luck < 0.4 else "Fine" if luck < 0.65 else "Superb" if luck < 0.85 else "Flawless"


## What an item gives when it is taken apart: {id: amount}.
static func scrap(item: Dictionary) -> Dictionary:
	var def: Dictionary = DB.item(str(item["id"]))
	var level: int = int(def.get("level", 0))
	var got: Dictionary = {"dream_dust": maxi(1, roundi((1.0 + level / 12.0) * float(RARITY[def["rarity"]])))}
	if def["rarity"] == "unique" and level >= 60:
		got["dream_thread"] = 2 if level >= 100 else 1
	return got


static func salvage(hero: CharacterData, index: int) -> Dictionary:
	var item: Dictionary = hero.inventory.slots("equip")[index]
	if item.is_empty():
		return {}
	var got: Dictionary = scrap(item)
	for id: String in got:
		if not hero.inventory.can_add(id, int(got[id])):
			return {}
	hero.inventory.take_slot("equip", index)
	for id: String in got:
		hero.inventory.add_id(id, int(got[id]))
	return got


## Recipes of a kind that make sense for this hero, best first.
static func for_hero(hero: CharacterData, kind: String) -> Array[String]:
	var list: Array[String] = []
	for id: String in DB.recipes:
		var recipe: Dictionary = DB.recipes[id]
		if recipe["kind"] != kind:
			continue
		var def: Dictionary = DB.item(str(recipe["item"]))
		if def["tab"] == "equip" and (hero.equip_problem(str(recipe["item"])).begins_with("Only") or int(def["level"]) > hero.level + 10):
			continue
		list.append(id)
	list.sort_custom(func(a: String, b: String) -> bool:
		return int(DB.item(DB.recipes[a]["item"]).get("level", 0)) > int(DB.item(DB.recipes[b]["item"]).get("level", 0)))
	return list
