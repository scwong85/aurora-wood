extends Node
## User options and input bindings. Default bindings live in data/input_defaults.json
## and are registered as InputMap actions at boot, so gameplay code only uses actions.

var path: String = "user://settings.json"
## Bindings that start with this work while the "second set" button is held, so a pad reaches every skill and potion.
const HOLD: String = "hold:"
## Version of the default pad layout. Settings saved with an older one move to the new layout if they never changed it.
const PAD_VERSION: int = 2
const FIRST_LAYOUT: Dictionary = {
	"mount": [], "skill_5": ["btn:7"], "skill_6": [], "skill_7": [], "skill_8": [],
	"item_2": ["axis:4+"], "item_3": [], "item_4": [], "menu_map": [],
}
const STYLES: Dictionary = {
	"xbox": {},
	"playstation": {"btn:0": "Cross", "btn:1": "Circle", "btn:2": "Square", "btn:3": "Triangle", "btn:4": "Share", "btn:6": "Options",
		"btn:9": "L1", "btn:10": "R1", "axis:4+": "L2", "axis:5+": "R2"},
	"nintendo": {"btn:0": "B", "btn:1": "A", "btn:2": "Y", "btn:3": "X", "btn:4": "-", "btn:6": "+",
		"btn:9": "L", "btn:10": "R", "axis:4+": "ZL", "axis:5+": "ZR"},
}
const PAD_NAMES: Dictionary = {
	"btn:0": "A", "btn:1": "B", "btn:2": "X", "btn:3": "Y", "btn:4": "Back", "btn:6": "Start", "btn:7": "L3",
	"btn:8": "R3", "btn:9": "LB", "btn:10": "RB", "btn:11": "D-Up", "btn:12": "D-Down", "btn:13": "D-Left",
	"btn:14": "D-Right", "axis:0-": "L-Stick Left", "axis:0+": "L-Stick Right", "axis:1-": "L-Stick Up",
	"axis:1+": "L-Stick Down", "axis:4+": "LT", "axis:5+": "RT",
	"axis:2-": "R-Stick Left", "axis:2+": "R-Stick Right", "axis:3-": "R-Stick Up", "axis:3+": "R-Stick Down",
}

var values: Dictionary = {
	"music": 0.7, "sfx": 0.8, "auto_pickup": true, "auto_hp": 0.0, "auto_mp": 0.0, "damage_numbers": true,
	"minimap": true, "show_fps": false, "instant_dialogue": false, "screen_shake": true, "full_effects": true, "fullscreen": false,
	"text_scale": 1.0, "safe_colors": false, "calm_scenery": false, "fewer_flashes": false, "game_speed": 1.0,
	"pad_style": "auto", "pad_swap_confirm": false, "rumble": 0.6, "stick_deadzone": 0.4,
	"touch_controls": "auto", "touch_size": 1.0, "touch_opacity": 0.8, "touch_swap": false,
	"relay": "", "show_done_quests": false,
	"direct": false,
	"save_place": "",  # web only: "folder" or "browser", once the player has chosen
}
var bindings: Dictionary = {}  # action -> {"keys": [names], "pad": [codes]}
var using_gamepad: bool = false
var using_touch: bool = false
var layer_held: bool = false
var last_pad: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_bindings(false)
	# Phones and tablets start with touch buttons and larger text. Other devices switch over on the first touch.
	using_touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	if using_touch:
		values["text_scale"] = 1.3
	_load()
	apply_bindings()
	apply_window()


func get_value(key: String) -> Variant:
	return values[key]


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	if key == "fullscreen":
		apply_window()
	elif key in ["pad_swap_confirm", "stick_deadzone"]:
		apply_bindings()
	save()
	Events.settings_changed.emit()


func touch_active() -> bool:
	return values["touch_controls"] == "on" or (values["touch_controls"] == "auto" and using_touch)


func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie") or OS.has_feature("web") and not values["fullscreen"]:
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] \
		else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


## Resets both devices, or only "keys" or "pad".
func reset_bindings(persist: bool = true, only: String = "") -> void:
	var kept: Dictionary = bindings.duplicate(true)
	bindings.clear()
	for action: String in DB.input_defaults:
		var source: Dictionary = DB.input_defaults[action]
		bindings[action] = {
			"keys": (source["keys"] as Array).duplicate(), "pad": (source["pad"] as Array).duplicate(),
		}
		if only != "" and kept.has(action):
			var other: String = "keys" if only == "pad" else "pad"
			bindings[action][other] = kept[action][other]
	if persist:
		apply_bindings()
		save()


func apply_bindings() -> void:
	layer_held = false
	for action: String in bindings:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.4)
		InputMap.action_set_deadzone(action, float(values["stick_deadzone"]) if action.begins_with("move_") else 0.4)
		for key: String in bindings[action]["keys"]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = OS.find_keycode_from_string(key)
			InputMap.action_add_event(action, event)
		for code: String in bindings[action]["pad"]:
			if not code.begins_with(HOLD):
				InputMap.action_add_event(action, _pad_event(code))
	# Godot gives its menu actions no pad buttons.
	var swap: bool = values["pad_swap_confirm"]
	for menu: Array in [["ui_accept", JOY_BUTTON_B if swap else JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_A if swap else JOY_BUTTON_B]]:
		for event: InputEvent in InputMap.action_get_events(menu[0]):
			if event is InputEventJoypadButton:
				InputMap.action_erase_event(menu[0], event)
		InputMap.action_add_event(menu[0], _pad_event("btn:%d" % menu[1]))
	Events.settings_changed.emit()


## Holding the second-set button gives other buttons their second action, and takes their first one away meanwhile.
func _swap_layer(on: bool) -> void:
	layer_held = on
	var second: Dictionary = {}  # plain code -> true
	for action: String in bindings:
		for code: String in bindings[action]["pad"]:
			if code.begins_with(HOLD):
				second[code.trim_prefix(HOLD)] = true
	for action: String in bindings:
		var codes: Array = bindings[action]["pad"]
		if action == "pad_layer" or not codes.any(func(code: String) -> bool: return code.begins_with(HOLD) or second.has(code)):
			continue
		if Input.is_action_pressed(action):
			Input.action_release(action)
		for event: InputEvent in InputMap.action_get_events(action):
			if not event is InputEventKey:
				InputMap.action_erase_event(action, event)
		for code: String in codes:
			if code.begins_with(HOLD) and on:
				InputMap.action_add_event(action, _pad_event(code.trim_prefix(HOLD)))
			elif not code.begins_with(HOLD) and not (on and second.has(code)):
				InputMap.action_add_event(action, _pad_event(code))


func _follow_layer(event: InputEvent) -> void:
	for code: String in bindings["pad_layer"]["pad"]:
		var wanted: InputEvent = _pad_event(code)
		var on: bool = layer_held
		if event is InputEventJoypadButton and wanted is InputEventJoypadButton and event.button_index == wanted.button_index:
			on = event.is_pressed()
		elif event is InputEventJoypadMotion and wanted is InputEventJoypadMotion and event.axis == wanted.axis:
			on = event.axis_value * wanted.axis_value > (0.3 if layer_held else 0.5)
		if on != layer_held:
			_swap_layer(on)


static func _pad_event(code: String) -> InputEvent:
	if code.begins_with("btn:"):
		var button: InputEventJoypadButton = InputEventJoypadButton.new()
		button.device = -1
		button.button_index = code.trim_prefix("btn:").to_int() as JoyButton
		return button
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.device = -1
	motion.axis = code.trim_prefix("axis:").to_int() as JoyAxis
	motion.axis_value = -1.0 if code.ends_with("-") else 1.0
	return motion


## Turns a raw event into a binding code: {"kind": "keys"|"pad", "code": String}, or {} if unusable.
static func code_for(event: InputEvent) -> Dictionary:
	if event is InputEventKey and event.is_pressed():
		var key: InputEventKey = event
		var physical: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var text: String = OS.get_keycode_string(physical)
		return {} if text == "" else {"kind": "keys", "code": text}
	if event is InputEventJoypadButton and event.is_pressed():
		return {"kind": "pad", "code": "btn:%d" % (event as InputEventJoypadButton).button_index}
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.7:
		var motion: InputEventJoypadMotion = event
		return {"kind": "pad", "code": "axis:%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"]}
	return {}


## Binds a code to an action, taking it away from any action that had it. Returns the action that lost it.
## On a pad the two actions swap, and an action on both a stick and a button only changes the one of that kind.
func rebind(action: String, kind: String, code: String) -> String:
	var stolen: String = ""
	var old: Array = (bindings[action][kind] as Array).duplicate()
	var same: Array = old if old.size() < 2 else old.filter(func(had: String) -> bool: return had.begins_with(code.get_slice(":", 0)))
	for other: String in bindings:
		var codes: Array = bindings[other][kind]
		if other != action and code in codes:
			codes.erase(code)
			stolen = other
			if kind == "pad" and not same.is_empty() and not (other == "pad_layer" and str(same[0]).begins_with(HOLD)):
				codes.append(same[0])
	bindings[action][kind] = [code]
	if kind == "pad":
		for had: String in old:
			if had not in same and had != code:
				bindings[action][kind].append(had)
	apply_bindings()
	save()
	return stolen


func clear_binding(action: String, kind: String) -> void:
	bindings[action][kind] = []
	apply_bindings()
	save()


## Puts walking and climbing on the left or the right stick. The D-pad always works too.
func move_with_stick(right: bool) -> void:
	var axes: Dictionary = {"move_left": "0-", "move_right": "0+", "move_up": "1-", "move_down": "1+"}
	for action: String in axes:
		var code: String = str(axes[action])
		rebind(action, "pad", "axis:%d%s" % [code.to_int() + (2 if right else 0), code.right(1)])


func pad_style() -> String:
	if values["pad_style"] != "auto":
		return values["pad_style"]
	var pad: String = Input.get_joy_name(last_pad).to_lower()
	for words: Array in [["playstation", ["ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "playstation"]], ["nintendo", ["nintendo", "switch", "joy-con"]]]:
		if (words[1] as Array).any(func(word: String) -> bool: return word in pad):
			return words[0]
	return "xbox"


## The button's name as printed on this kind of pad, such as "LT+X".
func pad_name(code: String) -> String:
	if code.begins_with(HOLD):
		var layer: Array = bindings["pad_layer"]["pad"]
		return ("?" if layer.is_empty() else pad_name(layer[0])) + "+" + pad_name(code.trim_prefix(HOLD))
	var usual: String = str(PAD_NAMES.get(code, "Button " + code.trim_prefix("btn:")))
	return str((STYLES.get(pad_style(), {}) as Dictionary).get(code, usual))


func rumble(strength: float, seconds: float) -> void:
	var power: float = clampf(strength, 0.0, 1.0) * float(values["rumble"])
	if using_gamepad and power > 0.02:
		Input.start_joy_vibration(last_pad, power, power * 0.6, seconds)


func glyph(action: String) -> String:
	if using_touch and touch_active():
		return ""  # the button is on the screen
	var kind: String = "pad" if using_gamepad else "keys"
	var codes: Array = bindings.get(action, {}).get(kind, [])
	if codes.is_empty():
		return ""
	return pad_name(codes[-1]) if using_gamepad else str(codes[0]).replace("Escape", "Esc")


func _input(event: InputEvent) -> void:
	var gamepad: bool = using_gamepad
	var touch: bool = using_touch
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		gamepad = true
		touch = false
		last_pad = event.device
	elif event is InputEventScreenTouch:
		gamepad = false
		touch = true
	elif event is InputEventKey or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION):
		gamepad = false
		touch = false
	if gamepad != using_gamepad or touch != using_touch:
		using_gamepad = gamepad
		using_touch = touch
		Events.input_device_changed.emit(gamepad)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_follow_layer(event)


func save() -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"values": values, "bindings": bindings, "pad_version": PAD_VERSION}, "\t"))


func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var saved: Dictionary = parsed
	for key: String in (saved.get("values", {}) as Dictionary):
		if values.has(key):
			values[key] = saved["values"][key]
	var old: Dictionary = saved.get("bindings", {})
	var defaults: Dictionary = bindings.duplicate(true)
	for action: String in old:
		if bindings.has(action):
			bindings[action] = old[action]
	if int(saved.get("pad_version", 1)) >= PAD_VERSION or old.is_empty():
		return
	var untouched: bool = old.keys().all(func(action: String) -> bool:
		return not defaults.has(action) or old[action]["pad"] == FIRST_LAYOUT.get(action, defaults[action]["pad"]))
	for action: String in bindings:
		if untouched:
			bindings[action]["pad"] = defaults[action]["pad"]
	if not untouched and old.values().any(func(had: Dictionary) -> bool: return defaults["pad_layer"]["pad"][0] in had["pad"]):
		bindings["pad_layer"]["pad"] = []  # their own layout already uses that button
