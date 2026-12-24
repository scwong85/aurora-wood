class_name Vfx
extends Sprite2D
## One-shot 6-frame effect. The sheets are near-white so one sheet serves many tints.

const FPS: float = 18.0
const FRAMES: int = 6
var _time: float = 0.0


func setup(id: String, tint: Color, direction: int, size: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture = load("res://assets/sprites/fx/%s.png" % id)
	hframes = FRAMES
	modulate = tint
	flip_h = direction < 0
	scale = Vector2.ONE * size * 0.75


func _process(delta: float) -> void:
	_time += delta
	var index: int = floori(_time * FPS)
	if index >= FRAMES:
		queue_free()
	else:
		frame = index
