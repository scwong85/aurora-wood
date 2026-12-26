extends WorldTest

var ui: GameUi = null


func _open(level: int = 12, class_id: String = "ranger") -> void:
	await start("hearthwick", class_id, level)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	await wait_process_frames(2)


func after_each() -> void:
	if is_instance_valid(ui):
		ui.free()
	await super()


func _button(text: String) -> Button:
	for node: Node in ui.find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node
	return null


## Headless viewports are square, so the 720 px height is checked separately.
func _assert_fits(label: String) -> void:
	_assert_rect_fits(label, ui._window.get_global_rect())


func _assert_rect_fits(label: String, rect: Rect2) -> void:
	assert_true(get_viewport().get_visible_rect().encloses(rect) and rect.size.y <= 720.0, "%s fits: %s" % [label, rect])


func test_every_menu_opens_pauses_and_fits_the_screen() -> void:
	await _open()
	Game.hero.inventory.add_id("weapon_scroll_60", 3)
	Game.hero.inventory.add_id("iron_sword")
	for action: String in GameUi.MENUS:
		ui._toggle(action)
		await wait_process_frames(3)
		assert_true(get_tree().paused, action)
		_assert_fits(action)
		ui._toggle(action)
		assert_false(get_tree().paused, action)


func test_shop_buy_and_sell() -> void:
	await _open()
	Game.hero.coins = 1000
	ui.open_shop("bram")
	await wait_process_frames(2)
	_assert_fits(ui._kind)
	var before: int = Game.hero.inventory.count("red_potion")
	_button("Buy").pressed.emit()
	assert_eq(Game.hero.inventory.count("red_potion"), before + 1)
	var left: int = 1000 - int(DB.item("red_potion")["price"])
	assert_eq(Game.hero.coins, left)
	(ui._window as ShopWindow)._open_tab("use")
	(ui._window as ShopWindow)._sell(0)
	assert_eq(Game.hero.coins, left + ItemFactory.sell_price("red_potion") * (before + 1))


func test_quest_dialogue_from_offer_to_reward() -> void:
	await _open(1, "novice")
	ui._open_dialogue("elder_maren")
	_button("! First Steps").pressed.emit()
	_button("Accept").pressed.emit()
	assert_eq(QuestLog.state(Game.hero, "first_steps"), "active")
	Game.record_quest("visit", "orchard_path")
	ui._open_dialogue("elder_maren")
	_button("? First Steps").pressed.emit()
	assert_eq(QuestLog.state(Game.hero, "first_steps"), "done")
	assert_eq(Game.hero.coins, 60)


func test_job_advancement_window() -> void:
	await _open(10, "novice")
	Game.hero.quests["first_trial"] = {"state": "done", "progress": [10]}
	ui._open_dialogue("mentor_isolde")
	_button("Choose a class").pressed.emit()
	await wait_process_frames(2)
	_assert_fits(ui._kind)
	_button("Become a Shade").pressed.emit()
	assert_eq(Game.hero.class_id, "shade")
	assert_eq(Game.hero.inventory.count("iron_claw"), 1)
	assert_false(get_tree().paused)
	ui.open_job()
	await wait_process_frames(2)
	assert_true(_button("Opens at level 30").disabled, "second jobs can be previewed early")


func test_second_job_window() -> void:
	for first: String in ["vanguard", "spellweaver", "ranger", "shade"]:
		await _open(30, first)
		ui.open_job()
		await wait_process_frames(2)
		assert_true(_button("Finish the trial").disabled)
		Game.hero.quests["second_trial"] = {"state": "done", "progress": [15, 1]}
		ui._open_dialogue("mentor_isolde")
		_button("Choose a second job").pressed.emit()
		await wait_process_frames(2)
		_assert_fits(ui._kind)
		var branch: String = DB.classes.keys().filter(func(id: String) -> bool: return DB.classes[id]["from"] == first)[0]
		_button("Become a " + str(DB.classes[branch]["name"])).pressed.emit()
		assert_eq(Game.hero.class_id, branch)
		assert_eq(Game.hero.inventory.count(DB.classes[branch]["starter"]), 1)
		Game.hero.auto_assign()
		assert_eq(Game.hero.equip_problem(DB.classes[branch]["starter"]), "", "can use the gift after spending points")
		ui._toggle("menu_skills")
		await wait_process_frames(2)
		_assert_fits("skills " + branch)
		await after_each()


func test_wagon_only_goes_to_visited_towns() -> void:
	await _open()
	Game.hero.coins = 5000
	ui._open_dialogue("wagoner_pell")
	_button("Take the wagon").pressed.emit()
	assert_null(_button("Stiltwater"))
	Game.hero.remember_town("stiltwater")
	ui._open_dialogue("wagoner_pell")
	_button("Take the wagon").pressed.emit()
	_button("Stiltwater").pressed.emit()
	await wait_physics_frames(45)
	assert_eq(Game.hero.map_id, "stiltwater")
	assert_eq(Game.hero.coins, 5000 - Game.travel_cost())
	assert_false(get_tree().paused)


func test_upgrade_window_uses_scrolls() -> void:
	await _open()
	Game.hero.inventory.add_id("weapon_scroll_100", 2)
	ui.open_upgrade("weapon_scroll_100")
	_button("Upgrade").pressed.emit()
	_button("Upgrade").pressed.emit()
	assert_eq(int(Game.hero.equipment["weapon"]["ups"]), 2)
	assert_eq(ui._kind, "upgrade", "stays open to show how the last one went")
	assert_string_contains((ui._window as UpgradeWindow)._news, "Success!")
	assert_true(_button("Upgrade") == null or _button("Upgrade").disabled, "but the scrolls are gone")


func test_respec_prices_follow_difficulty() -> void:
	await _open()
	Game.hero.coins = 5000
	Game.hero.learn("double_shot")
	ui._open_dialogue("sister_wren")
	_button("Start over").pressed.emit()
	_button("Pay 600 coins").pressed.emit()
	assert_eq(Game.hero.skill_level("double_shot"), 0)
	assert_eq(Game.hero.coins, 4400)
	Game.rules = DifficultyRules.load_mode("hardcore")
	ui._open_dialogue("sister_wren")
	_button("Start over").pressed.emit()
	assert_null(_button("Pay 600 coins"))
	Game.hero.inventory.add_id("mirror_tonic")
	assert_false(Game.use_item("mirror_tonic"))


func test_consumables() -> void:
	await _open()
	Game.hero.hp = 10
	assert_true(Game.use_item("red_potion"))
	assert_eq(Game.hero.hp, 60)
	Game.hero.hp = int(Game.stats()["max_hp"])
	assert_false(Game.use_item("red_potion"), "not wasted at full health")
	Game.hero.inventory.add_id("hearty_stew")
	var before: float = Game.stats()["wa"]
	assert_true(Game.use_item("hearty_stew"))
	assert_eq(float(Game.stats()["wa"]), before + 8.0)
	assert_false(Game.use_item("town_scroll"))


func test_rebinding_moves_the_key() -> void:
	await _open()
	Settings.path = "user://test_settings.json"
	var saved: Dictionary = Settings.bindings.duplicate(true)
	assert_eq(Settings.rebind("attack", "keys", "Q"), "skill_1")
	assert_eq(Settings.glyph("attack"), "Q")
	assert_eq(Settings.glyph("skill_1"), "")
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_Q
	assert_true(InputMap.event_is_action(event, "attack"))
	assert_false(InputMap.event_is_action(event, "skill_1"))
	Settings.bindings = saved
	Settings.apply_bindings()
	Settings.path = "user://settings.json"


func test_title_screen_pages() -> void:
	SaveManager.root = "user://test_saves_ui"
	var title: TitleScreen = TitleScreen.new()
	add_child(title)
	watch_signals(title)
	await wait_process_frames(2)
	title._begin_creation(1)
	await wait_process_frames(3)
	var panel: Control = title._center.get_child(0)
	_assert_rect_fits("creation", panel.get_global_rect())
	title._draft["mode"] = "hardcore"
	title._draft["permadeath"] = true
	title._create()
	assert_signal_emitted(title, "start_requested")
	var hero: CharacterData = get_signal_parameters(title, "start_requested")[0]
	assert_true(hero.permadeath)
	SaveManager.save(1, hero)
	SaveManager.save(9, hero)
	for page: int in 3:
		title._open_slot_page(page)
		await wait_process_frames(2)
		_assert_rect_fits("slots", (title._center.get_child(0) as Control).get_global_rect())
		var play: Array = title.find_children("*", "Button", true, false).filter(
			func(b: Button) -> bool: return b.text == "Play")
		assert_eq(play.size(), [1, 0, 1][page], "hero is on its own page")
	title._show_credits()
	SaveManager.delete(1)
	SaveManager.delete(9)
	SaveManager.root = "user://saves"
	title.free()


func test_test_tools_are_only_for_test_heroes() -> void:
	await _open()
	ui._open_pause()
	assert_null(_button("Test tools"))
	Game.hero.flags[TestBench.FLAG] = true
	ui._open_pause()
	_button("Test tools").pressed.emit()
	await wait_process_frames(3)
	_assert_fits("test")
	_button("Lv 60").pressed.emit()
	_button("Pyromancer").pressed.emit()
	_button("Become a level 60 Pyromancer").pressed.emit()
	assert_eq(Game.hero.level, 60)
	assert_eq(Game.hero.class_id, "pyromancer")
	assert_eq(Game.hero.hp, int(Game.stats()["max_hp"]))
	_button("Lv 10").pressed.emit()
	assert_not_null(_button("Become a level 30 Pyromancer"), "a second job starts at 30")
	Game.hero.flags["boss_aurora_king"] = Game.hero.playtime
	(ui._window as TestWindow)._go("aurora_throne")
	assert_false(get_tree().paused)
	await wait_process_frames(90)
	assert_eq(Game.hero.map_id, "aurora_throne")
	assert_eq(world.monsters().size(), 1, "defeated bosses are back")


func test_never_faint_and_learning_to_the_maximum() -> void:
	await _open(30, "vanguard")
	Game.hero.flags[TestBench.FLAG] = true
	Game.hero.flags[TestBench.NO_FAINT] = true
	player._lose_hp(999999, Color.WHITE)
	assert_eq(Game.hero.hp, 1)
	assert_false(player.dead)
	ui._toggle("menu_skills")
	(ui._window as SkillsWindow)._pick("slash_burst")
	_button("Max").pressed.emit()
	assert_eq(Game.hero.skill_level("slash_burst"), int(DB.skills["slash_burst"]["maxLevel"]))


func test_every_skill_tree_shows_all_its_skills() -> void:
	await _open(30, "vanguard")
	for class_id: String in DB.classes:
		TestBench.rebuild(Game.hero, class_id, 60, false, true)
		ui._toggle("menu_skills")
		var window: SkillsWindow = ui._window
		for skill: Dictionary in DB.skills_for(class_id):
			window._pick(str(skill["id"]))
			assert_true(window._tree._spots.has(skill["id"]), str(skill["id"]))
			assert_not_null(_button("Learn"), str(skill["id"]))
		assert_eq(window._tree._spots.size(), DB.skills_for(class_id).size(), class_id)
		await wait_process_frames(2)
		_assert_fits(class_id)
		ui.close_all()


## Leaving one world step to run after its hero was gone crashed release builds.
func test_quitting_to_the_title_takes_the_world_away_at_once() -> void:
	var root: String = SaveManager.root
	SaveManager.root = "user://test_saves_ui"
	var main: Main = Main.new()
	add_child(main)
	var hero: CharacterData = CharacterData.create("Quitter", "relaxed")
	TestBench.rebuild(hero, "wildheart", 95, true, true)
	hero.map_id = "orchard_path"
	main.start_game(hero, -1)
	await wait_physics_frames(20)
	main._ui._open_pause()
	main._ui.quit_requested.emit()
	await wait_physics_frames(5)
	assert_null(Game.world)
	assert_null(Game.player)
	assert_null(Game.hero)
	assert_not_null(main._title)
	main.free()
	SaveManager.root = root


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
		await wait_process_frames(1)


func test_a_double_click_uses_a_skill_that_has_no_button() -> void:
	await _open(60, "blademaster")
	TestBench.rebuild(Game.hero, "blademaster", 60, true, true)
	Game.hero.mp = int(Game.stats()["max_mp"])
	for i: int in Game.hero.skill_keys.size():
		Game.hero.skill_keys[i] = ""
	ui.layer = 200  # in front of the panel of the test tool
	ui._toggle("menu_skills")
	var window: SkillsWindow = ui._window
	window._open_tab(str(DB.skills["rally"]["class"]))
	await wait_process_frames(3)
	var spot: Vector2 = (window._tree._spots["rally"] as Control).get_global_rect().get_center()
	await _click(spot)
	assert_eq(ui._kind, "menu_skills", "one click only selects")
	assert_eq(window._picked, "rally")
	await _click(spot)
	assert_eq(ui._kind, "", "the window closes")
	await wait_seconds(0.5)
	assert_true(Game.hero.buffs.has("rally"))


func test_a_skill_that_cannot_be_used_says_why() -> void:
	await _open(60, "blademaster")
	TestBench.rebuild(Game.hero, "blademaster", 60, true, true)
	ui._toggle("menu_skills")
	var window: SkillsWindow = ui._window
	Game.hero.mp = 0
	window._pick("rally")
	window._pick("rally")
	assert_eq(ui._kind, "menu_skills")
	assert_eq(window._refusal, "Not enough MP")
	Game.hero.mp = 999
	player.cooldowns["rally"] = 5.0
	window._pick("rally")
	window._pick("rally")
	assert_eq(window._refusal, "Ready again in 5 s")
	assert_almost_eq(float(player._early_time), 0.0, 0.01)


func test_only_a_clear_yes_offers_test_heroes_on_the_web() -> void:
	assert_true(Switches.test_hero, "always, away from the web")
	for text: String in ['{"web_test_hero": false}', "not json", "[]", '{"web_test_hero": "true"}', ""]:
		Switches.read(text)
		assert_false(Switches.test_hero, text)
	Switches.read('{"web_test_hero": true}')
	assert_true(Switches.test_hero)
	assert_true(JSON.parse_string(FileAccess.get_file_as_string("res://switches.json"))["web_test_hero"] is bool, "the real one can be read")
