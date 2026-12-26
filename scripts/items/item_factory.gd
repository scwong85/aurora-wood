class_name ItemFactory
extends RefCounted
## Item instances are plain dictionaries so they serialise directly into saves.
## Stackable: {id, qty}. Equipment also has {slots, ups, bonus}.

const RARITY_COLORS: Dictionary = {
	"common": Color("f4ead2"), "uncommon": Color("7cc4ff"),
	"rare": Color("c99bff"), "unique": Color("ffd257"),
}
const SAFE_COLORS: Dictionary = {
	"common": Color("f4ead2"), "uncommon": Color("56b4e9"),
	"rare": Color("e69f00"), "unique": Color("f0e442"),
}
const STAT_NAMES: Dictionary = {
	"str": "STR", "dex": "DEX", "int": "INT", "luk": "LUK", "wa": "Weapon Attack",
	"ma": "Magic Attack", "def": "Defense", "mdef": "Magic Defense", "acc": "Accuracy",
	"avd": "Avoid", "speed": "Speed", "jump": "Jump", "hp": "Max HP", "mp": "Max MP",
	"crit_rate": "Crit Rate", "crit_damage": "Crit Damage", "hp_pct": "Max HP %", "mp_pct": "Max MP %",
	"def_pct": "Defense %", "attack_speed": "Attack Speed %", "final_attack": "Extra Hit %", "mastery": "Mastery %",
	"gauge_keep": "Edge left after a finisher", "dive_power": "% dive damage for each step of height",
	"charge_speed": "% charging speed", "relight": "% chance that Detonate leaves the fire burning",
	"refreeze": "Chill left after a shatter", "shield_size": "% size of the shield of Light", "pet_speed": "% pet attack speed",
	"aim_speed": "% aiming and reloading speed", "moon_luck": "% chance of a second Moon from a caught star",
	"ambush_kill": "seconds hidden after a kill from behind", "wind_luck": "% chance that a slash keeps its Wind",
	"feather_luck": "% chance that a winged shot keeps its feather",
}


static func create(id: String, qty: int = 1) -> Dictionary:
	var def: Dictionary = DB.item(id)
	var item: Dictionary = {"id": id, "qty": qty}
	if def.get("tab", "") == "equip":
		item["qty"] = 1
		item["slots"] = int(def.get("upgrade_slots", 0))
		item["ups"] = 0
		item["bonus"] = {}
	return item


## Takes only what fits from an item that a friend's game describes. {} if it is nothing that can be given away.
static func tidy(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("id") is String or not DB.items.has(raw["id"]) or not _is_number(raw.get("qty")):
		return {}
	var id: String = raw["id"]
	if Inventory.tab_of(id) == "quest" or raw["qty"] < 1 or raw["qty"] > Inventory.stack_limit(id):
		return {}
	var item: Dictionary = create(id, int(raw["qty"]))
	if not item.has("bonus"):
		return item
	var most: int = int(DB.item(id).get("upgrade_slots", 0))
	item["ups"] = clampi(int(raw["ups"]), 0, most) if _is_number(raw.get("ups")) else 0
	item["slots"] = clampi(int(raw["slots"]), 0, most - item["ups"]) if _is_number(raw.get("slots")) else 0
	if _is_number(raw.get("roll")):
		item["roll"] = clampf(raw["roll"], 0.0, 1.0)
	if raw.get("bonus") is Dictionary:
		for stat: Variant in raw["bonus"]:
			if stat is String and STAT_NAMES.has(stat) and _is_number(raw["bonus"][stat]):
				item["bonus"][stat] = clampi(int(raw["bonus"][stat]), -9999, 9999)
	return item


static func _is_number(value: Variant) -> bool:
	return value is int or value is float and is_finite(value)


static func total_stats(item: Dictionary) -> Dictionary:
	var stats: Dictionary = (DB.item(str(item["id"])).get("stats", {}) as Dictionary).duplicate()
	var bonus: Dictionary = item.get("bonus", {})
	for key: String in bonus:
		stats[key] = float(stats.get(key, 0)) + float(bonus[key])
	return stats


static func display_name(item: Dictionary) -> String:
	var text: String = DB.item_name(str(item["id"]))
	var ups: int = int(item.get("ups", 0))
	if item.has("roll"):
		text = Crafting.quality(item) + " " + text
	return text if ups == 0 else "%s (+%d)" % [text, ups]


static func rarity_color(id: String) -> Color:
	return (SAFE_COLORS if Settings.get_value("safe_colors") else RARITY_COLORS).get(DB.item(id).get("rarity", "common"), Color.WHITE)


static func sell_price(id: String) -> int:
	return floori(float(DB.item(id).get("price", 0)) * 0.3)


## With `compare` it also says what changes against the gear worn now, in colour if `rich`.
static func describe(item: Dictionary, compare: bool = false, rich: bool = false) -> String:
	var def: Dictionary = DB.item(str(item["id"]))
	var lines: PackedStringArray = []
	if def.has("desc"):
		lines.append(str(def["desc"]))
	if def.get("tab", "") == "equip":
		var change: Dictionary = GearCompare.with_worn(item) if compare else {}
		lines.append_array(GearCompare.notes(change, rich))
		lines.append_array(GearCompare.stat_lines(item, change, rich))
		lines.append(describe_upgrades(item, rich))
	if def.has("set"):
		lines.append(describe_set(str(def["set"])))
	lines.append("Sells for %d coins" % sell_price(str(item["id"])) if def.get("price", 0) else "Cannot be sold")
	return "\n".join(lines)


## What scrolls and crafting added to a piece, "Weapon Attack +6, STR +1". Empty if nothing.
static func describe_added(item: Dictionary) -> String:
	var parts: PackedStringArray = []
	for key: String in item.get("bonus", {}):
		if int(item["bonus"][key]) != 0:
			parts.append("%s %+d" % [STAT_NAMES.get(key, key), int(item["bonus"][key])])
	return ", ".join(parts)


## How the scrolls on a piece of gear went: "Upgrades: 2 worked, 1 failed, 4 left".
static func describe_upgrades(item: Dictionary, rich: bool = false) -> String:
	var left: int = int(item.get("slots", 0))
	var worked: int = int(item.get("ups", 0))
	var failed: int = maxi(0, int(DB.item(str(item["id"])).get("upgrade_slots", 0)) - left - worked)
	var parts: PackedStringArray = []
	if worked > 0:
		parts.append(GearCompare.tinted("%d worked" % worked, true, rich))
	if failed > 0:
		parts.append(GearCompare.tinted("%d failed" % failed, false, rich))
	parts.append("%d left" % left if left > 0 or not parts.is_empty() else "none possible")
	return "Upgrades: " + ", ".join(parts)


## Name, worn pieces and each step's bonus of a gear set. Reached steps are ticked.
static func describe_set(id: String) -> String:
	var gear: Dictionary = DB.sets[id]
	var worn: int = 0 if Game.hero == null else int(Game.hero.set_counts().get(id, 0))
	var lines: PackedStringArray = ["%s  %d/%d" % [gear["name"], worn, (gear["pieces"] as Array).size()]]
	for step: String in gear["bonus"]:
		var parts: PackedStringArray = []
		for key: String in gear["bonus"][step]:
			var label: String = STAT_NAMES.get(key, key)
			var amount: int = int(gear["bonus"][step][key])
			# What only a class set gives reads as a sentence, "+50% charging speed".
			var phrase: bool = key in CharacterData.PERKS
			parts.append(("%+d%s%s" % [amount, "" if label.begins_with("%") else " ", label]) if phrase else "%s %+d" % [label, amount])
		lines.append("  %s pieces%s: %s" % [step, " (on)" if worn >= int(step) else "", ", ".join(parts)])
	return "\n".join(lines)
