extends WorldTest
## Quests on the screen: many of them at once, at every text size, and the goals that windows count.

var ui: GameUi = null
var _kept: Dictionary = {}


func before_each() -> void:
	_kept = Settings.values.duplicate()
	Settings.path = "user://test_settings_quests.json"
	SaveManager.root = "user://test_saves_quests"


func after_each() -> void:
	if is_instance_valid(ui):
		ui.free()
	Settings.values = _kept
	UiTheme.shared().default_font_size = UiTheme.sized(16)
	for folder: String in [SaveManager.root]:
		for file: String in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)
	Settings.path = "user://settings.json"
	SaveManager.root = "user://saves"
	await super()


func _open(map_id: String, class_id: String, level: int) -> void:
	await start(map_id, class_id, level)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	Settings.values["instant_dialogue"] = true
	await wait_process_frames(2)


func _button(text: String) -> Button:
	for button: Button in ui._window.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	fail_test("no button " + text)
	return Button.new()


func _fits(what: String) -> void:
	await wait_process_frames(3)
	var screen: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	assert_true(screen.encloses(ui._window.get_global_rect()), "%s: %s" % [what, ui._window.get_global_rect()])


func test_every_early_quest_fits_in_the_dialogue() -> void:
	await _open("hearthwick", "ranger", 29)
	for text: float in [1.0, 1.45]:
		Settings.set_value("text_scale", text)
		ui._open_dialogue("elder_maren")
		var window: DialogueWindow = ui._window
		for id: String in DB.quests:
			if int(DB.quests[id]["level"]) <= 30:
				window._offer_quest(id)
				await _fits("%s offered at %s" % [id, text])
				window._say(str(DB.quests[id]["done_text"]), [["Thank you", window._main_menu]])
				await _fits("%s done at %s" % [id, text])


func test_a_full_log_fits() -> void:
	await _open("lanternrest", "ranger", 29)
	for id: String in DB.quests:
		QuestLog.accept(Game.hero, id)
	Game.record_quest("visit", "upper_shafts")
	for text: float in [1.0, 1.45]:
		Settings.set_value("text_scale", text)
		for npc: String in ["foreman_dorrit", "jory", "wagoner_pell"]:
			ui._open_dialogue(npc)
			await _fits("%s at %s" % [npc, text])
		ui._toggle("menu_quests")
		await _fits("quest log at %s" % text)
		ui.close_all()
		await wait_process_frames(2)
		var tracker: Rect2 = ui._hud._tracker.get_global_rect()
		assert_gte(tracker.position.x, 640.0, "the tracker keeps to its side")
		assert_lte(tracker.end.y, 600.0, "and leaves the hotbar free at %s" % text)


func test_the_tracker_shows_finished_and_new_quests() -> void:
	await _open("hearthwick", "novice", 9)
	for id: String in ["first_steps", "hello_everyone", "tusk_for_tat", "a_trunk_with_eight_lids", "soup_not_spores", "how_things_come_apart"]:
		Game.hero.quests[id] = {"state": "active", "progress": [0, 0, 0]}
	Game.record_quest("visit", "orchard_path")
	var lines: PackedStringArray = []
	for label: Label in ui._hud._tracker.get_children():
		lines.append(label.text)
	assert_eq(lines[0], "First Steps", "finished ones first")
	assert_eq(lines[1], "Return to Elder Maren")
	assert_eq(lines[2], "How Things Come Apart", "then the newest")
	assert_true(lines[-1].begins_with("and 2 more"), lines[-1])


func test_windows_count_what_was_done() -> void:
	await _open("hearthwick", "vanguard", 14)
	var hero: CharacterData = Game.hero
	for id: String in DB.quests:
		for goal: Dictionary in DB.quests[id]["objectives"]:
			if goal["type"] in ["do", "use"]:
				var progress: Array = []
				progress.resize((DB.quests[id]["objectives"] as Array).size())
				progress.fill(0)
				hero.quests[id] = {"state": "active", "progress": progress}
	var count: Callable = func(id: String, index: int = 0) -> int: return QuestLog.progress_of(hero, id, index)
	hero.ap += 5
	ui._toggle("menu_stats")
	_button("+1").pressed.emit()
	assert_eq(count.call("a_point_well_spent"), 1)
	ui._toggle("menu_skills")
	(ui._window as SkillsWindow)._pick(DB.skills_for("vanguard").filter(func(s: Dictionary) -> bool: return hero.can_learn(s["id"]))[0]["id"])
	(ui._window as SkillsWindow)._learn(3)
	assert_eq(count.call("a_point_well_spent", 1), 1)
	assert_eq(count.call("three_new_tricks"), 3)
	hero.inventory.add_id("weapon_scroll_100")
	ui.open_upgrade("weapon_scroll_100")
	_button("Upgrade").pressed.emit()
	assert_eq(count.call("read_before_use"), 1)
	hero.inventory.add_id("straw_hat")
	ui.open_crafting()
	(ui._window as CraftWindow)._open("salvage")
	(ui._window as CraftWindow)._take_apart(hero.inventory.slots("equip").find_custom(func(slot: Dictionary) -> bool: return slot.get("id", "") == "straw_hat"))
	assert_eq(count.call("how_things_come_apart"), 1)
	hero.inventory.add_id("dream_dust", 10)
	hero.coins = 5000
	(ui._window as CraftWindow)._open("scroll")
	(ui._window as CraftWindow)._pick("weapon_scroll_60")
	(ui._window as CraftWindow)._make()
	assert_eq(count.call("made_by_hand"), 1)
	ui.open_storage()
	(ui._window as StorageWindow)._move_coins(1000, -1)
	assert_eq(count.call("a_trunk_with_eight_lids"), 0, "taking is not storing")
	(ui._window as StorageWindow)._move_coins(1000, 1)
	assert_eq(count.call("a_trunk_with_eight_lids"), 1)
	hero.inventory.add_id("hearty_stew")
	assert_true(Game.use_item("hearty_stew"))
	assert_eq(count.call("taste_test"), 1)
	hero.remember_town("lanternrest")
	ui._open_dialogue("wagoner_pell")
	(ui._window as DialogueWindow)._ride("lanternrest")
	assert_eq(count.call("the_easy_way"), 1)
	await wait_seconds(1.0)
	assert_eq(hero.map_id, "lanternrest")


func test_gear_reward_follows_the_job() -> void:
	await _open("hearthwick", "shade", 14)
	Game.hero.quests["something_sharper"] = {"state": "active", "progress": [0]}
	Game.hero.inventory.add_id("honeycomb", 8)
	ui._open_dialogue("tessa")
	_button("? Something Sharper").pressed.emit()
	assert_eq(Game.hero.inventory.count("bronze_dagger"), 1)
	assert_eq(Game.hero.inventory.count("honeycomb"), 0)


func test_completed_quests_are_hidden_until_asked_for() -> void:
	await start("hearthwick", "vanguard", 30)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	var id: String = DB.quests.keys()[0]
	Game.hero.quests[id] = {"state": "done", "progress": []}
	assert_eq(QuestLog.state(Game.hero, id), "done")
	Settings.set_value("show_done_quests", false)
	ui._toggle("menu_quests")
	var labels: Callable = func() -> bool: return ui._window.find_children("*", "Label", true, false).any(
		func(node: Label) -> bool: return not node.is_queued_for_deletion() and str(DB.quests[id]["name"]) in node.text)
	var press: Callable = func(text: String) -> void:
		for node: Button in ui._window.find_children("*", "Button", true, false):
			if node.text == text and not node.is_queued_for_deletion():
				node.pressed.emit()
				return
		fail_test("no button " + text)
	assert_false(labels.call())
	press.call("Show")
	assert_true(labels.call())
	press.call("Hide")
	assert_false(labels.call())
	ui.close_all()
