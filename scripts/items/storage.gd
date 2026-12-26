class_name Storage
extends RefCounted
## The trunk every hero of one difficulty shares. It lives in its own file next to the saves.
## Difficulties do not mix, because their rules differ, and test heroes keep a trunk of their own.
## The side that receives something is always written first, so a crash in between can never lose an item.

const SLOTS: int = 48
const VERSION: int = 1

var group: String = "relaxed"
var slots: Array = []
var coins: int = 0


static func group_for(hero: CharacterData) -> String:
	return "test" if TestBench.active(hero) else hero.difficulty


static func path_for(group_id: String) -> String:
	return "%s/storage_%s.json" % [SaveManager.root, group_id]


static func open(group_id: String) -> Storage:
	var trunk: Storage = Storage.new()
	trunk.group = group_id
	for i: int in SLOTS:
		trunk.slots.append({})
	var path: String = path_for(group_id)
	for file: String in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			var parser: JSON = JSON.new()
			if parser.parse(FileAccess.get_file_as_string(file)) == OK and parser.data is Dictionary and trunk._read(parser.data):
				return trunk
	return trunk


func _read(doc: Dictionary) -> bool:
	if not _valid(doc):
		return false
	coins = int(doc.get("coins", 0))
	for i: int in mini(SLOTS, (doc["slots"] as Array).size()):
		var item: Dictionary = doc["slots"][i]
		slots[i] = item if DB.items.has(item.get("id", "")) else {}
	return true


## False when the trunk on disk cannot be read, for example because a newer version wrote it.
static func readable(group_id: String) -> bool:
	var path: String = path_for(group_id)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		return true
	for file: String in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			var parser: JSON = JSON.new()
			if parser.parse(FileAccess.get_file_as_string(file)) == OK and parser.data is Dictionary and _valid(parser.data):
				return true
	return false


static func _valid(doc: Dictionary) -> bool:
	return doc.get("game", "") == "aurora_wood" and doc.get("slots") is Array and int(doc.get("version", 0)) == VERSION


func save() -> bool:
	return SaveManager.write_safely(path_for(group), JSON.stringify(
		{"game": "aurora_wood", "version": VERSION, "saved": Time.get_unix_time_from_system(), "coins": coins, "slots": slots}, "\t"))


func used() -> int:
	return SLOTS - slots.count({})


func sort() -> String:
	var before: Array = slots
	slots = BagSorter.sorted(slots, "type")
	if not save():
		slots = before
		return "Could not write the trunk"
	return ""


## Moves a whole bag slot into the trunk. Returns "" or the reason it stayed.
func put(hero: CharacterData, tab: String, index: int) -> String:
	var item: Dictionary = hero.inventory.slots(tab)[index]
	if item.is_empty():
		return "Nothing there"
	if tab == "quest":
		return "Quest items stay with you"
	var before: Array = slots.duplicate(true)
	if not Inventory.place(slots, item):
		return "The trunk is full"
	if not save():
		slots = before
		return "Could not write the trunk"
	hero.inventory.take_slot(tab, index)
	Game.save()
	return ""


## Moves a whole trunk slot into the bag.
func take(hero: CharacterData, index: int) -> String:
	var item: Dictionary = slots[index]
	if item.is_empty():
		return "Nothing there"
	var before: Dictionary = hero.inventory.to_dict()
	if not hero.inventory.add(item):
		return "Your bag is full"
	Game.save()
	slots[index] = {}
	if not save():
		slots[index] = item
		hero.inventory.tabs = before
		Game.save()
		return "Could not write the trunk"
	return ""


## A positive amount goes into the trunk, a negative one comes out. Moves what there is.
func move_coins(hero: CharacterData, amount: int) -> int:
	var moved: int = clampi(amount, -coins, hero.coins)
	if moved == 0:
		return 0
	coins += moved
	if moved > 0:
		if not save():
			coins -= moved
			return 0
		hero.coins -= moved
		Game.save()
	else:
		hero.coins -= moved
		Game.save()
		if not save():
			hero.coins += moved
			coins -= moved
			Game.save()
			return 0
	return moved
