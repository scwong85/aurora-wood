class_name GestureMarks
extends Node2D
## Small pictures that float up from a hero's head during a gesture: hearts, notes, stars, sleep and laughter.

const EVERY: float = 0.55
const LIFE: float = 1.5
const TINTS: Dictionary = {"heart": Color("ff7f9a"), "note": Color("8fd3ff"), "star": Color("ffd257"), "sleep": Color("d9e6ff"), "laugh": Color("ffd257")}

var _kind: String = ""
var _time: float = 0.0


func _ready() -> void:
	z_index = 8
	show_kind(_kind)


func show_kind(kind: String) -> void:
	_kind = kind
	_time = 0.0
	visible = kind != ""
	set_process(visible)


func _process(delta: float) -> void:
	_time += delta
	scale.x = signf((get_parent() as Node2D).scale.x)  # letters and notes are not mirrored
	queue_redraw()


func _draw() -> void:
	if _kind == "":
		return
	for i: int in ceili(LIFE / EVERY) + 1:
		var age: float = _time - (floori(_time / EVERY) - i) * EVERY
		if age > LIFE or age > _time:
			continue
		var share: float = age / LIFE
		var number: int = floori(_time / EVERY) - i
		var low: float = -30.0 if _kind == "sleep" else -64.0
		var spot: Vector2 = Vector2((14.0 if number % 2 == 0 else -14.0) + sin(age * 3.0 + number) * 5.0, low - share * 34.0)
		var size: float = (7.0 + 3.0 * share) * minf(1.0, age * 6.0)
		_picture(spot, size, 1.0 - maxf(0.0, share - 0.6) / 0.4)


func _picture(at: Vector2, size: float, alpha: float) -> void:
	var tint: Color = Color(TINTS[_kind], alpha)
	var ink: Color = Color(Color("3a2a22"), alpha)
	match _kind:
		"heart":
			for part: Array in [[ink, 1.3], [tint, 1.0]]:
				var r: float = size * 0.5 * part[1]
				for side: float in [-0.45, 0.45]:
					draw_circle(at + Vector2(side * size, -size * 0.25), r, part[0])
				draw_colored_polygon([at + Vector2(-r * 1.75, 0), at + Vector2(r * 1.75, 0), at + Vector2(0, r * 2.1)], part[0])
		"star":
			for part: Array in [[ink, 1.35], [tint, 1.0]]:
				var points: PackedVector2Array = []
				for i: int in 10:
					points.append(at + Vector2.from_angle(-PI / 2.0 + i * TAU / 10.0) * size * part[1] * (1.0 if i % 2 == 0 else 0.5))
				draw_colored_polygon(points, part[0])
		"note":
			for part: Array in [[ink, 2.5], [tint, 0.0]]:
				draw_line(at + Vector2(size * 0.4, size * 0.5), at + Vector2(size * 0.4, -size), part[0], 2.0 + part[1])
				draw_line(at + Vector2(size * 0.4, -size), at + Vector2(size * 1.1, -size * 0.5), part[0], 2.5 + part[1])
				draw_circle(at + Vector2(0, size * 0.5), size * 0.45 + part[1] * 0.5, part[0])
		"sleep", "laugh":
			var font: Font = load("res://assets/fonts/fredoka-600.woff2")
			var word: String = "Z" if _kind == "sleep" else "Ha"
			draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_CENTER, -1, roundi(size * 2.0), 5, ink)
			draw_string(font, at, word, HORIZONTAL_ALIGNMENT_CENTER, -1, roundi(size * 2.0), tint)
