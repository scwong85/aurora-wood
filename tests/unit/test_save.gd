extends GutTest


func before_all() -> void:
	SaveManager.root = "user://test_saves"


func after_each() -> void:
	for slot: int in SaveManager.SLOTS:
		SaveManager.delete(slot)


func after_all() -> void:
	SaveManager.root = "user://saves"


func _hero(mode: String = "classic") -> CharacterData:
	var hero: CharacterData = CharacterData.create("Mira", mode, {"hair": 2})
	hero.gain_exp(30000)
	hero.advance_job("shade")
	hero.learn("triple_throw")
	hero.inventory.add_id("iron_claw")
	hero.quests["first_steps"] = {"state": "active", "progress": [0]}
	return hero


func test_round_trip() -> void:
	var hero: CharacterData = _hero()
	assert_true(SaveManager.save(1, hero))
	var loaded: CharacterData = SaveManager.load_slot(1)
	# Compare through JSON because numbers come back as floats.
	assert_eq(JSON.parse_string(JSON.stringify(loaded.to_dict())), JSON.parse_string(JSON.stringify(hero.to_dict())))


func test_corrupt_save_falls_back_to_backup() -> void:
	SaveManager.save(0, _hero())
	SaveManager.save(0, _hero())
	FileAccess.open(SaveManager.slot_path(0), FileAccess.WRITE).store_string("{broken")
	assert_eq(SaveManager.load_slot(0).name, "Mira")


func test_migration_from_v1() -> void:
	var old: Dictionary = {"game": "aurora_wood", "version": 1, "character": {
		"name": "Old", "level": 12, "class": "vanguard", "sp": 5, "gold": 321}}
	var doc: Dictionary = SaveManager.decode(JSON.stringify(old))
	assert_eq(int(doc["version"]), SaveManager.VERSION)
	var hero: CharacterData = CharacterData.from_dict(doc["character"])
	assert_eq(hero.coins, 321)
	assert_eq(int(hero.sp["1"]), 5)
	assert_eq(int(hero.sp["0"]), 0)


func test_rejects_foreign_and_future_files() -> void:
	assert_eq(SaveManager.decode("not json"), {})
	assert_eq(SaveManager.decode('{"hello": 1}'), {})
	assert_eq(SaveManager.decode('{"game":"aurora_wood","version":99,"character":{}}'), {})
	assert_false(SaveManager.import_text(0, "[]"))
	assert_false(SaveManager.exists(0))


func test_unknown_ids_are_dropped() -> void:
	var data: Dictionary = _hero().to_dict()
	data["inventory"]["use"][3] = {"id": "deleted_item", "qty": 2}
	data["equipment"]["hat"] = {"id": "deleted_hat"}
	data["skills"]["deleted_skill"] = 4
	data["map"] = "deleted_map"
	var hero: CharacterData = CharacterData.from_dict(data)
	assert_eq(hero.inventory.slots("use")[3], {})
	assert_false(hero.equipment.has("hat"))
	assert_eq(hero.map_id, "hearthwick")
	assert_not_null(hero.derived())


func test_hardcore_slot_is_found() -> void:
	SaveManager.save(0, _hero("relaxed"))
	assert_eq(SaveManager.hardcore_slot(), -1)
	SaveManager.save(2, _hero("hardcore"))
	assert_eq(SaveManager.hardcore_slot(), 2)
