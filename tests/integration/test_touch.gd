extends WorldTest
## Touch buttons and accessibility settings.

var ui: GameUi = null
var touch: TouchControls = null
var _kept: Dictionary = {}


func before_each() -> void:
	_kept = Settings.values.duplicate()
	Settings.path = "user://test_settings_touch.json"


func after_each() -> void:
	if is_instance_valid(ui):
		ui.free()
	Settings.values = _kept
	Settings.using_touch = false
	UiTheme.shared().default_font_size = UiTheme.sized(16)
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)
	Settings.path = "user://settings.json"
	await super()


func _open(map_id: String = "hearthwick", level: int = 30, class_id: String = "ranger") -> void:
	await start(map_id, class_id, level)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	touch = ui._touch
	await wait_process_frames(2)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	Settings._input(event)
	touch._process(0.0)
	touch._input(event)


func _slide(index: int, at: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = at
	touch._input(event)


func test_the_first_touch_brings_the_buttons_and_a_key_hides_them() -> void:
	await _open()
	assert_false(touch.active())
	assert_true(ui._hud._hotbar.visible)
	_finger(0, touch.home, true)
	assert_true(touch.active())
	assert_eq(Settings.glyph("attack"), "", "no key names on a phone")
	_finger(0, touch.home, false)
	await wait_process_frames(1)
	assert_false(ui._hud._hotbar.visible)
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	Settings._input(emulated)
	assert_true(touch.active(), "the mouse click a touch makes does not count as a mouse")
	Settings._input(InputEventKey.new())
	assert_false(touch.active())
	Settings.set_value("touch_controls", "on")
	assert_true(touch.active())


func test_running_and_jumping_with_two_fingers() -> void:
	await _open()
	var from: float = player.global_position.x
	_finger(0, touch.home, true)
	_slide(0, touch.home + Vector2(70, 5))
	await wait_physics_frames(20)
	assert_gt(player.global_position.x, from + 20.0)
	_finger(1, touch.pads["jump"]["at"], true)
	await wait_physics_frames(6)
	assert_false(player.is_on_floor())
	assert_gt(player.velocity.x, 50.0, "still running while the other thumb jumps")
	_finger(1, touch.pads["jump"]["at"], false)
	_finger(0, touch.home, false)
	assert_false(Input.is_action_pressed("move_right") or Input.is_action_pressed("jump"))


func test_attack_skill_and_talk_buttons() -> void:
	await _open()
	Settings.set_value("touch_controls", "on")
	_finger(3, touch.pads["attack"]["at"], true)
	await wait_physics_frames(3)
	assert_gt(player.attack_lock, 0.0)
	_finger(3, touch.pads["attack"]["at"], false)
	var bram: Node2D = world._actors.get_children().filter(func(n: Node) -> bool: return n is Npc and n.id == "bram")[0]
	await wait_physics_frames(60)
	player.place(bram.position)
	await wait_physics_frames(3)
	touch._process(0.0)
	assert_eq(touch.pads["talk"]["text"], "Talk to Bram")
	_finger(0, touch.pads["talk"]["at"], true)
	await wait_physics_frames(3)
	assert_eq(ui._kind, "dialogue")
	assert_false(touch.active(), "buttons step aside for windows")
	touch._process(0.0)
	assert_false(Input.is_action_pressed("move_up"), "nothing stays pressed behind a window")


func test_stick_directions_are_deliberate() -> void:
	await _open()
	_finger(0, touch.home, true)
	_slide(0, touch.home + Vector2(75, -55))
	assert_true(Input.is_action_pressed("move_right"))
	assert_false(Input.is_action_pressed("move_up"), "a tilted run does not climb or enter")
	_slide(0, touch.home + Vector2(5, -80))
	assert_true(Input.is_action_pressed("move_up"))
	_slide(0, touch.home + Vector2(5, 80))
	assert_true(Input.is_action_pressed("move_down"))
	touch.let_go()
	assert_false(Input.is_action_pressed("move_down"))


func test_buttons_never_overlap_or_leave_the_screen() -> void:
	await _open()
	Game.hero.inventory.add_id(Player.MOUNT_ITEM)
	Settings.values["auto_pickup"] = false
	for screen: Vector2 in [Vector2(1280, 720), Vector2(1560, 720), Vector2(1280, 960)]:
		for big: float in [0.85, 1.0, 1.15]:
			for swapped: bool in [false, true]:
				Settings.values["touch_size"] = big
				Settings.values["touch_swap"] = swapped
				touch.set_anchors_preset(Control.PRESET_TOP_LEFT)
				touch.size = screen
				touch.arrange()
				var spots: Array = [["stick", touch.home, TouchControls.STICK * big]]
				for id: String in touch.pads:
					spots.append([id, touch.pads[id]["at"], touch.pads[id]["r"]])
				for i: int in spots.size():
					var at: Vector2 = spots[i][1]
					var r: float = spots[i][2]
					assert_true(Rect2(Vector2.ZERO, screen).encloses(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)), "%s on %s at %s" % [spots[i][0], screen, big])
					for j: int in i:
						assert_gt(at.distance_to(spots[j][1]), r + float(spots[j][2]) - 1.0, "%s and %s on %s at %s" % [spots[i][0], spots[j][0], screen, big])


func test_the_crossing_shows_only_what_works_there() -> void:
	await _open("moonbell_crossing")
	assert_false(touch.pads.has("attack") or touch.pads.has("skill_1"))
	assert_true(touch.pads.has("jump"))


func test_every_window_fits_at_every_text_size() -> void:
	await _open("hearthwick", 60, "vanguard")
	TestBench.rebuild(Game.hero, "wildwarden", 100, true, true)
	Settings.values["touch_controls"] = "on"
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(get_viewport().get_visible_rect().size))
	for text: float in [1.0, 1.15, 1.45]:
		Settings.set_value("text_scale", text)
		var opened: Array[Callable] = [ui.open_job, ui.open_storage, ui.open_stylist, ui.open_wardrobe, ui.open_wardrobe.bind(true), ui.open_test, ui.open_dungeon, ui.open_crafting, ui.open_party, ui.open_calls, ui.open_shop.bind("bram"), ui._open_pause,
			ui._open_dialogue.bind("mentor_isolde"), func() -> void: ui._show("settings", SettingsWindow.new())]
		for action: String in GameUi.MENUS:
			opened.append(ui._toggle.bind(action))
		for open: Callable in opened:
			open.call()
			await wait_process_frames(4)
			var rect: Rect2 = ui._window.get_global_rect()
			assert_true(screen.encloses(rect), "%s at %s: %s in %s" % [ui._kind, text, rect, screen])
			if GameUi.MENUS.has(ui._kind):
				assert_gte(rect.position.y, ui._menu_bar.get_global_rect().end.y, ui._kind + " leaves the menu bar free")


func test_windows_fit_with_a_full_party() -> void:
	await _open("hearthwick", 60, "vanguard")
	Settings.values["touch_controls"] = "on"
	Party.state = Party.State.TOGETHER
	Party.me = 2
	Party.leader = 1
	Party.room = "123456"
	for id: int in 4:
		Party.members[id + 1] = Party.tidy({"name": "Sixteen letters%d" % id, "level": 100, "class": "wildwarden", "ready": true,
			"map": ["rootbound_heart", "hearthwick", "wood", "sunpetal_meadow"][id]})
	Party.changed.emit()
	assert_true(touch.pads.has("calls"))
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(get_viewport().get_visible_rect().size))
	for text: float in [1.0, 1.45]:
		Settings.set_value("text_scale", text)
		for open: Callable in [ui.open_party, ui.open_calls, ui.open_dungeon, ui._toggle.bind("menu_map"), _trade]:
			open.call()
			await wait_process_frames(4)
			assert_true(screen.encloses(ui._window.get_global_rect()), "%s at %s: %s" % [ui._kind, text, ui._window.get_global_rect()])
	Party.leave()
	await wait_process_frames(2)
	assert_false(touch.pads.has("calls"))


func _trade() -> void:
	Party._open_trade(1)
	Party.trade._hear_offer([1, 999999999, [{"id": "red_potion", "qty": 20}, {"id": "dream_dust", "qty": 20}]])
	Party.trade.they_agree = true
	for i: int in 8:
		Game.hero.inventory.add_id("dream_heart", 100)
		Party.trade.add("misc", i, -1)
	Party.trade.changed.emit()
	assert_eq(ui._kind, "trade")


func test_text_size_changes_at_once() -> void:
	await _open()
	var before: int = ui._hud._name.get_theme_font_size("font_size")
	Settings.set_value("text_scale", 1.45)
	assert_eq(ui._hud._name.get_theme_font_size("font_size"), roundi(18 * 1.45))
	Settings.set_value("text_scale", 1.0)
	assert_eq(ui._hud._name.get_theme_font_size("font_size"), before)


func test_settings_pages_step_through_choices() -> void:
	await _open()
	ui._show("settings", SettingsWindow.new())
	for tab: String in ["Accessibility", "Touch", "Keyboard", "Gamepad", "Options"]:
		(ui._window as SettingsWindow)._open_tab(tab)
		await wait_process_frames(1)
		assert_gt((ui._window as SettingsWindow)._content.get_child_count(), 5, tab)
	(ui._window as SettingsWindow)._open_tab("Accessibility")
	var ahead: Array = ui._window.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == ">")
	(ahead[1] as Button).pressed.emit()
	assert_eq(float(Settings.get_value("game_speed")), 0.9)
	assert_almost_eq(Engine.time_scale, 0.9, 0.001)


func test_game_speed_survives_a_hit_pause_and_ends_with_the_world() -> void:
	await _open()
	Settings.set_value("game_speed", 0.7)
	world.freeze(0.01)
	assert_almost_eq(Engine.time_scale, 0.05, 0.001)
	await wait_seconds(0.3)
	assert_almost_eq(Engine.time_scale, 0.7, 0.001)
	ui.free()
	world.free()
	assert_eq(Engine.time_scale, 1.0)


func test_colour_blind_colours_change_warnings_bars_and_rarity() -> void:
	await _open()
	var rare: String = DB.items.keys().filter(func(id: String) -> bool: return DB.item(id).get("rarity", "") == "rare")[0]
	var plain: Color = ItemFactory.rarity_color(rare)
	Settings.set_value("safe_colors", true)
	assert_ne(ItemFactory.rarity_color(rare), plain)
	assert_eq(UiTheme.bad(), UiTheme.SAFE_BAD)
	var slot: SlotButton = SlotButton.new()
	add_child_autofree(slot)
	slot.show_item(ItemFactory.create(rare))
	assert_eq(slot._rank, 2)
	slot.show_item({})
	assert_eq(slot._rank, 0)
	Settings.set_value("calm_scenery", true)
	assert_eq(world.view.modulate, World.scenery_tone())
	world._load("orchard_path", "")
	assert_eq(world.view.modulate, World.scenery_tone(), "stays calm on the next map")


func test_an_upright_phone_pauses_the_fight() -> void:
	await _open()
	ui.pause_if_playing()
	assert_eq(ui._kind, "pause")
	ui.close_all()
	ui._toggle("menu_inventory")
	ui.pause_if_playing()
	assert_eq(ui._kind, "menu_inventory", "an open window already holds the game")


func test_the_phones_back_button() -> void:
	await _open()
	ui.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(ui._kind, "pause", "back pauses, it does not quit")
	ui.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_null(ui._window)
	var title: TitleScreen = TitleScreen.new()
	add_child_autofree(title)
	title._show_credits()
	title.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(title._back.is_valid(), "back on the page with the heroes")


func test_exp_stands_beside_its_bar_on_touch_and_adds_up() -> void:
	await _open()
	var hud: Hud = ui._hud
	Events.exp_gained.emit(5)
	await wait_process_frames(1)
	assert_false(hud._gain.visible, "a message on a computer")
	assert_eq(hud._toasts.get_child_count(), 1)
	Settings.using_touch = true
	hud.refresh()
	Events.exp_gained.emit(100)
	Events.exp_gained.emit(20)
	await wait_process_frames(2)
	assert_true(hud._gain.visible)
	assert_eq(hud._gain.text, "+120 EXP")
	assert_eq(hud._toasts.get_child_count(), 1, "not twice")
	var mine: Rect2 = hud._gain.get_global_rect()
	assert_false(mine.intersects(hud._exp.get_global_rect()))
	for id: String in touch.pads:
		var spot: Vector2 = touch.pads[id]["at"]
		assert_gt(spot.distance_to(spot.clamp(mine.position, mine.end)), float(touch.pads[id]["r"]), id)
	assert_gt(touch.home.distance_to(touch.home.clamp(mine.position, mine.end)), TouchControls.STICK, "clear of the stick")


func test_a_ride_shows_in_the_hotbar_once_it_is_yours() -> void:
	await _open()
	var slot: SlotButton = ui._hud._ride
	assert_false(slot.visible)
	Game.hero.inventory.add_id("strider_whistle", 1)
	Events.inventory_changed.emit()
	assert_true(slot.visible)
	slot.pressed.emit()
	assert_true(player.mounted)
	slot.pressed.emit()
	assert_false(player.mounted)
