class_name StatBar
extends Control
## Framed progress bar with a centred caption. The trailing part shows recent loss.

var fill: Color = Color.RED
var ratio: float = 1.0
var trails: bool = true
var _trail: float = 1.0
var _text: Label = UiTheme.label("", 13, Color.WHITE, true)


func _init(color: Color, extent: Vector2) -> void:
	fill = color
	custom_minimum_size = extent
	mouse_filter = MOUSE_FILTER_IGNORE
	_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_text)


func set_value(value: float, maximum: float, caption: String) -> void:
	ratio = clampf(value / maxf(1.0, maximum), 0.0, 1.0)
	_text.text = caption


func _process(delta: float) -> void:
	_trail = maxf(ratio, move_toward(_trail, ratio, delta * 0.5)) if trails else ratio
	queue_redraw()


func _draw() -> void:
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = Color("3a2a22")
	frame.set_corner_radius_all(int(size.y * 0.5))
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	var inner: Rect2 = Rect2(Vector2(3, 3), size - Vector2(6, 6))
	for part: Array in [[_trail, Color("fff0c0")], [ratio, fill]]:
		if float(part[0]) * inner.size.x < 4.0:
			continue
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(int(inner.size.y * 0.5))
		draw_style_box(box, Rect2(inner.position, Vector2(inner.size.x * float(part[0]), inner.size.y)))
	draw_line(inner.position + Vector2(6, 3), inner.position + Vector2(maxf(6.0, inner.size.x * ratio - 6.0), 3), Color(1, 1, 1, 0.35), 2.0)
