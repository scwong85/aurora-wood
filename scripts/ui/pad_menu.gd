class_name PadMenu
extends Control
## Makes windows and pop-ups work with a controller: keeps the focus inside the open one, repeats held directions,
## turns pages with the triggers, scrolls with the right stick and shows what the focused control says about itself.

const TABS: StringName = &"pad_tabs"
const HINT_HEIGHT: float = 30.0
const DELAY: float = 0.38
const REPEAT: float = 0.09
const SCROLL_SPEED: float = 900.0
const SIDES: Dictionary = {"ui_left": SIDE_LEFT, "ui_right": SIDE_RIGHT, "ui_up": SIDE_TOP, "ui_down": SIDE_BOTTOM}

var _root: Callable = Callable()
var _back_name: Callable = Callable()
var _has_pages: Callable = Callable()
var _held: String = ""
var _wait: float = 0.0
var _triggers: Dictionary = {}
var _focused: Control = null
var _still: float = 0.0
var _hint: Label = UiTheme.label("", 15, UiTheme.CREAM, true)
var _tip: PanelContainer = PanelContainer.new()
var _tip_text: Label = UiTheme.wrapped("", 300, 14)


## `root` gives the open window or null. `back_name` says what the back button does there, or "" for nothing.
static func create(root: Callable, back_name: Callable, has_pages: Callable = func() -> bool: return false) -> PadMenu:
	var made: PadMenu = PadMenu.new()
	made._root = root
	made._back_name = back_name
	made._has_pages = has_pages
	return made


## Height at the bottom of the screen that windows leave free for the hints.
static func room() -> float:
	return HINT_HEIGHT if Settings.using_gamepad else 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	theme = UiTheme.shared()
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 20
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_hint.offset_top = -HINT_HEIGHT
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = Color("2b1d18")
	_hint.add_theme_stylebox_override("normal", plate)
	add_child(_hint)
	_tip.add_theme_stylebox_override("panel", UiTheme.box("card", 12, 10))
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_tip.add_child(_tip_text)
	add_child(_tip)
	_tip.hide()
	_hint.hide()


## The open window, unless it waits for a key itself or a file dialog is in front.
func _window() -> Control:
	var root: Control = _root.call()
	if root == null or not is_instance_valid(root) or root.is_queued_for_deletion() or not get_tree().root.get_embedded_subwindows().is_empty():
		return null
	return null if "busy" in root and root.get("busy") else root


func _process(delta: float) -> void:
	var root: Control = _window()
	var pad: bool = Settings.using_gamepad
	_hint.visible = pad and root != null
	if root == null:
		_tip.hide()
		_held = ""
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null or not (root == focus or root.is_ancestor_of(focus)):
		if pad or SIDES.keys().any(func(way: String) -> bool: return Input.is_action_just_pressed(way)):
			UiTheme.focus_first(root)
			focus = get_viewport().gui_get_focus_owner()
	if pad:
		_hint.text = _hints(root)
		_repeat(focus, delta)
		_scroll(root, focus, delta)
	_show_tip(focus if pad else null, delta)


func _hints(root: Control) -> String:
	var swap: bool = Settings.get_value("pad_swap_confirm")
	var parts: PackedStringArray = ["%s  Select" % Settings.pad_name("btn:1" if swap else "btn:0")]
	if _back_name.call() != "":
		parts.append("%s  %s" % [Settings.pad_name("btn:0" if swap else "btn:1"), _back_name.call()])
	if _has_pages.call():
		parts.append("%s / %s  Menus" % [Settings.pad_name("btn:9"), Settings.pad_name("btn:10")])
	if _tabs(root) != null:
		parts.append("%s / %s  Pages" % [Settings.pad_name("axis:4+"), Settings.pad_name("axis:5+")])
	if _scroller(root, get_viewport().gui_get_focus_owner()) != null:
		parts.append("Right stick  Scroll")
	return "      ".join(parts)


## Pads send one event for a held direction, so long lists need this.
func _repeat(focus: Control, delta: float) -> void:
	var way: String = ""
	for action: String in SIDES:
		if Input.is_action_pressed(action):
			way = action
	if way == "" or way != _held:
		_held = way
		_wait = DELAY
		return
	_wait -= delta
	if _wait > 0.0 or focus == null or (focus is LineEdit and (focus as LineEdit).is_editing()):
		return
	_wait = REPEAT
	var next: Control = focus.find_valid_focus_neighbor(SIDES[way])
	if next != null:
		next.grab_focus()


func _scroll(root: Control, focus: Control, delta: float) -> void:
	var push: Vector2 = Vector2(Input.get_joy_axis(Settings.last_pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(Settings.last_pad, JOY_AXIS_RIGHT_Y))
	if push.length() < 0.25:
		return
	var box: ScrollContainer = _scroller(root, focus)
	if box != null:
		box.scroll_vertical += roundi(push.y * SCROLL_SPEED * delta)
		box.scroll_horizontal += roundi(push.x * SCROLL_SPEED * delta)


## The scrolling list around the focus, or else the first one in the window that has more to show.
func _scroller(root: Control, focus: Control) -> ScrollContainer:
	var node: Node = focus
	while node != null and node != root:
		if node is ScrollContainer and _overflows(node as ScrollContainer):
			return node
		node = node.get_parent()
	for box: ScrollContainer in root.find_children("*", "ScrollContainer", true, false):
		if box.is_visible_in_tree() and _overflows(box):
			return box
	return null


static func _overflows(box: ScrollContainer) -> bool:
	return box.get_v_scroll_bar().max_value > box.get_v_scroll_bar().page + 1.0 or box.get_h_scroll_bar().max_value > box.get_h_scroll_bar().page + 1.0


func _tabs(root: Control) -> Container:
	for row: Node in get_tree().get_nodes_in_group(TABS):
		if root.is_ancestor_of(row) and not row.is_queued_for_deletion():
			return row
	return null


func _input(event: InputEvent) -> void:
	if not event is InputEventJoypadMotion:
		return
	var motion: InputEventJoypadMotion = event
	if motion.axis not in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return
	var down: bool = motion.axis_value > (0.3 if _triggers.get(motion.axis, false) else 0.5)
	if down == _triggers.get(motion.axis, false):
		return
	_triggers[motion.axis] = down
	var root: Control = _window()
	if down and root != null:
		turn_page(root, -1 if motion.axis == JOY_AXIS_TRIGGER_LEFT else 1)


func turn_page(root: Control, step: int) -> void:
	var row: Container = _tabs(root)
	if row == null:
		return
	var buttons: Array = row.get_children().filter(func(node: Node) -> bool: return node is Button and not (node as Button).disabled)
	var now: int = maxi(0, buttons.find_custom(func(button: Button) -> bool: return button.button_pressed))
	if buttons.size() > 1:
		var button: Button = buttons[posmod(now + step, buttons.size())]
		button.grab_focus()
		button.pressed.emit()


func _show_tip(focus: Control, delta: float) -> void:
	if focus != _focused:
		_focused = focus
		_still = 0.0
		_tip.hide()
	_still += delta
	if focus == null or focus.tooltip_text == "" or _still < 0.3 or not focus.is_visible_in_tree():
		_tip.hide()
		return
	_tip_text.text = focus.tooltip_text
	_tip.show()
	_tip.reset_size()
	var spot: Rect2 = focus.get_global_rect()
	var at: Vector2 = Vector2(spot.end.x + 10.0, spot.position.y)
	if at.x + _tip.size.x > size.x - 8.0:
		at.x = spot.position.x - _tip.size.x - 10.0
	_tip.position = at.clamp(Vector2(8, 8), (size - _tip.size - Vector2(8, 8 + HINT_HEIGHT)).max(Vector2(8, 8)))
