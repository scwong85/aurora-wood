class_name DrawBatch
extends Node2D
## Collects everything a node draws into one list of triangles and sends it once per frame. Each native draw_ call
## makes its own graphics buffer, and an effect can need hundreds, which stutters on slower machines and in browsers.
## Call `_flush` at the end of `_draw`.

const SIDES: int = 20
const ROLLS: int = 16  # steps from one vane to the next

static var _disc: PackedVector2Array = PackedVector2Array()
static var _rings: Dictionary = {}
static var _vanes: Dictionary = {}  # finished fletchings, for each colour and step of their turn

var _at: Transform2D = Transform2D.IDENTITY
var _corners: PackedVector2Array = PackedVector2Array()
var _paints: PackedColorArray = PackedColorArray()


func _flush() -> void:
	_at = Transform2D.IDENTITY
	if _corners.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(), _corners, _paints)
	_corners = PackedVector2Array()
	_paints = PackedColorArray()


## Three corners per triangle, all in one colour.
func _put(corners: PackedVector2Array, color: Color) -> void:
	_corners.append_array(corners if _at == Transform2D.IDENTITY else _at * corners)
	var paint: PackedColorArray = PackedColorArray()
	paint.resize(corners.size())
	paint.fill(color)
	_paints.append_array(paint)


## Moves, turns and scales whatever is drawn next.
func _place(point: Vector2, angle: float = 0.0, size: Vector2 = Vector2.ONE) -> void:
	_at = Transform2D(angle, size, 0.0, point)


## Fills any shape whose middle can see all of its corners.
func _fan(points: PackedVector2Array, color: Color) -> void:
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in points:
		middle += point
	middle /= points.size()
	var corners: PackedVector2Array = PackedVector2Array()
	var last: Vector2 = points[-1]
	for point: Vector2 in points:
		corners.append(middle)
		corners.append(last)
		corners.append(point)
		last = point
	_put(corners, color)


## The band between two lines with the same number of points.
func _strip(outer: PackedVector2Array, inner: PackedVector2Array, color: Color) -> void:
	var corners: PackedVector2Array = PackedVector2Array()
	for i: int in range(1, outer.size()):
		corners.append(outer[i - 1])
		corners.append(outer[i])
		corners.append(inner[i - 1])
		corners.append(outer[i])
		corners.append(inner[i])
		corners.append(inner[i - 1])
	_put(corners, color)


## A triangle or a four-sided shape with its own colour at each corner.
func _shade(points: PackedVector2Array, colors: PackedColorArray) -> void:
	for i: int in range(2, points.size()):
		for corner: int in [0, i - 1, i]:
			_corners.append(_at * points[corner])
			_paints.append(colors[corner])


func _box(rect: Rect2, color: Color) -> void:
	var a: Vector2 = rect.position
	var c: Vector2 = rect.end
	_put(PackedVector2Array([a, Vector2(c.x, a.y), c, a, c, Vector2(a.x, c.y)]), color)


func _line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var side: Vector2 = (to - from).orthogonal().normalized() * width * 0.5
	_put(PackedVector2Array([from + side, to + side, to - side, from + side, to - side, from - side]), color)


## Joined lines. Corners are mitred, so see-through lines have no dark joints.
func _polyline(points: PackedVector2Array, color: Color, width: float) -> void:
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	var last: int = points.size() - 1
	var closed: bool = last > 1 and points[0].is_equal_approx(points[last])
	for i: int in last + 1:
		var before: Vector2 = points[i - 1] if i > 0 else points[last - 1] if closed else points[0] * 2.0 - points[1]
		var after: Vector2 = points[i + 1] if i < last else points[1] if closed else points[last] * 2.0 - points[last - 1]
		var a: Vector2 = before.direction_to(points[i]).orthogonal()
		var b: Vector2 = points[i].direction_to(after).orthogonal()
		var way: Vector2 = (a + b).normalized()
		var side: Vector2 = way * width * 0.5 / maxf(0.35, way.dot(b))
		left.append(points[i] + side)
		right.append(points[i] - side)
	_strip(left, right, color)


func _circle(point: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	if _disc.is_empty():
		for i: int in SIDES:
			_disc.append_array([Vector2.ZERO, Vector2.from_angle(i * TAU / SIDES), Vector2.from_angle((i + 1) * TAU / SIDES)])
	_put(Transform2D(0.0, Vector2(radius, radius), 0.0, point) * _disc, color)


## A closed ring whose band runs `width` inwards from `radius`. `squash` lays it on the ground.
func _ring(point: Vector2, radius: float, width: float, color: Color, squash: float = 1.0) -> void:
	if radius <= 0.0 or width <= 0.0:
		return
	var hole: int = clampi(roundi((1.0 - width / radius) * 100.0), 0, 99)
	if not _rings.has(hole):
		var unit: PackedVector2Array = PackedVector2Array()
		for i: int in 40:
			var a: Vector2 = Vector2.from_angle(i * TAU / 40.0)
			var b: Vector2 = Vector2.from_angle((i + 1) * TAU / 40.0)
			unit.append_array([a, b, a * hole * 0.01, b, b * hole * 0.01, a * hole * 0.01])
		_rings[hole] = unit
	_put(Transform2D(0.0, Vector2(radius, radius * squash), 0.0, point) * (_rings[hole] as PackedVector2Array), color)


## The fletching of an arrow, flying towards +x with its middle at the origin: three swept vanes around a quill of light.
## `roll` turns it about its own axis, so the vanes come forward and go back. `size` is its length.
func _fletching(size: float, roll: float, tone: Color, far_tone: Color, dark: Color, alpha: float) -> void:
	var step: int = posmod(floori(roll * 3.0 / TAU * ROLLS), ROLLS)
	var key: Array = [step, tone.to_rgba32(), far_tone.to_rgba32(), dark.to_rgba32()]
	if not _vanes.has(key):
		var rest: Array = [_at, _corners, _paints]
		_at = Transform2D.IDENTITY
		_corners = PackedVector2Array()
		_paints = PackedColorArray()
		_build_fletching(step * TAU / 3.0 / ROLLS, tone, far_tone, dark)
		_vanes[key] = [_corners, _paints]
		_at = rest[0]
		_corners = rest[1]
		_paints = rest[2]
	_corners.append_array(_at.scaled_local(Vector2(size, size) / 100.0) * (_vanes[key][0] as PackedVector2Array))
	var paints: PackedColorArray = _vanes[key][1]
	if alpha < 1.0:
		paints = paints.duplicate()
		for i: int in paints.size():
			paints[i].a *= alpha
	_paints.append_array(paints)


## The same at a length of 100.
func _build_fletching(roll: float, tone: Color, far_tone: Color, dark: Color) -> void:
	var s: float = 100.0
	var alpha: float = 1.0
	for half: int in 2:
		if half == 1:
			_line(Vector2(-s * 0.5, 0), Vector2(s * 0.42, 0), Color(dark, alpha), s * 0.13)
			_line(Vector2(-s * 0.5, 0), Vector2(s * 0.42, 0), Color(Color.WHITE, alpha), s * 0.055)
		for i: int in 3:
			var turn: float = roll + i * TAU / 3.0
			var depth: float = cos(turn)
			if (depth >= 0.0) != (half == 1):
				continue  # those at the back first
			var h: float = sin(turn) * s * 0.36
			var light: float = 0.5 + 0.5 * depth
			var near: Color = tone.lightened(0.25 * light).darkened(0.2 * (1.0 - light))
			var tip: Color = far_tone.darkened(0.3 * (1.0 - light))
			var vane: PackedVector2Array = [Vector2(s * 0.3, 0), Vector2(s * 0.12, h * 0.62), Vector2(-s * 0.16, h), Vector2(-s * 0.56, h * 1.08), Vector2(-s * 0.36, 0)]
			var rim: float = s * 0.05 * signf(h)
			_put([vane[0] + Vector2(s * 0.07, 0), vane[1] + Vector2(s * 0.03, rim), vane[4], vane[1] + Vector2(s * 0.03, rim), vane[2] + Vector2(0, rim), vane[4],
				vane[2] + Vector2(0, rim), vane[3] + Vector2(-s * 0.07, rim), vane[4], vane[3] + Vector2(-s * 0.07, rim), vane[4] + Vector2(-s * 0.05, 0), vane[4]], Color(dark, alpha))
			_shade(vane, [Color(tone.lightened(0.7), alpha), Color(near, alpha), Color(tip, alpha), Color(tip, alpha), Color(near, alpha)])
			# Two gaps between the barbs.
			for gap: float in [0.02, -0.2]:
				_line(Vector2(s * gap, h * 0.3), Vector2(s * (gap - 0.17), h * 0.98), Color(dark, alpha * 0.55), s * 0.03)
	# The bead at the front.
	_put([Vector2(s * 0.56, 0), Vector2(s * 0.38, -s * 0.12), Vector2(s * 0.24, 0), Vector2(s * 0.56, 0), Vector2(s * 0.24, 0), Vector2(s * 0.38, s * 0.12)], Color(dark, alpha))
	_put([Vector2(s * 0.51, 0), Vector2(s * 0.38, -s * 0.075), Vector2(s * 0.29, 0)], Color(Color.WHITE, alpha))
	_put([Vector2(s * 0.51, 0), Vector2(s * 0.29, 0), Vector2(s * 0.38, s * 0.075)], Color(tone.lightened(0.3), alpha))
