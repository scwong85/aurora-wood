class_name SlotButton
extends Button
## Square slot showing an icon, a stack count and an optional key hint.
## Skills and potions can be dragged onto hotbar slots with the mouse.

var _shown: Dictionary = {}
var _compares: bool = true  # whether the tooltip compares the item with what is worn
var payload: Dictionary = {}  # {"kind": "skill"|"item", "id": String}
var accepts: String = ""  # payload kind this slot takes when something is dropped on it
var on_drop: Callable = Callable()
var _icon: TextureRect = null
var _rank: int = 0
var _dots: Control = Control.new()
var _count: Label = UiTheme.label("", 13, Color.WHITE, true)
var _hint: Label = UiTheme.label("", 11, Color("ffe9a8"), true)
var _shade: ColorRect = ColorRect.new()


func _init(side: float = 0.0) -> void:
	if side <= 0.0:
		side = UiTheme.slot_side()
	mouse_filter = MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(side, side)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, UiTheme.box("slot" if state != "hover" else "slot_hover", 10, 0))
	_shade.color = Color(0.1, 0.08, 0.1, 0.6)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.visible = false
	for node: Label in [_count, _hint]:
		node.mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_child(_shade)
	add_child(_count)
	add_child(_hint)
	_dots.mouse_filter = MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_rank)
	add_child(_dots)
	_count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 3)
	_count.grow_horizontal = GROW_DIRECTION_BEGIN
	_count.grow_vertical = GROW_DIRECTION_BEGIN
	_hint.position = Vector2(4, -2)


func show_icon(art: String, tint: Color, amount: String = "", border: Color = Color.WHITE) -> void:
	if _icon != null:
		_icon.queue_free()
		_icon = null
	self_modulate = border
	_rank = 0
	_dots.queue_redraw()
	_count.text = amount
	_count.add_theme_color_override("font_color", Color.WHITE)
	if art == "":
		return
	_icon = UiTheme.icon(art, tint, 0)
	add_child(_icon)
	move_child(_icon, 0)
	_icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)


## Skills have a full-colour picture of their own, framed in their job's style.
func show_skill(skill: Dictionary, amount: String = "", border: Color = Color.WHITE) -> void:
	var own: String = "../skills/" + str(skill["id"])
	if not ResourceLoader.exists("res://assets/ui/skills/%s.png" % skill["id"]):
		show_icon(str(skill["icon"]), Color(str(skill["tint"])), amount, border)
		return
	show_icon(own, Color.WHITE, amount, border)
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)


func show_item(item: Dictionary, compare: bool = true) -> void:
	_shown = item
	_compares = compare
	if item.is_empty():
		show_icon("", Color.WHITE)
		tooltip_text = ""
		return
	var def: Dictionary = DB.item(str(item["id"]))
	var qty: int = int(item.get("qty", 1))
	var rarity: String = str(def.get("rarity", "common"))
	show_icon(str(def["icon"]), Color(str(def.get("tint", "ffffff"))), str(qty) if qty > 1 else "",
		Color.WHITE if rarity == "common" else ItemFactory.rarity_color(str(item["id"])))
	GearSprite.paint_icon(_icon, def)
	if int(item.get("ups", 0)) > 0:  # scrolls that worked
		_count.text = "+%d" % int(item["ups"])
		_count.add_theme_color_override("font_color", UiTheme.ADDED_LIGHT)
	_rank = ["common", "uncommon", "rare", "unique"].find(rarity)
	_dots.queue_redraw()
	tooltip_text = ItemFactory.display_name(item) + "\n" + ItemFactory.describe(item, compare)


func _make_custom_tooltip(_for_text: String) -> Object:
	return gear_tip(_shown, _compares)


## A tooltip with colours for what is better, worse or added by upgrades. Null for the plain one.
static func gear_tip(item: Dictionary, compare: bool = true) -> Control:
	if item.is_empty() or DB.item(str(item["id"])).get("tab", "") != "equip":
		return null
	return UiTheme.rich(ItemFactory.display_name(item) + "\n" + ItemFactory.describe(item, compare, true), 360, 15)


## Dots for rarity, for eyes that cannot tell the frames apart.
func _draw_rank() -> void:
	if _icon == null or not Settings.get_value("safe_colors"):
		return
	for i: int in _rank:
		var at: Vector2 = Vector2(size.x - 8.0 - i * 8.0, 8.0)
		_dots.draw_circle(at, 4.0, Color("3a2a22"), true, -1.0, true)
		_dots.draw_circle(at, 2.5, Color.WHITE, true, -1.0, true)


## Passive skills sit in a round frame, so they are told apart from skills with a button by shape alone.
func make_round() -> void:
	var half: int = int(custom_minimum_size.x * 0.5)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var ring: StyleBoxFlat = StyleBoxFlat.new()
		ring.set_corner_radius_all(half)
		ring.set_border_width_all(3 if state != "focus" else 4)
		ring.bg_color = Color("efe0bd") if state != "focus" else Color.TRANSPARENT
		ring.border_color = Color("7a5a3c") if state != "focus" else Color("ffcf6b")
		add_theme_stylebox_override(state, ring)
	if _icon == null:
		return
	var disc: Panel = Panel.new()
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.set_corner_radius_all(half)
	shape.bg_color = Color("efe0bd")
	disc.add_theme_stylebox_override("panel", shape)
	disc.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(disc)
	move_child(disc, 0)
	disc.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	_icon.reparent(disc)
	_icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, -2)


func set_hint(text: String) -> void:
	_hint.text = text


func dim(amount: float) -> void:
	_shade.visible = amount > 0.0
	_shade.position = Vector2(4, 4 + (size.y - 8) * (1.0 - amount))
	_shade.size = Vector2(size.x - 8, (size.y - 8) * amount)


func _get_drag_data(_at: Vector2) -> Variant:
	if payload.is_empty():
		return null
	if _icon != null:
		var preview: TextureRect = UiTheme.icon("coin", _icon.modulate, 40)
		preview.texture = _icon.texture
		preview.material = _icon.material
		set_drag_preview(preview)
	return payload


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and accepts != "" and data.get("kind", "") == accepts


func _drop_data(_at: Vector2, data: Variant) -> void:
	on_drop.call(data["id"])
