class_name BagSorter
extends RefCounted
## Puts a list of slots in order: stacks of the same thing become one, the best of its kind comes first, and the free
## slots go to the end.

const ORDERS: Array[String] = ["type", "level", "rarity", "name"]
const SLOTS: Array[String] = ["weapon", "shield", "hat", "top", "bottom", "shoes", "gloves", "cape", "earring", "ring", "pendant"]
const RARITIES: Array[String] = ["common", "uncommon", "rare", "unique"]
const USES: Array[String] = ["hp", "mp", "hp_pct", "buff", "cure"]


## Returns a new list and leaves the old one alone.
static func sorted(slots: Array, order: String) -> Array:
	var next: Array = []
	next.resize(slots.size())
	next.fill({})
	for item: Dictionary in slots:
		if not item.is_empty() and not Inventory.place(next, item):
			return slots  # cannot happen with sound stacks, and nothing may ever get lost
	var rows: Array = []
	for i: int in next.size():
		if not (next[i] as Dictionary).is_empty():
			rows.append([_key(next[i], order) + [i], next[i]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i: int in next.size():
		next[i] = rows[i][1] if i < rows.size() else {}
	return next


## What counts first stands first, and lower comes before higher.
static func _key(item: Dictionary, order: String) -> Array:
	var def: Dictionary = DB.item(str(item["id"]))
	var type: Array = [Inventory.TABS.find(str(def.get("tab", "misc"))), _group(def), str(def.get("weapon_type", ""))]
	var level: int = -int(def.get("level", 0))
	var rarity: int = -RARITIES.find(str(def.get("rarity", "common")))
	var rest: Array = [-int(def.get("price", 0)), str(def["name"]), -int(item.get("ups", 0)), -int(item["qty"])]
	match order:
		"level": return [level, rarity] + type + rest
		"rarity": return [rarity, level] + type + rest
		"name": return [str(def["name"])] + type + rest
	return type + [level, rarity] + rest


static func _group(def: Dictionary) -> int:
	if def.has("slot"):
		return SLOTS.find(str(def["slot"]))
	if def.has("scroll"):
		return 20
	if def.has("use"):
		for i: int in USES.size():
			if def["use"].has(USES[i]):
				return i
		return 10
	return 30
