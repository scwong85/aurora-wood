extends WorldTest
## Playing and using every window with a controller. Real pad events go through Input here.

var ui: GameUi = null
var _values: Dictionary = {}
var _bindings: Dictionary = {}


func before_each() -> void:
	_values = Settings.values.duplicate()
	_bindings = Settings.bindings.duplicate(true)
	Settings.path = "user://test_settings_pad.json"
	Settings.reset_bindings()


func after_each() -> void:
	for code: String in ["btn:0", "btn:1", "btn:2", "btn:3", "btn:12", "axis:4+", "axis:5+"]:
		_press(code, false)
	if is_instance_valid(ui):
		ui.free()
	Settings.values = _values
	Settings.bindings = _bindings
	Settings.apply_bindings()
	Settings.using_gamepad = false
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)
	Settings.path = "user://settings.json"
	await super()


func _open(map_id: String = "hearthwick", level: int = 30, class_id: String = "ranger") -> void:
	await start(map_id, class_id, level)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	await wait_process_frames(2)


func _press(code: String, down: bool) -> void:
	var event: InputEvent = Settings._pad_event(code)
	event.device = 0
	if event is InputEventJoypadButton:
		event.pressed = down
	elif not down:
		event.axis_value = 0.0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_pad(code: String) -> void:
	_press(code, true)
	await wait_process_frames(2)
	_press(code, false)
	await wait_process_frames(2)


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_every_action_has_a_button_and_no_two_share_one() -> void:
	var seen: Dictionary = {}
	for action: String in DB.input_defaults:
		var codes: Array = DB.input_defaults[action]["pad"]
		if not action.begins_with("menu_"):
			assert_false(codes.is_empty(), action)
		for code: String in codes:
			assert_false(seen.has(code), "%s: %s and %s" % [code, action, seen.get(code, "")])
			seen[code] = action


func test_second_set_gives_buttons_another_use() -> void:
	await _open()
	_press("btn:2", true)
	assert_true(Input.is_action_pressed("attack"))
	_press("btn:2", false)
	_press("axis:0+", true)
	_press("axis:4+", true)
	assert_true(Settings.layer_held)
	assert_true(Input.is_action_pressed("move_right"), "walking goes on")
	_press("btn:2", true)
	assert_true(Input.is_action_pressed("skill_5"))
	assert_false(Input.is_action_pressed("attack"))
	_press("axis:4+", false)
	assert_false(Input.is_action_pressed("skill_5"), "letting go of the second set ends the skill")
	_press("btn:2", false)
	_press("btn:2", true)
	assert_true(Input.is_action_pressed("attack"))
	_press("btn:2", false)
	_press("axis:0+", false)


func test_dialogue_is_played_with_buttons_only() -> void:
	await _open()
	_press("btn:0", true)
	_press("btn:0", false)
	ui._open_dialogue("elder_maren")
	await wait_process_frames(2)
	assert_true(ui._window.is_ancestor_of(_focus()))
	assert_eq((_focus() as Button).text, "! First Steps")
	await _tap_pad("btn:0")
	assert_eq((_focus() as Button).text, "Accept", "the new choices have the focus")
	await _tap_pad("btn:0")
	assert_eq(QuestLog.state(Game.hero, "first_steps"), "active")
	await _tap_pad("btn:1")
	assert_null(ui._window, "B closes it")
	assert_false(Input.is_action_pressed("skill_1"))


func test_closing_with_b_does_not_cast_the_skill_on_b() -> void:
	await _open()
	_press("btn:9", true)
	_press("btn:9", false)
	ui._toggle("menu_stats")
	await wait_process_frames(2)
	_press("btn:1", true)
	await wait_physics_frames(20)
	assert_null(ui._window)
	assert_false(Input.is_action_pressed("skill_1"), "B has to be pressed anew")


func test_focus_comes_back_and_repeats_while_held() -> void:
	await _open()
	ui._toggle("menu_inventory")
	await wait_process_frames(2)
	_press("btn:12", true)
	await wait_process_frames(2)
	_focus().release_focus()
	await wait_process_frames(2)
	assert_not_null(_focus(), "never without a focus")
	assert_true(ui._window.is_ancestor_of(_focus()))
	var from: Vector2 = _focus().global_position
	await wait_process_frames(48)
	assert_gt(_focus().global_position.y, from.y + 60.0, "a held direction keeps moving")
	_press("btn:12", false)


func test_down_in_the_shop_goes_to_the_next_item() -> void:
	await _open()
	Game.hero.coins = 99999
	_press("btn:9", true)
	_press("btn:9", false)
	ui.open_shop("bram")
	await wait_process_frames(2)
	var from: Rect2 = _focus().get_global_rect()
	assert_eq((_focus() as Button).text, "Buy")
	assert_string_contains(_focus().tooltip_text, "Red Potion")
	await _tap_pad("btn:12")
	assert_eq((_focus() as Button).text, "Buy")
	assert_almost_eq(_focus().global_position.x, from.position.x, 2.0)
	assert_gt(_focus().global_position.y, from.position.y)


func test_triggers_turn_pages_and_bumpers_change_menus() -> void:
	await _open()
	_press("btn:9", true)
	_press("btn:9", false)
	ui._toggle("menu_inventory")
	await wait_process_frames(2)
	await _tap_pad("axis:5+")
	assert_eq((ui._window as InventoryWindow)._tab, "use")
	await _tap_pad("axis:4+")
	assert_eq((ui._window as InventoryWindow)._tab, "equip")
	await _tap_pad("btn:10")
	assert_eq(ui._kind, "menu_equipment")


## Walks the focus from control to control the way the D-pad does.
func _reach(root: Control) -> Array[Control]:
	var seen: Array[Control] = [_focus()]
	var at: int = 0
	while at < seen.size():
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var next: Control = seen[at].find_valid_focus_neighbor(side)
			if next != null and next not in seen:
				assert_true(root.is_ancestor_of(next), "focus stays in the window")
				seen.append(next)
		at += 1
	return seen


func _check_reach(root: Control, what: String) -> void:
	assert_true(_focus() != null and root.is_ancestor_of(_focus()), what + " takes the focus")
	if _focus() == null:
		return
	var reached: Array[Control] = _reach(root)
	for button: BaseButton in root.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.focus_mode == Control.FOCUS_ALL:
			assert_has(reached, button, "%s: %s can be reached" % [what, button.text if button is Button else button.name])


func test_every_button_of_every_window_can_be_reached() -> void:
	await _open("hearthwick", 60, "vanguard")
	TestBench.rebuild(Game.hero, "wildwarden", 100, true, true)
	Game.hero.coins = 999999
	Game.hero.inventory.add_id("red_potion", 5)
	_press("btn:9", true)
	_press("btn:9", false)
	var opened: Array[Callable] = [ui.open_job, ui.open_storage, ui.open_stylist, ui.open_wardrobe, ui.open_wardrobe.bind(true), ui.open_test, ui.open_dungeon, ui.open_crafting, ui.open_party, ui.open_calls, ui.open_shop.bind("bram"), ui._open_pause,
		ui._open_dialogue.bind("mentor_isolde"), func() -> void: ui._show("settings", SettingsWindow.new())]
	for action: String in GameUi.MENUS:
		opened.append(ui._toggle.bind(action))
	for open: Callable in opened:
		open.call()
		await wait_process_frames(4)
		_check_reach(ui._window, ui._kind)
	Party.state = Party.State.TOGETHER
	Party.me = 2
	Party.members = {1: Party.tidy({"name": "Pip"}), 2: Party.tidy({"name": "Me"})}
	Party._open_trade(1)
	await wait_process_frames(4)
	_check_reach(ui._window, ui._kind)
	assert_eq(ui._kind, "trade")
	ui.close_all()
	assert_null(Party.trade)
	Party.leave()
	ui._show("settings", SettingsWindow.new())
	for tab: String in ["Accessibility", "Touch", "Keyboard", "Gamepad"]:
		(ui._window as SettingsWindow)._open_tab(tab)
		await wait_process_frames(3)
		_check_reach(ui._window, tab)


func test_mapping_with_the_pad() -> void:
	await _open()
	ui._show("settings", SettingsWindow.new())
	var window: SettingsWindow = ui._window
	window._open_tab("Gamepad")
	window._listen("skill_8")
	_press("axis:4+", true)
	assert_eq(window._listening, "skill_8", "the second set button waits for another one")
	_press("btn:7", true)
	await wait_process_frames(2)
	assert_eq(Settings.bindings["skill_8"]["pad"], ["hold:btn:7"])
	assert_eq(Settings.pad_name("hold:btn:7"), "LT+L3")
	_press("btn:7", false)
	_press("axis:4+", false)
	window._listen("attack")
	_press("btn:3", true)
	_press("btn:3", false)
	await wait_process_frames(2)
	assert_eq(Settings.bindings["attack"]["pad"], ["btn:3"])
	assert_eq(Settings.bindings["skill_2"]["pad"], ["btn:2"], "the two actions swap")
	assert_string_contains(window._prompt.text, "Skill 2 is now on X")
	window._listen("jump")
	assert_true(window.busy)
	window._process(SettingsWindow.LISTEN_TIME + 1.0)
	assert_false(window.busy, "waiting ends by itself")
	Settings.reset_bindings(true, "pad")
	assert_eq(Settings.bindings["attack"]["pad"], ["btn:2"])


func test_pause_never_loses_its_button() -> void:
	await _open()
	ui._show("settings", SettingsWindow.new())
	var window: SettingsWindow = ui._window
	window._open_tab("Gamepad")
	window._listen("menu_stats")
	_press("btn:6", true)
	_press("btn:6", false)
	await wait_process_frames(2)
	assert_eq(Settings.bindings["pause"]["pad"], ["btn:6"])
	assert_eq(Settings.bindings["menu_stats"]["pad"], [])


func test_stick_side_dead_zone_and_confirm_button() -> void:
	Settings.move_with_stick(true)
	assert_eq(Settings.bindings["move_left"]["pad"].size(), 2, "the D-pad stays")
	assert_has(Settings.bindings["move_left"]["pad"], "axis:2-")
	_press("axis:2+", true)
	assert_true(Input.is_action_pressed("move_right"))
	_press("axis:2+", false)
	Settings.move_with_stick(false)
	assert_has(Settings.bindings["move_left"]["pad"], "axis:0-")
	Settings.set_value("stick_deadzone", 0.6)
	assert_almost_eq(InputMap.action_get_deadzone("move_left"), 0.6, 0.001)
	assert_true(InputMap.event_is_action(Settings._pad_event("btn:0"), "ui_accept"))
	Settings.set_value("pad_swap_confirm", true)
	assert_true(InputMap.event_is_action(Settings._pad_event("btn:1"), "ui_accept"))
	assert_false(InputMap.event_is_action(Settings._pad_event("btn:0"), "ui_accept"))


func test_button_names_follow_the_pad() -> void:
	Settings.values["pad_style"] = "playstation"
	assert_eq(Settings.pad_name("btn:0"), "Cross")
	assert_eq(Settings.pad_name("hold:btn:2"), "L2+Square")
	Settings.values["pad_style"] = "nintendo"
	assert_eq(Settings.pad_name("btn:0"), "B")
	Settings.values["pad_style"] = "xbox"
	assert_eq(Settings.pad_name("btn:0"), "A")


func test_settings_from_older_versions() -> void:
	var old: Dictionary = {}
	for action: String in DB.input_defaults:
		if action != "pad_layer":
			old[action] = {"keys": DB.input_defaults[action]["keys"], "pad": Settings.FIRST_LAYOUT.get(action, DB.input_defaults[action]["pad"])}
	_store(old)
	Settings._load()
	assert_eq(Settings.bindings["skill_8"]["pad"], ["hold:btn:0"], "an untouched layout gets the new one")
	assert_eq(Settings.bindings["pad_layer"]["pad"], ["axis:4+"])
	old["jump"]["pad"] = ["btn:7"]
	old["skill_5"]["pad"] = ["btn:0"]
	Settings.reset_bindings(false)
	_store(old)
	Settings._load()
	assert_eq(Settings.bindings["jump"]["pad"], ["btn:7"], "a changed layout stays")
	assert_eq(Settings.bindings["pad_layer"]["pad"], [], "and LT keeps its potion")


func _store(old: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"values": {}, "bindings": old}))
	file.close()


func test_unplugging_pauses() -> void:
	await _open()
	_press("btn:9", true)
	_press("btn:9", false)
	ui._on_pad_connection(0, false)
	assert_eq(ui._kind, "pause")


func test_title_screen_and_name_with_a_pad() -> void:
	var title: TitleScreen = TitleScreen.new()
	add_child(title)
	await wait_process_frames(2)
	_press("btn:9", true)
	_press("btn:9", false)
	title._begin_creation(0)
	await wait_process_frames(3)
	var page: Control = title._center.get_child(-1)
	_check_reach(page, "creation")
	assert_eq((_focus() as Button).text, "Pick letters")
	await _tap_pad("btn:0")
	assert_eq((_focus() as Button).text, "A")
	await _tap_pad("btn:0")
	assert_eq((_focus() as Button).text, "a", "small letters after the first")
	await _tap_pad("btn:14")
	await _tap_pad("btn:0")
	assert_eq(title._draft["name"], "Ab")
	_check_reach(title._center.get_child(-1), "letters")
	await _tap_pad("btn:1")
	assert_eq((_focus() as Button).text, "Pick letters", "B goes back")
	await _tap_pad("btn:1")
	assert_true(title._draft["name"] == "Ab" and not title._back.is_valid(), "and then to the heroes")
	title.free()
