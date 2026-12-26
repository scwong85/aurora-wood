class_name FxBase
extends DrawBatch
## Life cycle and drawing helpers shared by every effect shape. See Fx.

const ARC_STEPS: int = 20
## Seconds between two drawings. Nobody sees more than sixty a second, and friends' effects only stand in the background.
const REDRAW: float = 1.0 / 75.0
const REDRAW_FRIEND: float = 1.0 / 32.0

## On while the effects of a friend are being made.
static var for_friend: bool = false

static var _glow: Texture2D = null
static var _add: CanvasItemMaterial = null

var recipe: Dictionary = {}
var _shape: StringName = &""
var follow: Node2D = null
var tint: Color = Color.WHITE
var core: Color = Color.WHITE
var edge: Color = Color.BLACK
var life: float = 0.4
var loop: bool = false
## Set by the owner of a looping layer to let it fade out and free itself.
var ending: bool = false
var _time: float = 0.0
var _fade: float = 1.0
var _offset: Vector2 = Vector2.ZERO
var _friend: bool = false
var _since: float = 1.0
var _seeds: PackedFloat32Array = PackedFloat32Array()


static func full() -> bool:
	return bool(Settings.get_value("full_effects"))


func setup(data: Dictionary, base: Color) -> void:
	recipe = data
	_friend = for_friend
	_shape = "_shape_" + str(data["shape"])
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tint = Color(str(data["c"])) if data.has("c") else base
	core = Color(str(data.get("core", "ffffff")))
	edge = Color(str(data["edge"])) if data.has("edge") else tint.darkened(0.45)
	life = float(data.get("life", 0.4))
	loop = bool(data.get("loop", false))
	_time = -float(data.get("delay", 0.0))
	for i: int in 64:
		_seeds.append(randf())
	if data.get("add", false):
		if _add == null:
			_add = CanvasItemMaterial.new()
			_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _add
	z_index = int(data.get("z", 0))
	visible = _time >= 0.0


func attach(node: Node2D, offset: Vector2) -> void:
	follow = node
	_offset = offset
	global_position = node.global_position + offset


func _process(delta: float) -> void:
	_time += delta
	visible = _time >= 0.0
	if is_instance_valid(follow):
		global_position = follow.global_position + _offset
	if ending:
		_fade -= delta * 4.0
	if _fade <= 0.0 or (not loop and _time >= life):
		queue_free()
		return
	_since += delta
	if visible and _since >= (REDRAW_FRIEND if _friend else REDRAW):
		_since = 0.0
		queue_redraw()


func _draw() -> void:
	if _time >= 0.0:
		call(_shape, clampf(_time / life, 0.0, 1.0))
		_flush()


# --- Helpers ----------------------------------------------------------------------------------

func _n(key: String, fallback: float) -> float:
	return float(recipe.get(key, fallback))


func _count(fallback: int) -> int:
	var amount: int = int(recipe.get("n", fallback))
	return amount if full() and not (_friend and _shape == &"_shape_motes") else maxi(1, ceili(amount * 0.5))


## 0 to 1 number that stays the same for this layer's whole life.
func _r(index: int) -> float:
	return _seeds[index % _seeds.size()]


static func _out(p: float) -> float:
	return 1.0 - pow(1.0 - clampf(p, 0.0, 1.0), 3.0)


static func _in(p: float) -> float:
	return pow(clampf(p, 0.0, 1.0), 2.0)


## Fades in, stays, then fades out. Loops never fade by themselves.
func _presence(rise: float = 0.2, fall: float = 0.3) -> float:
	var level: float = clampf(_time / rise, 0.0, 1.0)
	return (level if loop else minf(level, clampf((life - _time) / fall, 0.0, 1.0))) * _fade


static func _polar(degrees: float, radius: float, squash: float = 1.0) -> Vector2:
	return Vector2(cos(deg_to_rad(degrees)) * radius, sin(deg_to_rad(degrees)) * radius * squash)


## A tapered arc in three tones: dark rim, colour, bright heart.
func _arc_blade(radius: float, width: float, from: float, to: float, squash: float, alpha: float, shift: Vector2 = Vector2.ZERO) -> void:
	if absf(to - from) < 1.0 or alpha <= 0.0:
		return
	var ways: PackedVector2Array = PackedVector2Array()
	var bodies: PackedFloat32Array = PackedFloat32Array()
	for i: int in ARC_STEPS + 1:
		var u: float = i / float(ARC_STEPS)
		var angle: float = deg_to_rad(lerpf(from, to, u))
		ways.append(Vector2(cos(angle), sin(angle) * squash))
		# Thickest near the leading end, like a real swing.
		bodies.append(pow(sin(PI * pow(u, 1.5)), 0.8))
	for tone: Array in [[edge, 1.0, 2.5, 0.75], [tint, 1.0, 0.0, 1.0], [core, 0.5, -width * 0.08, 1.0]]:
		var outer: PackedVector2Array = PackedVector2Array()
		var inner: PackedVector2Array = PackedVector2Array()
		var reach: float = radius + float(tone[2])
		var full_width: float = width * float(tone[1]) + float(tone[2]) * 2.0
		for i: int in ARC_STEPS + 1:
			outer.append(shift + ways[i] * reach)
			inner.append(shift + ways[i] * maxf(reach - full_width * bodies[i], 0.0))
		_strip(outer, inner, Color(tone[0], alpha * float(tone[3])))


func _needle(from: Vector2, to: Vector2, width: float, color: Color, belly: float = 0.5) -> void:
	var side: Vector2 = (to - from).orthogonal().normalized() * width * 0.5
	var middle: Vector2 = from.lerp(to, belly)
	_put(PackedVector2Array([from, middle + side, middle - side, middle + side, to, middle - side]), color)


func _glint(point: Vector2, size: float, color: Color) -> void:
	_needle(point - Vector2(size, 0), point + Vector2(size, 0), size * 0.32, color)
	_needle(point - Vector2(0, size), point + Vector2(0, size), size * 0.32, color)


func _halo(point: Vector2, size: Vector2, color: Color) -> void:
	if _glow == null:
		_glow = load("res://assets/sprites/fx/glow.png")
	var place: Transform2D = _at
	_flush()  # keeps the drawing order
	draw_set_transform_matrix(place)
	draw_texture_rect(_glow, Rect2(point - size * 0.5, size), false, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_at = place


## A floating sword. `angle` is where the tip points.
func _sword(point: Vector2, angle: float, length: float, alpha: float, squash: float = 1.0) -> void:
	_place(point, deg_to_rad(angle), Vector2(1.0, squash))
	var w: float = length * 0.105
	var blade: PackedVector2Array = [Vector2(0, -w), Vector2(length * 0.8, -w * 0.85), Vector2(length, 0), Vector2(length * 0.8, w * 0.85), Vector2(0, w)]
	var rim: PackedVector2Array = [Vector2(-3, -w - 2.5), Vector2(length * 0.82, -w * 0.85 - 2.5), Vector2(length + 5, 0), Vector2(length * 0.82, w * 0.85 + 2.5), Vector2(-3, w + 2.5)]
	_fan(rim, Color(edge, alpha))
	_fan(blade, Color(core, alpha))
	_fan([Vector2(0, 0), Vector2(length, 0), Vector2(length * 0.8, w * 0.85), Vector2(0, w)], Color(tint.lightened(0.25), alpha))
	_box(Rect2(-length * 0.2, -2.5, length * 0.2, 5), Color(edge, alpha))
	_box(Rect2(-3.5, -w * 2.2, 5.5, w * 4.4), Color(tint, alpha))
	_circle(Vector2(-length * 0.21, 0), 3.0, Color(tint, alpha))
	_place(Vector2.ZERO)


## A filled shape with a dark rim, like the rest of the game's art.
func _solid(points: PackedVector2Array, color: Color, alpha: float, rim: float = 2.5) -> void:
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in points:
		middle += point / points.size()
	var outer: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		outer.append(point + (point - middle).normalized() * rim)
	_fan(outer, Color(edge, alpha))
	_fan(points, Color(color, alpha))


## One tongue of fire standing on `foot`.
func _tongue(foot: Vector2, width: float, height: float, sway: float, alpha: float) -> void:
	for tone: Array in [[edge, 1.0, 3.0], [tint, 1.0, 0.0], [core, 0.5, 0.0]]:
		var left: PackedVector2Array = PackedVector2Array()
		var right: PackedVector2Array = PackedVector2Array()
		for i: int in 8:
			var u: float = i / 7.0
			var half: float = (width * 0.5 * float(tone[1]) + float(tone[2])) * sin(PI * (0.28 + 0.72 * u)) * (1.0 - u * 0.25)
			var middle: Vector2 = foot + Vector2(sway * u * u, -(height * float(tone[1]) + float(tone[2])) * u)
			left.append(middle - Vector2(half, 0))
			right.append(middle + Vector2(half, 0))
		_strip(left, right, Color(tone[0], alpha))


## Things that fly, fall or circle. `size` is the length, and the tip points along `angle`.
func _thing(kind: String, point: Vector2, angle: float, size: float, alpha: float) -> void:
	if kind == "sword":
		_sword(point - _polar(angle, size), angle, size, alpha)
		return
	_place(point, deg_to_rad(angle))
	var s: float = size
	match kind:
		"arrow":
			_line(Vector2(-s, 0), Vector2(-s * 0.2, 0), Color(edge, alpha), 5.0)
			_line(Vector2(-s, 0), Vector2(-s * 0.2, 0), Color(core, alpha), 2.0)
			_solid([Vector2(0, 0), Vector2(-s * 0.32, -s * 0.13), Vector2(-s * 0.22, 0), Vector2(-s * 0.32, s * 0.13)], tint, alpha)
			for side: float in [-1.0, 1.0]:
				_fan([Vector2(-s * 0.72, 0), Vector2(-s * 0.9, side * s * 0.13), Vector2(-s * 1.08, side * s * 0.13), Vector2(-s * 0.94, 0)], Color(tint, alpha))
		"fletching":
			_at = Transform2D(deg_to_rad(angle), point - _polar(angle, s * 0.5))
			_fletching(s, _time * 9.0 + point.x, tint, Color(str(recipe.get("c2", tint.to_html(false)))), edge, alpha)
		"great_arrow":
			_line(Vector2(-s, 0), Vector2(-s * 0.2, 0), Color(edge, alpha), s * 0.05)
			_line(Vector2(-s, 0), Vector2(-s * 0.2, 0), Color(core, alpha), s * 0.022)
			_solid([Vector2(0, 0), Vector2(-s * 0.3, -s * 0.12), Vector2(-s * 0.2, 0), Vector2(-s * 0.3, s * 0.12)], tint, alpha, 4.0)
			_fan([Vector2(-s * 0.03, 0), Vector2(-s * 0.27, -s * 0.09), Vector2(-s * 0.2, 0)], Color(core, alpha))
			_at = Transform2D(deg_to_rad(angle), point - _polar(angle, s * 0.82))
			_fletching(s * 0.5, _time * 14.0, tint, Color(str(recipe.get("c2", tint.to_html(false)))), edge, alpha)
		"dart":
			_solid([Vector2(0, 0), Vector2(-s * 0.3, -s * 0.12), Vector2(-s, -s * 0.07), Vector2(-s, s * 0.07), Vector2(-s * 0.3, s * 0.12)], tint, alpha)
			_needle(Vector2(-s * 0.95, 0), Vector2(-s * 0.05, 0), s * 0.12, Color(core, alpha), 0.8)
		"spear":
			_line(Vector2(-s, 0), Vector2(-s * 0.25, 0), Color(edge, alpha), 7.0)
			_line(Vector2(-s, 0), Vector2(-s * 0.25, 0), Color(tint, alpha), 3.5)
			_solid([Vector2(0, 0), Vector2(-s * 0.2, -s * 0.09), Vector2(-s * 0.36, 0), Vector2(-s * 0.2, s * 0.09)], core, alpha)
		"star":
			var points: PackedVector2Array = PackedVector2Array()
			for i: int in 8:
				points.append(_polar(i * 45.0, s * (0.5 if i % 2 == 0 else 0.17)))
			_solid(points, tint, alpha)
			_circle(Vector2.ZERO, s * 0.09, Color(core, alpha))
		"shard":
			_solid([Vector2(0, 0), Vector2(-s * 0.35, -s * 0.2), Vector2(-s, 0), Vector2(-s * 0.35, s * 0.2)], tint, alpha)
			_fan([Vector2(-s * 0.05, 0), Vector2(-s * 0.35, -s * 0.18), Vector2(-s * 0.95, 0)], Color(core, alpha * 0.85))
		"moon":
			_arc_blade(s * 0.5, s * 0.3, -110.0, 110.0, 1.0, alpha)
		"feather":
			_solid([Vector2(0, 0), Vector2(-s * 0.4, -s * 0.2), Vector2(-s * 0.9, -s * 0.12), Vector2(-s, 0), Vector2(-s * 0.4, s * 0.12)], tint, alpha, 1.5)
			_line(Vector2(-s * 1.15, 0), Vector2(-s * 0.1, 0), Color(core, alpha), 1.5)
		"orb":
			for i: int in 5:
				var u: float = 1.0 - i / 5.0
				_circle(Vector2(-s * 0.42 * i, sin(_time * 30.0 + i) * s * 0.06 * i), s * 0.5 * u + 2.5, Color(edge, alpha * 0.55 * u))
				_circle(Vector2(-s * 0.42 * i, sin(_time * 30.0 + i) * s * 0.06 * i), s * 0.5 * u, Color(tint, alpha * u))
			_circle(Vector2(s * 0.05, 0), s * 0.3, Color(core, alpha))
		"bubble":
			_circle(Vector2.ZERO, s * 0.5 + 2.5, Color(edge, alpha))
			_circle(Vector2.ZERO, s * 0.5, Color(tint, alpha))
			_circle(Vector2.ZERO, s * 0.36, Color(tint.lightened(0.45), alpha))
			_circle(Vector2(-s * 0.16, -s * 0.18), s * 0.1, Color(core, alpha))
		"glob":
			_solid([Vector2(s * 0.5, s * 0.05), Vector2(s * 0.3, -s * 0.34), Vector2(-s * 0.1, -s * 0.46), Vector2(-s * 0.46, -s * 0.16), Vector2(-s * 0.4, s * 0.28), Vector2(0, s * 0.44), Vector2(s * 0.36, s * 0.34)], tint, alpha)
			_circle(Vector2(-s * 0.12, -s * 0.14), s * 0.12, Color(core, alpha * 0.8))
		"flame":
			_tongue(Vector2(0, s * 0.5), s * 0.72, s * 1.15, sin(_time * 11.0) * s * 0.18, alpha)
		"note":
			_box(Rect2(s * 0.08, -s * 0.62, s * 0.2, s * 0.86), Color(edge, alpha))
			_solid([Vector2(s * 0.26, s * 0.22), Vector2(s * 0.02, s * 0.02), Vector2(-s * 0.3, s * 0.12), Vector2(-s * 0.34, s * 0.36), Vector2(-s * 0.04, s * 0.46)], tint, alpha)
			_solid([Vector2(s * 0.14, -s * 0.62), Vector2(s * 0.5, -s * 0.4), Vector2(s * 0.46, -s * 0.16), Vector2(s * 0.14, -s * 0.36)], tint, alpha)
		"page":
			_solid([Vector2(s * 0.42, -s * 0.3), Vector2(-s * 0.3, -s * 0.48), Vector2(-s * 0.42, s * 0.3), Vector2(s * 0.3, s * 0.48)], tint, alpha)
			for i: int in 3:
				_line(Vector2(-s * 0.26, -s * 0.2 + i * s * 0.18), Vector2(s * 0.24, -s * 0.08 + i * s * 0.18), Color(edge, alpha * 0.8), 1.5)
		"rune":
			_solid([Vector2(s * 0.55, 0), Vector2(0, -s * 0.42), Vector2(-s * 0.55, 0), Vector2(0, s * 0.42)], tint, alpha)
			_line(Vector2(-s * 0.22, 0), Vector2(s * 0.22, 0), Color(core, alpha), 2.0)
			_line(Vector2(0, -s * 0.18), Vector2(0, s * 0.18), Color(core, alpha), 2.0)
		"rock":
			_solid([Vector2(s * 0.5, 0), Vector2(s * 0.2, -s * 0.42), Vector2(-s * 0.3, -s * 0.36), Vector2(-s * 0.5, s * 0.1), Vector2(-s * 0.1, s * 0.45), Vector2(s * 0.36, s * 0.3)], tint, alpha)
			_fan([Vector2(s * 0.3, -s * 0.05), Vector2(s * 0.1, -s * 0.32), Vector2(-s * 0.25, -s * 0.26), Vector2(-s * 0.1, 0)], Color(core, alpha * 0.6))
	_place(Vector2.ZERO)
