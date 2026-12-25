class_name GameUi
extends CanvasLayer
## Owns the HUD and one open window at a time. The world pauses while a window is open.

signal quit_requested

const MENUS: Dictionary = {
	"menu_inventory": "Bag", "menu_equipment": "Equipment", "menu_stats": "Stats",
	"menu_skills": "Skills", "menu_quests": "Quests", "menu_map": "Map", "menu_goals": "Goals",
}

var world: World = null
var _hud: Hud = Hud.new()
var _touch: TouchControls = TouchControls.new()
var _window: Control = null
var _kind: String = ""
var _menu_bar: HBoxContainer = UiTheme.row(6)
var _dimmer: ColorRect = ColorRect.new()


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Themes do not pass through a CanvasLayer, so each root control gets it directly.
	_hud.theme = UiTheme.shared()
	_menu_bar.theme = UiTheme.shared()
	_hud.ui = self
	add_child(_hud)
	_touch.ui = self
	add_child(_touch)
	_dimmer.color = Color(0.1, 0.12, 0.12, 0.35)
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dimmer.visible = false
	add_child(_dimmer)
	_menu_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 10)
	_menu_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	for action: String in MENUS:
		var button: Button = UiTheme.button(MENUS[action], _toggle.bind(action))
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.set_meta("action", action)
		_menu_bar.add_child(button)
	_menu_bar.visible = false
	add_child(_menu_bar)
	add_child(PadMenu.create(func() -> Control: return _window, func() -> String: return "" if _kind == "death" else "Close",
		func() -> bool: return MENUS.has(_kind)))
	Input.joy_connection_changed.connect(_on_pad_connection)
	world.talk_requested.connect(_open_dialogue)
	Events.player_died.connect(_on_died)
	Events.hero_rose.connect(func() -> void:
		if _kind == "death":
			close_all())
	Events.run_moves_on.connect(close_all)
	Party.run_starting.connect(close_all)
	Party.trade_began.connect(func() -> void:
		if _kind == "death":
			Party.trade.close()
		else:
			_show("trade", TradeWindow.new()))
	Events.settings_changed.connect(_on_settings)
	Events.input_device_changed.connect(func(_pad: bool) -> void: _on_settings())
	for signal_ref: Signal in [Events.stats_changed, Events.inventory_changed, Events.skills_changed, Events.quests_changed, Events.hotkeys_changed]:
		signal_ref.connect(_refresh_window)
	if TestBench.active(Game.hero) and Game.hero.playtime < 1.0:
		_welcome_tester()


func _on_settings() -> void:
	UiTheme.resize_text(self)
	for button: Button in _menu_bar.get_children():
		button.custom_minimum_size.y = UiTheme.button_height()
	_menu_bar.reset_size()


## A pad that runs out of power must not leave the hero standing in a fight.
func _on_pad_connection(device: int, connected: bool) -> void:
	if connected:
		Game.toast("Controller connected")
	elif Settings.using_gamepad and device == Settings.last_pad:
		Game.toast("Controller disconnected", Color("ff9d8a"))
		pause_if_playing()


func _refresh_window() -> void:
	if _window != null and _window.has_method("refresh"):
		_window.call("refresh")


func _unhandled_input(event: InputEvent) -> void:
	if _kind == "death" or world.is_queued_for_deletion():
		return
	for action: String in MENUS:
		if event.is_action_pressed(action) and _kind not in ["dialogue", "pause"]:
			get_viewport().set_input_as_handled()
			_toggle(action)
			return
	if _window != null and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close_all()
	elif event.is_action_pressed("calls") and _kind in ["", "calls"]:
		get_viewport().set_input_as_handled()
		if _window == null:
			open_calls()
		else:
			close_all()
	elif _window == null and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_open_pause()
	elif _window != null and event is InputEventJoypadButton and event.is_pressed() and MENUS.has(_kind):
		var step: int = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get((event as InputEventJoypadButton).button_index, 0)
		if step != 0:
			get_viewport().set_input_as_handled()
			var names: Array = MENUS.keys()
			_toggle(names[posmod(names.find(_kind) + step, names.size())])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not OS.has_feature("movie"):
		pause_if_playing()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and Game.hero != null and _kind != "death":
		Game.save()  # Android may end the app while it is in the background


## The Back button or gesture of a phone.
func go_back() -> void:
	if _window == null:
		pause_if_playing()
	elif _kind != "death":
		close_all()


## For when the player cannot see or reach the game: another window has the focus, or the phone is upright.
func pause_if_playing() -> void:
	if _window == null and is_inside_tree() and Game.player != null and not Game.player.dead:
		_open_pause()


# --- Window management ------------------------------------------------------------------------

func _show(kind: String, window: Control) -> void:
	_drop_window()
	_kind = kind
	_window = window
	window.theme = UiTheme.shared()
	if "ui" in window:
		window.set("ui", self)
	if window is GameWindow and MENUS.has(kind):
		(window as GameWindow).top_space = _menu_bar.get_combined_minimum_size().y + 16.0
	if window.has_signal("closed"):
		window.connect("closed", close_all)
	add_child(window)
	_menu_bar.visible = MENUS.has(kind)
	for button: Button in _menu_bar.get_children():
		button.set_pressed_no_signal(button.get_meta("action") == kind)
	_dimmer.visible = kind != "dialogue"
	world.ui_open = true
	get_tree().paused = not world.in_company()  # friends play on


func _drop_window() -> void:
	if _kind == "trade" and Party.trade != null:
		Party.trade.close()
	if _window != null:
		remove_child(_window)
		_window.queue_free()
		_window = null


func close_all() -> void:
	if Party.trade != null and _kind == "trade" and not Party.trade.close():
		return  # it is just changing hands
	_drop_window()
	_kind = ""
	_menu_bar.visible = false
	_dimmer.visible = false
	world.ui_open = false
	world.block_input(0.12)
	# The button that closed the window may also be a skill, so it has to be let go first.
	for action: String in Settings.bindings:
		if not action.begins_with("move_") and Input.is_action_pressed(action):
			Input.action_release(action)
	get_tree().paused = false


func _toggle(action: String) -> void:
	if _kind == action:
		close_all()
		return
	var window: GameWindow = null
	match action:
		"menu_inventory": window = InventoryWindow.new()
		"menu_equipment": window = EquipmentWindow.new()
		"menu_stats": window = StatsWindow.new()
		"menu_skills": window = SkillsWindow.new()
		"menu_quests": window = QuestWindow.new()
		"menu_map": window = MapWindow.new()
		"menu_goals": window = GoalsWindow.new()
	Sound.play("click")
	_show(action, window)


func _open_dialogue(npc_id: String) -> void:
	var window: DialogueWindow = DialogueWindow.new()
	window.npc_id = npc_id
	_show("dialogue", window)


func open_shop(npc_id: String) -> void:
	var window: ShopWindow = ShopWindow.new()
	window.npc_id = npc_id
	_show("shop", window)


func open_storage() -> void:
	if Storage.readable(Storage.group_for(Game.hero)):
		_show("storage", StorageWindow.new())
	else:
		close_all()
		Game.toast("The trunk could not be read, so it stays shut to keep it safe", Color("ff9d8a"))


func _fell_in_dungeon() -> void:
	var left: int = world.run.revives
	var leave: Array = ["Leave the wood", func() -> void:
		close_all()
		world.revive()]
	if world.shared_run() != null:
		_fell_among_friends(left, leave)
		return
	if left <= 0:
		_show("death", _panel("The wood sends you home", "No revives are left. You keep everything you picked up.", [leave]))
		return
	_show("death", _panel("You fell", "%d %s left on this run." % [left, "revive" if left == 1 else "revives"], [["Get up again", func() -> void:
		close_all()
		world.stand_up()], leave]))


func _fell_among_friends(left: int, leave: Array) -> void:
	if left <= 0:
		_show("death", _panel("You fell", "No revives are left. You get up when your friends clear the area.", [leave]))
		return
	_show("death", _panel("You fell", "The party has %d %s left." % [left, "revive" if left == 1 else "revives"], [["Get up again", func() -> void:
		if world.run.revives > 0:
			world.shared_run().ask_rise()
		else:
			_fell_in_dungeon()], leave]))


func open_party() -> void:
	_show("party", PartyWindow.new())


func open_calls() -> void:
	_show("calls", CallWindow.new())


func open_dungeon() -> void:
	_show("dungeon", DungeonWindow.new())


func open_crafting() -> void:
	_show("craft", CraftWindow.new())


func open_stylist() -> void:
	_show("stylist", StylistWindow.new())


func open_equipment() -> void:
	_show("menu_equipment", EquipmentWindow.new())


## Costumes can be put on anywhere, but only a stylist sells them.
func open_wardrobe(at_stylist: bool = false) -> void:
	var window: WardrobeWindow = WardrobeWindow.new()
	window.at_stylist = at_stylist
	_show("wardrobe", window)


func open_job() -> void:
	_show("job", JobWindow.new())


## Opens the tools for a new test hero, once the world has faded in.
func _welcome_tester() -> void:
	await get_tree().create_timer(0.8).timeout
	if is_inside_tree() and _window == null:
		open_test()


func open_test() -> void:
	_show("test", TestWindow.new())


func open_upgrade(scroll_id: String) -> void:
	var window: UpgradeWindow = UpgradeWindow.new()
	window.scroll_id = scroll_id
	_show("upgrade", window)


func _panel(heading: String, text: String, options: Array) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var column: VBoxContainer = UiTheme.column(10)
	panel.add_child(column)
	column.add_child(UiTheme.label(heading, 28))
	if text != "":
		column.add_child(UiTheme.wrapped(text, 340, 16))
	for option: Array in options:
		column.add_child(UiTheme.button(option[0], option[1], 240))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.ready.connect(func() -> void: UiTheme.focus_first(column))
	return panel


func _open_pause() -> void:
	var options: Array = [["Resume", close_all]]
	if TestBench.active(Game.hero):
		options.append(["Test tools", open_test])
	options.append_array([
		["Play with friends", open_party],
		["Settings", func() -> void: _show("settings", SettingsWindow.new())],
		["Exit to title", func() -> void:
			Game.save()
			quit_requested.emit()],
	])
	_show("pause", _panel("Paused", "", options))


func _on_died(lost_exp: int, lost_item: String) -> void:
	var text: String = "You wake to the sound of someone calling your name."
	if Game.hero.permadeath:
		text = "%s's story ends here, at level %d." % [Game.hero.name, Game.hero.level]
	elif lost_exp > 0:
		text += "\nYou lost %d EXP." % lost_exp
	if lost_item != "" and not Game.hero.permadeath:
		text += "\nYou dropped your %s." % lost_item
	if world.in_company() and world.run == null and not Game.hero.permadeath:
		text += "\nA friend who stays beside you can help you up, and then nothing is lost."
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree() or not Game.player.dead:
		return
	if world.run != null and not Game.hero.permadeath:
		_fell_in_dungeon()
		return
	if Game.hero.permadeath:
		_show("death", _panel("Fallen", text, [["Return to title", func() -> void: quit_requested.emit()]]))
		return
	_show("death", _panel("You fainted", text, [["Return to town", func() -> void:
		close_all()
		world.revive()]]))
