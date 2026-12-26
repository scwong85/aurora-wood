class_name GearCompare
extends RefCounted
## What would change if the hero put a piece of gear on in place of what is worn.


## {} for things that are not worn, or are worn already. Otherwise "instead" (what comes off), "stats" (what it gave),
## "sets" (pieces of each set, before and after) and "blocked".
static func with_worn(item: Dictionary) -> Dictionary:
	if Game.hero == null or item.is_empty() or DB.item(str(item["id"])).get("tab", "") != "equip":
		return {}
	var worn: Dictionary = Game.hero.equipment
	if worn.values().any(func(other: Dictionary) -> bool: return is_same(other, item)):
		return {}
	var id: String = str(item["id"])
	var slot: String = str(DB.item(id)["slot"])
	var both_hands: bool = worn.has("weapon") and CharacterData.weapon_type_of(str(worn["weapon"]["id"])).get("two_handed", false)
	var off: Array = []
	if slot == "ring":
		# The same choice as CharacterData.equip_from makes: a free finger first.
		if worn.has("ring1") and worn.has("ring2"):
			off.append(worn["ring1"])
	elif worn.has(slot):
		off.append(worn[slot])
	if slot == "weapon" and CharacterData.weapon_type_of(id).get("two_handed", false) and worn.has("shield"):
		off.append(worn["shield"])
	var stats: Dictionary = {}
	var sets: Dictionary = {}
	var counts: Dictionary = Game.hero.set_counts()
	for old: Dictionary in off:
		var gave: Dictionary = ItemFactory.total_stats(old)
		for key: String in gave:
			stats[key] = int(stats.get(key, 0)) + int(gave[key])
		_count(sets, old, -1)
	_count(sets, item, 1)
	for gear: String in sets.keys():
		var now: int = int(counts.get(gear, 0))
		if sets[gear] == 0:
			sets.erase(gear)
		else:
			sets[gear] = [now, now + int(sets[gear])]
	return {"instead": off.map(func(old: Dictionary) -> String: return ItemFactory.display_name(old)), "stats": stats, "sets": sets,
		"blocked": slot == "shield" and both_hands}


static func _count(sets: Dictionary, item: Dictionary, step: int) -> void:
	var gear: String = str(DB.item(str(item["id"])).get("set", ""))
	if gear != "":
		sets[gear] = int(sets.get(gear, 0)) + step


## One line for each stat, with the change behind it. What would be lost altogether is listed too.
static func stat_lines(item: Dictionary, change: Dictionary, rich: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	var stats: Dictionary = ItemFactory.total_stats(item)
	var old: Dictionary = change.get("stats", {})
	for key: String in stats.keys() + old.keys().filter(func(key: String) -> bool: return not stats.has(key)):
		var amount: int = int(stats.get(key, 0))
		var step: int = amount - int(old.get(key, 0))
		if amount == 0 and step == 0:
			continue
		var text: String = "%s: %+d" % [ItemFactory.STAT_NAMES.get(key, key), amount] if amount != 0 else "%s: none" % ItemFactory.STAT_NAMES.get(key, key)
		var added: int = int(item.get("bonus", {}).get(key, 0))
		if added != 0:  # what it had before, and what scrolls and crafting put on top
			text += " (%d %s)" % [amount - added, _painted("%+d" % added, UiTheme.ADDED, rich)]
		lines.append(text if change.is_empty() or step == 0 else text + " " + tinted("(%+d)" % step, step > 0, rich))
	return lines


## What it is compared with, and what happens to sets.
static func notes(change: Dictionary, rich: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	if change.is_empty():
		return lines
	var instead: Array = change["instead"]
	if change["blocked"]:
		lines.append(tinted("Your weapon needs both hands", false, rich))
	else:
		lines.append("Compared with %s, which you wear" % " and ".join(instead) if not instead.is_empty() else "You wear nothing there")
	for gear: String in change["sets"]:
		var pieces: Array = change["sets"][gear]
		lines.append(tinted("%s: %d to %d pieces" % [DB.sets[gear]["name"], pieces[0], pieces[1]], pieces[1] > pieces[0], rich))
	return lines


static func tinted(text: String, better: bool, rich: bool) -> String:
	return _painted(text, UiTheme.good() if better else UiTheme.bad(), rich)


static func _painted(text: String, color: Color, rich: bool) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text] if rich else text
