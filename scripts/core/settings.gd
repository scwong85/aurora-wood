extends Node
## User options and input bindings. Default bindings live in data/input_defaults.json
## and are registered as InputMap actions at boot, so gameplay code only uses actions.

var path: String = "user://settings.json"
const PAD_NAMES: Dictionary = {
	"btn:0": "A", "btn:1": "B", "btn:2": "X", "btn:3": "Y", "btn:4": "Back", "btn:6": "Start", "btn:7": "L3",
	"btn:8": "R3", "btn:9": "LB", "btn:10": "RB", "btn:11": "D-Up", "btn:12": "D-Down", "btn:13": "D-Left",
	"btn:14": "D-Right", "axis:0-": "L-Stick Left", "axis:0+": "L-Stick Right", "axis:1-": "L-Stick Up",
	"axis:1+": "L-Stick Down", "axis:4+": "LT", "axis:5+": "RT",
}

var values: Dictionary = {
	"music": 0.7, "sfx": 0.8, "auto_pickup": true, "auto_hp": 0.0, "auto_mp": 0.0, "damage_numbers": true,
	"minimap": true, "show_fps": false, "instant_dialogue": false, "screen_shake": true, "full_effects": true, "fullscreen": false,
	"text_scale": 1.0, "safe_colors": false, "calm_scenery": false, "fewer_flashes": false, "game_speed": 1.0,
	"touch_controls": "auto", "touch_size": 1.0, "touch_opacity": 0.8, "touch_swap": false,
}
var bindings: Dictionary = {}  # action -> {"keys": [names], "pad": [codes]}
var using_gamepad: bool = false
var using_touch: bool = false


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


func reset_bindings(persist: bool = true) -> void:
	bindings.clear()
	for action: String in DB.input_defaults:
		var source: Dictionary = DB.input_defaults[action]
		bindings[action] = {
			"keys": (source["keys"] as Array).duplicate(), "pad": (source["pad"] as Array).duplicate(),
		}
	if persist:
		apply_bindings()
		save()


func apply_bindings() -> void:
	for action: String in bindings:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.4)
		for key: String in bindings[action]["keys"]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = OS.find_keycode_from_string(key)
			InputMap.action_add_event(action, event)
		for code: String in bindings[action]["pad"]:
			InputMap.action_add_event(action, _pad_event(code))
	Events.settings_changed.emit()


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
func rebind(action: String, kind: String, code: String) -> String:
	var stolen: String = ""
	for other: String in bindings:
		var codes: Array = bindings[other][kind]
		if other != action and code in codes:
			codes.erase(code)
			stolen = other
	bindings[action][kind] = [code]
	apply_bindings()
	save()
	return stolen


func glyph(action: String) -> String:
	if using_touch and touch_active():
		return ""  # the button is on the screen
	var kind: String = "pad" if using_gamepad else "keys"
	var codes: Array = bindings.get(action, {}).get(kind, [])
	if codes.is_empty():
		return ""
	return str(PAD_NAMES.get(codes[-1], codes[-1])) if using_gamepad else str(codes[0]).replace("Escape", "Esc")


func _input(event: InputEvent) -> void:
	var gamepad: bool = using_gamepad
	var touch: bool = using_touch
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		gamepad = true
		touch = false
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


func save() -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"values": values, "bindings": bindings}, "\t"))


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
	for action: String in (saved.get("bindings", {}) as Dictionary):
		if bindings.has(action):
			bindings[action] = saved["bindings"][action]
