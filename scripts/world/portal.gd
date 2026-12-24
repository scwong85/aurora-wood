class_name Portal
extends Node2D
## A glowing gateway. Press Up while standing in it.

var def: Dictionary = {}
var _time: float = 0.0
var _sprite: Sprite2D = Sprite2D.new()
var _label: Label = Label.new()


func _ready() -> void:
	z_index = -3
	_sprite.texture = load("res://assets/sprites/fx/portal.png")
	_sprite.hframes = 6
	_sprite.scale = Vector2(0.6, 0.6)
	_sprite.position.y = -34
	add_child(_sprite)
	_label.text = str(def.get("label", null) if def.get("label") != null else DB.maps[def["map"]]["name"])
	_label.add_theme_font_size_override("font_size", UiTheme.sized(11))
	_label.add_theme_color_override("font_outline_color", Color("33403a"))
	_label.add_theme_constant_override("outline_size", 5)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(140, 16)
	_label.position = Vector2(-70, -88)
	add_child(_label)


func _process(delta: float) -> void:
	_time += delta
	_sprite.frame = floori(_time * 8.0) % 6
