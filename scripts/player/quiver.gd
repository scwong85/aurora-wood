class_name Quiver
extends Node2D
## The arrows that float around a hero of the Fletcher line. Each formation has its own shape, and after Ascend the same
## arrows are the feathers of the wings. Heroes and friends are drawn the same way, from one number (`code`).

enum { HALO, FAN, SPEAR, NONE }

const MIDDLE: Vector2 = Vector2(0, -30)
const FOLLOW: float = 13.0  # how quickly an arrow finds its new place
const LENGTH: float = 30.0
const PAIRS: Array[Array] = [[1.0, 0.0, 0.0], [0.72, 34.0, 10.0], [0.8, -38.0, -6.0]]  # size, turn in degrees, height
const FEATHERS: int = 6  # on each wing of a pair
const MINT: Color = Color("8ff0c8")
const VIOLET: Color = Color("b79bff")
const DARK: Color = Color("352a6e")

var rank: int = 2
var facing: int = 1
var formation: int = FAN
var second: int = NONE
var winged: bool = false
var count: int = 0
var _time: float = 0.0
var _open: float = 0.0  # how far the wings are out
var _spots: PackedVector2Array = PackedVector2Array()
var _turns: PackedFloat32Array = PackedFloat32Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _behind: Sheet = Sheet.new()
var _before: Sheet = Sheet.new()


## One of the two layers, behind and in front of the hero.
class Sheet:
	extends DrawBatch

	func _draw() -> void:
		(get_parent() as Quiver)._paint(self)
		_flush()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_behind.z_index = -1
	add_child(_behind)
	add_child(_before)


static func code_of(form: int, other: int, wings: bool, arrows: int) -> int:
	return form + other * 4 + int(wings) * 16 + clampi(arrows, 0, 15) * 32


func read(code: int) -> void:
	formation = mini(code & 3, SPEAR)
	second = (code >> 2) & 3
	winged = code & 16
	count = (code >> 5) & 15


func slots() -> int:
	return [6, 8, 12][clampi(rank - 2, 0, 2)]


## Where an arrow is now, beside the hero.
func spot(index: int) -> Vector2:
	return MIDDLE if _spots.is_empty() else _spots[index % _spots.size()]


func _process(delta: float) -> void:
	_time += delta
	_open = move_toward(_open, float(winged), delta * (4.0 if winged else 6.0))
	var fresh: bool = _spots.size() != slots()
	if fresh:
		_spots.resize(slots())
		_turns.resize(slots())
		_sizes.resize(slots())
	var pull: float = 1.0 if fresh else 1.0 - exp(-FOLLOW * delta)
	for i: int in slots():
		var place: Vector3 = _place_of(i)
		_spots[i] = _spots[i].lerp(Vector2(place.x, place.y), pull)
		_turns[i] = lerp_angle(_turns[i], place.z, pull)
		_sizes[i] = move_toward(_sizes[i], float(i < count), delta * 5.0)
	_behind.queue_redraw()
	_before.queue_redraw()


## x, y and the angle of an arrow in the present formation.
func _place_of(i: int) -> Vector3:
	var most: int = slots()
	var bob: float = sin(_time * 2.4 + i * 1.3) * 2.0
	if winged:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		return Vector3(MIDDLE.x + side * 26.0, MIDDLE.y - 18.0, -PI * 0.5 + side * 0.9)
	match formation:
		HALO:
			var turn: float = _time * 1.7 + i * TAU / most
			return Vector3(cos(turn) * 46.0, MIDDLE.y + sin(turn) * 15.0 + bob * 0.5, atan2(cos(turn) * 0.33, -sin(turn)))
		SPEAR:
			# A wedge above the shoulder, point first.
			var row: float = ceilf(i / 2.0)
			return Vector3(facing * (44.0 - row * 13.0), -70.0 + (row * 4.5 if i % 2 == 0 else -row * 4.5) + bob * 0.4, 0.0 if facing > 0 else PI)
	# Fan: stacked behind the back, every point forward.
	var u: float = i / float(most - 1)
	var angle: float = deg_to_rad(lerpf(160.0, 268.0, u))
	var far: float = 46.0 + 8.0 * float(i % 2)
	return Vector3(facing * cos(angle) * far, MIDDLE.y + sin(angle) * far * 0.95 + bob, 0.0 if facing > 0 else PI)


# --- Drawing --------------------------------------------------------------------------------------

func _paint(sheet: Sheet) -> void:
	var front: bool = sheet == _before
	if _open > 0.0:
		if not front:
			_draw_wings(sheet)
		elif rank >= 3:
			_draw_crown(sheet)
	if _open >= 1.0:
		return
	for i: int in _spots.size():
		# Half of the Halo passes in front of the hero.
		var near: bool = formation == HALO and _spots[i].y > MIDDLE.y
		if near == front and _sizes[i] > 0.0:
			_draw_arrow(sheet, _spots[i], _turns[i], _sizes[i] * (1.0 if formation != HALO or near else 0.85), 1.0 - _open, MINT.lerp(VIOLET, i / float(_spots.size())))
	sheet._place(Vector2.ZERO)


func _draw_arrow(sheet: Sheet, at: Vector2, angle: float, size: float, alpha: float, tone: Color) -> void:
	sheet._place(at, angle, Vector2(size, size))
	var half: float = LENGTH * 0.5
	var clear: Color = Color(tone, 0.0)
	sheet._shade([Vector2(half, 0), Vector2(-half, -9), Vector2(-half * 1.9, 0), Vector2(-half, 9)], [Color(tone, 0.4 * alpha), clear, clear, clear])
	sheet._line(Vector2(-half, 0), Vector2(half - 6.0, 0), Color(DARK, alpha), 5.0)
	sheet._line(Vector2(-half, 0), Vector2(half - 6.0, 0), Color(Color.WHITE, alpha), 2.0)
	sheet._put([Vector2(half + 3.0, 0), Vector2(half - 12.0, -7), Vector2(half - 12.0, 7)], Color(DARK, alpha))
	sheet._put([Vector2(half, 0), Vector2(half - 10.0, -4.5), Vector2(half - 10.0, 4.5)], Color(tone, alpha))
	for side: float in [-1.0, 1.0]:
		sheet._fan([Vector2(-half + 9.0, 0), Vector2(-half + 1.0, side * 6.0), Vector2(-half - 6.0, side * 6.0), Vector2(-half, 0)], Color(tone, alpha))


## Every arrow is a few feathers of the wings, so both thin out evenly as the arrows are spent.
func _draw_wings(sheet: Sheet) -> void:
	var pairs: int = clampi(rank - 1, 1, 3)
	var total: int = pairs * FEATHERS
	var left: float = 0.0
	for size: float in _sizes:
		left += size * total / _sizes.size()
	var beat: float = sin(_time * 5.0) * 0.05
	for pair: int in range(pairs - 1, -1, -1):
		var shape: Array = PAIRS[pair]
		var size: float = (60.0 + rank * 7.0) * float(shape[0])
		var root: Vector2 = MIDDLE + Vector2(-facing * 3.0, float(shape[2]) - 4.0)
		if rank >= 4 and pair == 0:
			_draw_trails(sheet, root)
		for side: float in [-1.0, 1.0]:
			for i: int in range(FEATHERS - 1, -1, -1):
				# Every other feather goes first.
				var there: float = clampf(left - ((i % 2) * total / 2 + pair * FEATHERS / 2 + i / 2), 0.0, 1.0)
				if there <= 0.0:
					continue
				var u: float = i / float(FEATHERS - 1)
				var spread: float = (_open + beat) * lerpf(0.6, 1.0, there)
				var from: Vector2 = root + Vector2(side * (3.0 + u * size * 0.55 * spread), -sin(u * 2.0) * size * 0.42 * spread)
				var angle: float = deg_to_rad(lerpf(80.0, -30.0, u * spread) + float(shape[1]))
				var way: Vector2 = Vector2(cos(angle) * side, sin(angle)) * size * (0.5 + 0.36 * u) * there
				_draw_feather(sheet, from, way, size * 0.17, MINT.lerp(VIOLET, 0.3 * pair + 0.8 * u), _open)


func _draw_feather(sheet: Sheet, from: Vector2, way: Vector2, width: float, tone: Color, alpha: float) -> void:
	var side: Vector2 = way.orthogonal().normalized()
	var tip: Vector2 = from + way
	var middle: Vector2 = from + way * 0.6
	var rim: Vector2 = way.normalized() * 3.0
	sheet._fan([from - rim, middle + side * (width * 0.5 + 2.0), tip + rim, middle - side * (width * 0.5 + 2.0)], Color(DARK, alpha * 0.75))
	sheet._shade([from, middle + side * width * 0.5, tip, middle - side * width * 0.5], [Color(Color.WHITE, alpha), Color(tone.lightened(0.25), alpha), Color(tone.darkened(0.12), alpha), Color(tone, alpha)])
	sheet._line(from, from + way * 0.85, Color(Color.WHITE, alpha * 0.9), 1.5)


## The ring of light above the head of an Arrowwing.
func _draw_crown(sheet: Sheet) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in 25:
		line.append(Vector2(cos(i * TAU / 24.0) * 17.0, -74.0 + sin(i * TAU / 24.0) * 5.0 + sin(_time * 2.5) * 1.5))
	sheet._polyline(line, Color(DARK, _open * 0.7), 6.0)
	sheet._polyline(line, Color(MINT.lightened(0.3), _open), 3.0)


## Ribbons of aurora behind a Seraph.
func _draw_trails(sheet: Sheet, root: Vector2) -> void:
	for band: int in 4:
		var side: float = -1.0 if band % 2 == 0 else 1.0
		var tone: Color = MINT if band < 2 else VIOLET
		var last: Vector2 = root
		for i: int in range(1, 9):
			var u: float = i / 8.0
			var next: Vector2 = root + Vector2(side * (18.0 + band * 7.0) * (0.4 + u) + sin(_time * 3.0 + u * 5.0 + band * 1.7) * 9.0 * u - facing * 26.0 * u, u * 62.0 - 6.0)
			var wide: Vector2 = Vector2(7.0 * sin(PI * minf(1.0, u + 0.15)) + 1.0, 0)
			var near: Color = Color(tone, 0.55 * _open * (1.0 - (u - 0.125)))
			var far: Color = Color(tone, 0.55 * _open * (1.0 - u))
			sheet._shade([last - wide, last + wide, next + wide, next - wide], [near, near, far, far])
			last = next
