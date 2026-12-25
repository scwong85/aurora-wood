extends Node
## Loads every JSON file under res://data once. Adding a monster, item, skill,
## quest or map is a data change only.

var classes: Dictionary = {}
var skills: Dictionary = {}
var monsters: Dictionary = {}
var items: Dictionary = {}
var weapon_types: Dictionary = {}
var drops: Dictionary = {}
var sets: Dictionary = {}
## Skill id (or "weapon:<type>") -> how it looks and sounds. See docs/architecture.md.
var effects: Dictionary = {}
var quests: Dictionary = {}
var npcs: Dictionary = {}
var shops: Dictionary = {}
var maps: Dictionary = {}
var exp_table: Dictionary = {}
var statuses: Dictionary = {}
var recipes: Dictionary = {}
var dungeons: Dictionary = {}
var net: Dictionary = {}
var deeds: Dictionary = {}
var costumes: Dictionary = {}
var input_defaults: Dictionary = {}


func _init() -> void:
	reload()


func reload() -> void:
	classes = read_json("res://data/classes.json")
	monsters = read_json("res://data/monsters.json")
	weapon_types = read_json("res://data/weapon_types.json")
	drops = read_json("res://data/drops.json")
	sets = read_json("res://data/sets.json")
	quests = read_json("res://data/quests.json")
	npcs = read_json("res://data/npcs.json")
	shops = read_json("res://data/shops.json")
	exp_table = read_json("res://data/exp_table.json")
	recipes = read_json("res://data/recipes.json")
	deeds = read_json("res://data/deeds.json")
	costumes = read_json("res://data/costumes.json")
	dungeons = read_json("res://data/dungeons.json")
	net = read_json("res://data/net.json")
	statuses = read_json("res://data/statuses.json")
	input_defaults = read_json("res://data/input_defaults.json")
	skills = _read_dir("res://data/skills")
	items = _read_dir("res://data/items")
	effects = _read_dir("res://data/effects")
	maps.clear()
	for file: String in _json_files("res://data/maps"):
		var map: Dictionary = read_json("res://data/maps/" + file)
		maps[str(map["id"])] = map
	for id: String in sets:
		for piece: String in sets[id]["pieces"]:
			items[piece]["set"] = id
	for table: Dictionary in [weapon_types, classes, monsters, items, skills, quests, npcs]:
		for key: String in table:
			table[key]["id"] = key


static func read_json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("Invalid or missing JSON: " + path)
	return {}


func _read_dir(dir: String) -> Dictionary:
	var merged: Dictionary = {}
	for file: String in _json_files(dir):
		merged.merge(read_json(dir + "/" + file))
	return merged


func _json_files(dir: String) -> Array[String]:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			files.append(file)
	files.sort()
	return files


func item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return str(item(id).get("name", id))


func skills_for(class_id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in skills:
		if skills[id]["class"] == class_id:
			list.append(skills[id])
	return list


func level_cap() -> int:
	return int(exp_table.get("level_cap", 30))
