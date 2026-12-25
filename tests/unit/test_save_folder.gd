extends GutTest
## Bringing the saves of the browser and of a folder together, and saving all the time.

const HERE: String = "user://test_save_folder"


func before_each() -> void:
	SaveManager.root = HERE
	_clear()


func after_each() -> void:
	_clear()
	SaveManager.root = "user://saves"
	Game.hero = null
	Game.slot = -1


func _clear() -> void:
	if DirAccess.dir_exists_absolute(HERE):
		for file: String in DirAccess.get_files_at(HERE):
			DirAccess.remove_absolute(HERE + "/" + file)


func _text(hero_name: String, level: int, saved: float, born: String = "") -> String:
	var hero: CharacterData = CharacterData.create(hero_name, "relaxed")
	hero.level = level
	hero.born = born
	return JSON.stringify({"game": "aurora_wood", "version": SaveManager.VERSION, "saved": saved, "character": hero.to_dict()})


func test_a_cleared_browser_gets_everything_back() -> void:
	var theirs: Dictionary = {"slot_0.json": _text("Fern", 30, 5.0), "slot_11.json": _text("Wren", 7, 5.0), "storage_relaxed.json": '{"game":"aurora_wood","version":1,"coins":70,"slots":[]}'}
	var plan: Dictionary = SaveFolder.meet(theirs)
	assert_eq(plan["send"], {})
	assert_eq(SaveManager.load_slot(0).level, 30)
	assert_eq(SaveManager.load_slot(11).name, "Wren")
	assert_eq(Storage.open("relaxed").coins, 70)


func test_a_new_folder_gets_what_the_browser_has() -> void:
	SaveManager.save(2, CharacterData.create("Fern", "relaxed"))
	assert_eq(SaveFolder.meet({})["send"].keys(), ["slot_2.json"], "no backups or half files")


func test_the_newer_copy_of_a_hero_wins_and_the_older_is_kept() -> void:
	SaveManager.write_safely(SaveManager.slot_path(0), _text("Fern", 10, 100.0, "a"))
	var plan: Dictionary = SaveFolder.meet({"slot_0.json": _text("Fern", 12, 200.0, "a")})
	assert_eq(SaveManager.load_slot(0).level, 12)
	assert_eq(plan["send"].keys(), ["slot_0.before.json"])
	SaveManager.write_safely(SaveManager.slot_path(0), _text("Fern", 14, 300.0, "a"))
	plan = SaveFolder.meet({"slot_0.json": _text("Fern", 12, 200.0, "a")})
	assert_eq(SaveManager.load_slot(0).level, 14)
	assert_eq(JSON.parse_string(plan["send"]["slot_0.json"])["character"]["level"], 14.0)
	assert_eq(JSON.parse_string(plan["send"]["slot_0.before.json"])["character"]["level"], 12.0)


func test_two_heroes_in_one_slot_both_stay() -> void:
	SaveManager.write_safely(SaveManager.slot_path(0), _text("Fern", 10, 100.0, "a"))
	var plan: Dictionary = SaveFolder.meet({"slot_0.json": _text("Fern", 50, 900.0, "b"), "slot_1.json": _text("Alder", 5, 1.0)})
	assert_eq(SaveManager.load_slot(0).level, 10)
	assert_eq(SaveManager.load_slot(1).name, "Alder")
	assert_eq(SaveManager.load_slot(2).level, 50, "moved to the first free slot")
	assert_true(plan["send"].has("slot_2.json"))
	assert_string_contains(plan["note"], "slot 3")
	var full: Dictionary = {}
	for slot: int in SaveManager.SLOTS:
		full["slot_%d.json" % slot] = _text("Hazel", 3, 1.0, "h%d" % slot)
	SaveManager.write_safely(SaveManager.slot_path(0), _text("Fern", 10, 100.0, "a"))
	for slot: int in range(1, SaveManager.SLOTS):
		SaveManager.write_safely(SaveManager.slot_path(slot), full["slot_%d.json" % slot])
	plan = SaveFolder.meet(full)
	assert_eq(plan["send"]["slot_0.before.json"], full["slot_0.json"], "no room, so it stays in the folder")


func test_damaged_and_strange_files_do_no_harm() -> void:
	SaveManager.write_safely(SaveManager.slot_path(0), _text("Fern", 10, 100.0))
	var plan: Dictionary = SaveFolder.meet({"slot_0.json": "{half", "../evil.json": "x", "slot_99.json": _text("No", 1, 1.0), "holiday.json": "x", "slot_3.json": 7})
	assert_eq(SaveManager.load_slot(0).level, 10)
	assert_eq(plan["send"]["slot_0.before.json"], "{half")
	assert_eq(DirAccess.get_files_at(HERE).size(), 1)


func test_the_game_saves_by_itself_even_in_menus() -> void:
	var hero: CharacterData = CharacterData.create("Fern", "relaxed")
	Game.begin(hero, 0)
	assert_ne(hero.born, "")
	Game.world = World.new()
	hero.coins = 4321
	get_tree().paused = true
	var before: float = hero.playtime
	for i: int in 6:
		Game._process(1.0)
	assert_eq(hero.playtime, before, "a pause does not count as playing")
	get_tree().paused = false
	assert_eq(SaveManager.load_slot(0).coins, 4321)
	hero.coins = 5000
	Game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(SaveManager.load_slot(0).coins, 5000, "closing the window")
	Game.world.free()
	Game.world = null
