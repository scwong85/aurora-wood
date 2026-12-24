class_name SettingsWindow
extends GameWindow
## Options and key rebinding. Also opened from the title screen, without a running game.

var _tab: String = "Options"
var _tabs: HBoxContainer = UiTheme.row(6)
var _content: VBoxContainer = UiTheme.column(6)
var _listening: String = ""
var _pad: bool = false
var _prompt: Label = UiTheme.label("", 15, UiTheme.INK_SOFT)


func _build() -> void:
	set_title("Settings")
	for tab: String in ["Options", "Accessibility", "Touch", "Keyboard", "Gamepad"]:
		var button: Button = UiTheme.button(tab, _open_tab.bind(tab), 100)
		button.toggle_mode = true
		_tabs.add_child(button)
	body.add_child(_tabs)
	body.add_child(UiTheme.scroll(_content, Vector2(600, 400)))
	body.add_child(_prompt)


func _open_tab(tab: String) -> void:
	_tab = tab
	refresh()


func refresh() -> void:
	for button: Button in _tabs.get_children():
		button.set_pressed_no_signal(button.text == _tab)
	_pad = _tab == "Gamepad"
	_prompt.text = "" if _tab not in ["Keyboard", "Gamepad"] else "Choose an action, then press the new key or button."
	rebuild(_content, {"Options": _fill_options, "Accessibility": _fill_accessibility, "Touch": _fill_touch}.get(_tab, _fill_bindings))


func _fill_options() -> void:
	_stepper("Music volume", "music", 0.1)
	_stepper("Sound volume", "sfx", 0.1)
	_stepper("Auto-use HP potion below", "auto_hp", 0.1)
	_stepper("Auto-use MP potion below", "auto_mp", 0.1)
	_toggle("Auto-pickup", "auto_pickup")
	_toggle("Damage numbers", "damage_numbers")
	_toggle("Minimap", "minimap")
	_toggle("Frame rate", "show_fps")
	_toggle("Full skill effects", "full_effects")
	_toggle("Fullscreen", "fullscreen")


func _fill_accessibility() -> void:
	_choice("Text size", "text_scale", [["Normal", 1.0], ["Large", 1.15], ["Larger", 1.3], ["Largest", 1.45]])
	_choice("Game speed", "game_speed", [["Full", 1.0], ["90%", 0.9], ["80%", 0.8], ["70%", 0.7], ["60%", 0.6]])
	_note("A slower game gives more time to dodge, parry and jump.")
	_toggle("Colour-blind friendly colours", "safe_colors")
	_note("Stripes on danger areas, dots for item rarity, and colours that stay apart.")
	_toggle("Calm scenery", "calm_scenery")
	_note("Darkens the background, so heroes, monsters and warnings stand out.")
	_toggle("Fewer flashes", "fewer_flashes")
	_toggle("Screen shake", "screen_shake")
	_toggle("Skip dialogue typing", "instant_dialogue")


func _fill_touch() -> void:
	_choice("Touch buttons", "touch_controls", [["Automatic", "auto"], ["Always", "on"], ["Never", "off"]])
	_note("Automatic shows them once you touch the screen, and hides them when you use a keyboard or gamepad.")
	_choice("Button size", "touch_size", [["Small", 0.85], ["Normal", 1.0], ["Large", 1.15]])
	_choice("Visibility", "touch_opacity", [["Faint", 0.4], ["Light", 0.6], ["Normal", 0.8], ["Solid", 1.0]])
	_toggle("Stick on the right", "touch_swap")
	_toggle("Auto-pickup", "auto_pickup")
	_note("Without auto-pickup there is a Take button above the stick.")


func _note(text: String) -> void:
	_content.add_child(UiTheme.wrapped(text, 540, 14, UiTheme.INK_SOFT))


## Steps through named values. A saved value that is no longer offered counts as the nearest one before it.
func _choice(text: String, key: String, options: Array) -> void:
	var at: int = 0
	for i: int in options.size():
		if options[i][1] == Settings.get_value(key) or (options[i][1] is float and is_equal_approx(options[i][1], float(Settings.get_value(key)))):
			at = i
	var line: HBoxContainer = _line(text)
	var step: Callable = func(way: int) -> void:
		Settings.set_value(key, options[clampi(at + way, 0, options.size() - 1)][1])
		_restyle()
	var value: Label = UiTheme.label(options[at][0], 16)
	value.custom_minimum_size.x = UiTheme.wide(96)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(UiTheme.button("<", step.bind(-1), 44))
	line.add_child(value)
	line.add_child(UiTheme.button(">", step.bind(1), 44))


## Text size and button height may just have changed under this very window.
func _restyle() -> void:
	UiTheme.resize_text(self)
	for button: Button in find_children("*", "Button", true, false):
		if button.text != "":
			button.custom_minimum_size.y = UiTheme.button_height()
	refresh()


func _line(text: String) -> HBoxContainer:
	var line: HBoxContainer = UiTheme.row()
	var name_label: Label = UiTheme.label(text, 16)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name_label)
	_content.add_child(line)
	return line


func _stepper(text: String, key: String, step: float) -> void:
	var line: HBoxContainer = _line(text)
	var value: Label = UiTheme.label("", 16)
	value.custom_minimum_size.x = 60
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var show_value: Callable = func() -> void:
		var number: float = Settings.get_value(key)
		value.text = "Off" if number < 0.01 else "%d%%" % roundi(number * 100.0)
	var change: Callable = func(amount: float) -> void:
		Settings.set_value(key, clampf(snappedf(float(Settings.get_value(key)) + amount, step), 0.0, 1.0))
		show_value.call()
	line.add_child(UiTheme.button("-", change.bind(-step), 44))
	line.add_child(value)
	line.add_child(UiTheme.button("+", change.bind(step), 44))
	show_value.call()


func _toggle(text: String, key: String) -> void:
	var check: CheckButton = CheckButton.new()
	check.text = text
	check.button_pressed = Settings.get_value(key)
	check.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	_content.add_child(check)


func _fill_bindings() -> void:
	var group: String = ""
	for action: String in DB.input_defaults:
		var def: Dictionary = DB.input_defaults[action]
		if def["group"] != group:
			group = def["group"]
			_content.add_child(UiTheme.label(group, 18))
		var codes: Array = Settings.bindings[action]["pad" if _pad else "keys"]
		var names: PackedStringArray = []
		for code: String in codes:
			names.append(str(Settings.PAD_NAMES.get(code, code)) if _pad else code)
		var text: String = "Press..." if _listening == action else (", ".join(names) if not names.is_empty() else "Not set")
		_line(str(def["name"])).add_child(UiTheme.button(text, _listen.bind(action), 170))
	_content.add_child(UiTheme.button("Reset to defaults", func() -> void:
		Settings.reset_bindings()
		refresh()))


func _listen(action: String) -> void:
	_listening = action
	refresh()


func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	var found: Dictionary = Settings.code_for(event)
	if event is InputEventMouseButton and event.is_pressed():
		_listening = ""
		refresh()
	if found.is_empty() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	# Escape on the keyboard page cancels, except when rebinding Pause itself.
	if found["kind"] == ("pad" if _pad else "keys") and not (found["code"] == "Escape" and _listening != "pause"):
		var stolen: String = Settings.rebind(_listening, str(found["kind"]), str(found["code"]))
		if stolen != "":
			_prompt.text = "%s no longer has a key." % DB.input_defaults[stolen]["name"]
	var note: String = _prompt.text
	_listening = ""
	refresh.call_deferred()
	(func() -> void: _prompt.text = note).call_deferred()
