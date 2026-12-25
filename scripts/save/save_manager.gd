class_name SaveManager
extends RefCounted
## Versioned JSON saves in user:// (IndexedDB on web). Writes go to a temp file
## first, and the previous save is kept as a backup for corrupted files.

const VERSION: int = 2
const SLOTS: int = 12

static var root: String = "user://saves"


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [root, slot]


static func encode(hero: CharacterData) -> String:
	return JSON.stringify({"game": "aurora_wood", "version": VERSION, "saved": Time.get_unix_time_from_system(), "character": hero.to_dict()}, "\t")


## Returns the migrated save document, or {} when the text is not a valid save.
static func decode(text: String) -> Dictionary:
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		return {}
	var doc: Dictionary = parser.data
	if doc.get("game", "") != "aurora_wood" or not (doc.get("character") is Dictionary):
		return {}
	return migrate(doc)


## Upgrades old documents one version at a time. Saves from a newer build are refused.
static func migrate(doc: Dictionary) -> Dictionary:
	var version: int = int(doc.get("version", 1))
	if version > VERSION:
		return {}
	if version < 2:
		var hero: Dictionary = doc["character"]
		# v1 kept one skill-point number and called coins "gold".
		var tier: String = "0" if hero.get("class", "novice") == "novice" else "1"
		var pools: Dictionary = {"0": 0, "1": 0}
		pools[tier] = int(hero.get("sp", 0))
		hero["sp"] = pools
		hero["coins"] = int(hero.get("gold", 0))
		hero.erase("gold")
	doc["version"] = VERSION
	return doc


static func save(slot: int, hero: CharacterData) -> bool:
	return write_safely(slot_path(slot), encode(hero))


## Writes to a temp file first and keeps the previous file as a backup. Saves also go to the folder of the web version.
static func write_safely(path: String, text: String, share: bool = true) -> bool:
	DirAccess.make_dir_recursive_absolute(root)
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	if share and path.get_base_dir() == root:
		SaveFolder.send(path.get_file(), text)
	return true


static func load_slot(slot: int) -> CharacterData:
	for path: String in [slot_path(slot), slot_path(slot) + ".bak"]:
		if FileAccess.file_exists(path):
			var doc: Dictionary = decode(FileAccess.get_file_as_string(path))
			if not doc.is_empty():
				return CharacterData.from_dict(doc["character"])
	return null


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(slot_path(slot) + ".bak")


static func delete(slot: int) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(slot_path(slot) + suffix):
			DirAccess.remove_absolute(slot_path(slot) + suffix)
	SaveFolder.remove(slot_path(slot).get_file())


## Slot of an existing Hardcore hero, or -1. Hardcore allows a single hero.
static func hardcore_slot() -> int:
	for slot: int in SLOTS:
		var hero: CharacterData = load_slot(slot) if exists(slot) else null
		if hero != null and DifficultyRules.load_mode(hero.difficulty).single_slot:
			return slot
	return -1


static func import_text(slot: int, text: String) -> bool:
	var doc: Dictionary = decode(text)
	return not doc.is_empty() and save(slot, CharacterData.from_dict(doc["character"]))
