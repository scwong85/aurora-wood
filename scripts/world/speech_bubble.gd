class_name SpeechBubble
extends Node2D
## A few words above a hero's head.

const SECONDS: float = 3.0
const PAD: Vector2 = Vector2(10, 6)

var text: String = ""
var _font: Font = load("res://assets/fonts/fredoka-600.woff2")


func _ready() -> void:
	z_index = 12
	position = Vector2(0, -92)
	scale = Vector2.ONE * 0.4
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var letters: int = UiTheme.sized(15)
	var room: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
	var box: Rect2 = Rect2(-room * 0.5 - PAD - Vector2(0, room.y * 0.5), room + PAD * 2.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiTheme.CREAM
	style.border_color = UiTheme.INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	var tip: PackedVector2Array = [Vector2(-7, box.end.y - 2), Vector2(7, box.end.y - 2), Vector2(0, box.end.y + 9)]
	draw_style_box(style, box)
	draw_colored_polygon(tip, UiTheme.CREAM)
	draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), UiTheme.INK, 2.0, true)
	draw_string(_font, Vector2(-room.x * 0.5, box.position.y + PAD.y + _font.get_ascent(letters)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, UiTheme.INK)
