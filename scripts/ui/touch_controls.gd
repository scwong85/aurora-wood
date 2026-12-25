class_name TouchControls
extends Control
## On-screen stick and buttons. They press the same input actions as the keyboard, so nothing else knows about them.
## Fingers are read here and not through Button nodes, because those only follow the first finger.

const STICK: float = 92.0
const DEAD: float = 0.32
const INK: Color = Color("3a2a22")
const FACE: Color = Color("fff3d6")
const EDGE: float = 26.0

var ui: GameUi = null
## id -> {"at", "r", and "action" or "call"}
var pads: Dictionary = {}
var home: Vector2 = Vector2.ZERO
var _fingers: Dictionary = {}  # finger -> button id, or "stick"
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _held: Dictionary = {}
var _art: Dictionary = {}  # a drawn texture must stay referenced, or it is gone before the frame is shown
var _font: Font = load("res://assets/fonts/fredoka-600.woff2")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(arrange)
	for changed: Signal in [Events.settings_changed, Events.inventory_changed]:
		changed.connect(arrange)
	Party.changed.connect(arrange)
	for told: Signal in [Events.input_device_changed, Events.map_changed]:
		told.connect(arrange.unbind(1))
	arrange()


## Places everything for the screen size and the chosen button size. Swapping sides mirrors it all.
func arrange() -> void:
	if Game.hero == null:
		return
	var big: float = float(Settings.get_value("touch_size"))
	var corner: Vector2 = size - Vector2(EDGE, EDGE)
	var on_course: bool = Game.world != null and Game.world.course != null
	pads.clear()
	var hit: Vector2 = corner - Vector2(66, 66) * big
	if on_course:
		_pad("jump", hit - Vector2(14, 14) * big, 82.0 * big)
	else:
		_pad("attack", hit, 64.0 * big)
		_pad("jump", hit + Vector2(-152, 12) * big, 54.0 * big)
		for i: int in CharacterData.SKILL_SLOTS:
			# Three close to the thumb, five on a wider arc.
			var angle: float = deg_to_rad(220.0 + i * 29.0) if i < 3 else deg_to_rad(193.0 + (i - 3) * 20.5)
			_pad("skill_%d" % (i + 1), hit + Vector2.from_angle(angle) * (168.0 if i < 3 else 256.0) * big, 42.0 * big)
	home = Vector2(EDGE + STICK * big + 18.0, corner.y - STICK * big - 10.0)
	var from: float = home.x + STICK * big + 24.0
	var to: float = hit.x - (300.0 if not on_course else 110.0) * big
	var step: float = clampf((to - from) / 4.0, 62.0, 84.0)
	for i: int in CharacterData.ITEM_SLOTS:
		_pad("item_%d" % (i + 1), Vector2((from + to) * 0.5 + (i - 1.5) * step, size.y - 78.0), minf(36.0, step * 0.46))
	var side: Vector2 = Vector2(home.x - 40.0, home.y - (STICK + 54.0) * big)
	if not on_course and Game.hero.inventory.count(Player.mount_item()) > 0:
		_pad("mount", side, 34.0)
		side.x += 82.0
	if not Settings.get_value("auto_pickup"):
		_pad("pickup", side, 34.0)
	if Settings.get_value("touch_swap"):
		home.x = size.x - home.x
		for id: String in pads:
			pads[id]["at"].x = size.x - pads[id]["at"].x
	# The menu buttons stay beside the minimap.
	pads["pause"] = {"at": Vector2(size.x - 268.0, 42.0), "r": 30.0, "call": func() -> void: ui._open_pause()}
	pads["menu"] = {"at": Vector2(size.x - 344.0, 42.0), "r": 30.0, "call": func() -> void: ui._toggle("menu_inventory")}
	if Party.together():
		pads["calls"] = {"at": Vector2(size.x - 268.0, 118.0), "r": 30.0, "call": func() -> void: ui.open_calls()}
	queue_redraw()


func _pad(action: String, at: Vector2, radius: float) -> void:
	pads[action] = {"at": at, "r": radius, "action": action}


func active() -> bool:
	return Settings.touch_active() and not Game.world.ui_open and not Game.player.dead


func _process(_delta: float) -> void:
	if Game.world == null or Game.player == null:
		return
	visible = active()
	if not visible:
		if not _fingers.is_empty() or not _held.is_empty():
			let_go()
		return
	modulate.a = float(Settings.get_value("touch_opacity"))
	_offer_talk()
	queue_redraw()


## A button for the portal or villager in reach, so nobody has to push the stick straight up.
func _offer_talk() -> void:
	var near: Node2D = Game.world.interactable_near(Game.player.global_position)
	if near == null or Game.player.is_climbing() or Game.world.input_locked():
		if pads.has("talk") and "talk" not in _fingers.values():
			pads.erase("talk")
		return
	pads["talk"] = {"at": Vector2(size.x * 0.5, size.y - 178.0), "r": 40.0, "action": "move_up",
		"text": World.prompt_for(near)}


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		let_go()


## Releases every finger and action.
func let_go() -> void:
	_fingers.clear()
	_knob = Vector2.ZERO
	for action: String in _held.keys():
		_hold(action, false)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and not touch.canceled:
			if active() and _down(touch.index, touch.position):
				get_viewport().set_input_as_handled()
		elif _fingers.has(touch.index):
			_up(touch.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _fingers.has((event as InputEventScreenDrag).index):
		_drag((event as InputEventScreenDrag).index, (event as InputEventScreenDrag).position)
		get_viewport().set_input_as_handled()


func _down(finger: int, at: Vector2) -> bool:
	var id: String = _pad_at(at)
	if id != "":
		_fingers[finger] = id
		if pads[id].has("call"):
			_fingers.erase(finger)
			(pads[id]["call"] as Callable).call()
		else:
			_hold(str(pads[id]["action"]), true)
		return true
	# The stick starts wherever the thumb lands on its side of the screen.
	var near_side: bool = at.x > size.x * 0.62 if Settings.get_value("touch_swap") else at.x < size.x * 0.38
	if near_side and at.y > size.y * 0.4 and "stick" not in _fingers.values():
		_fingers[finger] = "stick"
		var reach: float = STICK * float(Settings.get_value("touch_size"))
		_origin = at.clamp(Vector2(reach, 0), size - Vector2(reach, reach * 0.7))
		_drag(finger, at)
		return true
	return false


func _up(finger: int) -> void:
	var id: String = _fingers[finger]
	_fingers.erase(finger)
	if id == "stick":
		_knob = Vector2.ZERO
		for action: String in ["move_left", "move_right", "move_up", "move_down"]:
			_hold(action, false)
	elif pads.has(id):
		_hold(str(pads[id]["action"]), false)
	else:
		_hold("move_up" if id == "talk" else id, false)


func _drag(finger: int, at: Vector2) -> void:
	if _fingers[finger] != "stick":
		return
	var reach: float = STICK * float(Settings.get_value("touch_size"))
	_knob = ((at - _origin) / reach).limit_length(1.0)
	_hold("move_left", _knob.x < -DEAD)
	_hold("move_right", _knob.x > DEAD)
	# Up and down need a clear push, so running never climbs or enters by accident.
	_hold("move_up", _knob.y < -0.5 and absf(_knob.y) > absf(_knob.x))
	_hold("move_down", _knob.y > 0.5 and absf(_knob.y) > absf(_knob.x) * 0.8)


func _pad_at(at: Vector2) -> String:
	var best: String = ""
	var closest: float = 1.0
	for id: String in pads:
		var offset: Vector2 = at - pads[id]["at"]
		var wide: float = maxf(float(pads[id]["r"]), _half_width(pads[id]))
		var far: float = Vector2(offset.x / wide, offset.y / float(pads[id]["r"])).length() / 1.12
		if far < closest:
			closest = far
			best = id
	return best


func _half_width(pad: Dictionary) -> float:
	return _font.get_string_size(str(pad["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.sized(20)).x * 0.5 + 34.0 if pad.has("text") else 0.0


func _hold(action: String, on: bool) -> void:
	if on == _held.has(action):
		return
	if on:
		_held[action] = true
		Input.action_press(action)
	else:
		_held.erase(action)
		Input.action_release(action)


# --- Drawing ----------------------------------------------------------------------------------

func _draw() -> void:
	if Game.hero == null or Game.player == null:
		return
	var reach: float = STICK * float(Settings.get_value("touch_size"))
	var middle: Vector2 = _origin if "stick" in _fingers.values() else home
	draw_circle(middle, reach, Color(INK, 0.28), true, -1.0, true)
	draw_arc(middle, reach, 0.0, TAU, 48, Color(FACE, 0.8), 4.0, true)
	for i: int in 4:
		var way: Vector2 = Vector2.from_angle(i * PI * 0.5)
		var tip: Vector2 = middle + way * reach * 0.84
		draw_colored_polygon([tip, tip - way.rotated(0.75) * 13.0, tip - way.rotated(-0.75) * 13.0], Color(FACE, 0.65))
	draw_circle(middle + _knob * reach * 0.72, reach * 0.42, Color(INK, 0.55), true, -1.0, true)
	draw_circle(middle + _knob * reach * 0.72, reach * 0.36, FACE, true, -1.0, true)
	for id: String in pads:
		_draw_pad(id, pads[id])


func _draw_pad(id: String, pad: Dictionary) -> void:
	var at: Vector2 = pad["at"]
	var r: float = pad["r"]
	var down: bool = id in _fingers.values()
	if pad.has("text"):
		var half: float = _half_width(pad)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color("ffe6a8") if down else FACE
		box.border_color = INK
		box.set_border_width_all(4)
		box.set_corner_radius_all(24)
		draw_style_box(box, Rect2(at - Vector2(half, 27), Vector2(half * 2.0, 54)))
		_write(str(pad["text"]), at, UiTheme.sized(20))
		return
	var hero: CharacterData = Game.hero
	var art: String = ""
	var tint: Color = Color.WHITE
	var note: String = ""
	var wait: float = 0.0
	var empty: bool = false
	if id.begins_with("skill_"):
		var slot: int = id.trim_prefix("skill_").to_int() - 1
		note = str(slot + 1)
		var skill: String = hero.skill_keys[slot]
		empty = skill == ""
		if not empty:
			art = "../skills/" + skill
			if not ResourceLoader.exists("res://assets/ui/skills/%s.png" % skill):
				art = str(DB.skills[skill]["icon"])
				tint = Color(str(DB.skills[skill]["tint"]))
			var whole: float = Scaling.value(DB.skills[skill].get("cooldown"), maxi(1, hero.skill_level(skill)))
			wait = clampf(float(Game.player.cooldowns.get(skill, 0.0)) / maxf(0.1, whole), 0.0, 1.0)
	elif id.begins_with("item_"):
		var item: String = hero.item_keys[id.trim_prefix("item_").to_int() - 1]
		empty = item == ""
		if not empty:
			art = str(DB.item(item)["icon"])
			tint = Color(str(DB.item(item)["tint"]))
			note = str(hero.inventory.count(item))
	draw_circle(at, r, Color(INK, 0.3 if empty else 0.85), true, -1.0, true)
	draw_circle(at, r - 4.0, Color(FACE, 0.12) if empty else (Color("ffd98a") if down else FACE), true, -1.0, true)
	match id:
		"attack":
			var weapon: Dictionary = hero.equipment.get("weapon", {})
			art = "sword" if weapon.is_empty() else str(DB.item(str(weapon["id"]))["icon"])
			if not weapon.is_empty():
				tint = Color(str(DB.item(str(weapon["id"])).get("tint", "ffffff")))
		"jump": _chevron(at, r)
		"mount": art = "saddle"
		"pickup": _write("Take", at, 17)
		"pause":
			for x: float in [-7.0, 7.0]:
				draw_rect(Rect2(at + Vector2(x - 3.5, -11), Vector2(7, 22)), INK)
		"menu":
			for y: float in [-9.0, 0.0, 9.0]:
				draw_rect(Rect2(at + Vector2(-12, y - 2.5), Vector2(24, 5)), INK)
		"calls":
			draw_circle(at - Vector2(0, 3), 13.0, INK, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 5), at + Vector2(1, 8), at + Vector2(-10, 16)]), INK)
			for x: float in [-6.0, 0.0, 6.0]:
				draw_circle(at + Vector2(x, -3), 2.0, FACE, true, -1.0, true)
	if art != "":
		var half: float = r * (0.74 if id.begins_with("skill_") else 0.62)
		if not _art.has(art):
			_art[art] = load("res://assets/ui/icons/%s.png" % art)
		draw_texture_rect(_art[art], Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), false, tint)
	if wait > 0.0:
		var shade: PackedVector2Array = [at]
		for i: int in 25:
			shade.append(at + Vector2.from_angle(-PI * 0.5 - TAU * wait * i / 24.0) * (r - 4.0))
		draw_colored_polygon(shade, Color(0.1, 0.08, 0.1, 0.62))
	if note != "" and not empty:
		_write(note, at + Vector2(r, r) * 0.68, 17, true)


func _chevron(at: Vector2, r: float) -> void:
	for y: float in [-0.18, 0.2]:
		draw_polyline([at + Vector2(-0.36, y + 0.14) * r, at + Vector2(0, y - 0.22) * r, at + Vector2(0.36, y + 0.14) * r], INK, r * 0.15, true)


func _write(text: String, middle: Vector2, text_size: int, outlined: bool = false) -> void:
	var wide: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var from: Vector2 = middle + Vector2(-wide * 0.5, text_size * 0.36)
	if outlined:
		draw_string_outline(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 7, INK)
	draw_string(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, FACE if outlined else INK)
