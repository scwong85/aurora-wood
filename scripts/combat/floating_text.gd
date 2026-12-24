class_name FloatingText
extends Node2D
## Damage numbers and small pop-up words.

const LIFE: float = 0.85
var _time: float = 0.0
var _label: Label = Label.new()
var _big: bool = false


func setup(text: String, color: Color, big: bool) -> void:
	_big = big
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_label.text = text
	_label.add_theme_font_size_override("font_size", UiTheme.sized(26 if big else 18))
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color("3a2230"))
	_label.add_theme_constant_override("outline_size", 7)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(200, 34)
	_label.position = Vector2(-100, -34)
	add_child(_label)


func _process(delta: float) -> void:
	_time += delta
	position.y -= delta * 48.0 * (1.0 - _time / LIFE)
	var pop: float = 1.0 + maxf(0.0, 0.12 - _time) * (6.0 if _big else 3.5)
	scale = Vector2(pop, pop)
	modulate.a = clampf((LIFE - _time) / 0.3, 0.0, 1.0)
	if _time >= LIFE:
		queue_free()
