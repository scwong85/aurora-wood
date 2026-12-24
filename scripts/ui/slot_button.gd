class_name SlotButton
extends Button
## Square slot showing an icon, a stack count and an optional key hint.
## Skills and potions can be dragged onto hotbar slots with the mouse.

var payload: Dictionary = {}  # {"kind": "skill"|"item", "id": String}
var accepts: String = ""  # payload kind this slot takes when something is dropped on it
var on_drop: Callable = Callable()
var _icon: TextureRect = null
var _count: Label = UiTheme.label("", 13, Color.WHITE, true)
var _hint: Label = UiTheme.label("", 11, Color("ffe9a8"), true)
var _shade: ColorRect = ColorRect.new()


func _init(side: float = 48.0) -> void:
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
	_count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 3)
	_count.grow_horizontal = GROW_DIRECTION_BEGIN
	_count.grow_vertical = GROW_DIRECTION_BEGIN
	_hint.position = Vector2(4, -2)


func show_icon(art: String, tint: Color, amount: String = "", border: Color = Color.WHITE) -> void:
	if _icon != null:
		_icon.queue_free()
		_icon = null
	self_modulate = border
	_count.text = amount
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


func show_item(item: Dictionary) -> void:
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
	tooltip_text = ItemFactory.display_name(item) + "\n" + ItemFactory.describe(item)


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
