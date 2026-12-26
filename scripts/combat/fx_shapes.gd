class_name FxShapes
extends FxBase
## Blades, bursts, ground marks and body effects. Elements, beasts and missiles are in Fx.


# --- Blades -----------------------------------------------------------------------------------

## A swing. r, w, from, to, sq (vertical squash), n copies set `gap` apart.
func _shape_crescent(p: float) -> void:
	var from: float = _n("from", -120.0)
	var to: float = _n("to", 50.0)
	for i: int in int(recipe.get("n", 1)):
		var q: float = clampf((p - i * _n("stagger", 0.12)) / (1.0 - i * _n("stagger", 0.12)), 0.0, 1.0)
		var head: float = lerpf(from, to, _out(q / 0.5))
		var tail: float = lerpf(from, to, _in((q - 0.2) / 0.8))
		var radius: float = _n("r", 70.0) + i * _n("gap", -14.0) + q * _n("grow", 10.0)
		_arc_blade(radius, _n("w", 24.0) * (1.0 - q * 0.5), tail, head, _n("sq", 1.0), 1.0 - _in((q - 0.6) / 0.4))


## Rings of steel around the hero that keep turning.
func _shape_whirl(p: float) -> void:
	var alpha: float = _presence(0.06, 0.18)
	var rings: int = int(recipe.get("n", 3))
	for i: int in rings:
		var spin: float = _time * _n("speed", 1100.0) + i * 137.0
		var radius: float = _n("r", 130.0) * (0.72 + 0.28 * _out(p * 2.0)) * (1.0 - 0.2 * absf(i - (rings - 1) * 0.5))
		var lift: Vector2 = Vector2(0, (i - (rings - 1) * 0.5) * -_n("rise", 34.0))
		_arc_blade(radius, _n("w", 22.0), spin, spin + 230.0, _n("sq", 0.26), alpha, lift)


## A blade of light thrust forward. len, w, angle.
func _shape_thrust(p: float) -> void:
	var reach: float = _n("len", 130.0) * _out(p / 0.35)
	var back: float = _n("len", 130.0) * _in((p - 0.25) / 0.75) * 0.9
	var way: Vector2 = _polar(_n("angle", 0.0), 1.0)
	var width: float = _n("w", 26.0) * (1.0 - p * 0.7)
	_needle(way * back, way * (reach + 6.0), width + 6.0, Color(edge, 0.7 * (1.0 - p)), 0.75)
	_needle(way * back, way * reach, width, Color(tint, 1.0 - _in(p)), 0.75)
	_needle(way * back, way * reach, width * 0.45, Color(core, 1.0 - _in(p)), 0.75)


## Straight cuts that open from one end. n lines scattered over w by h, `stagger` seconds apart,
## all lingering until `life` and then snapping away together.
func _shape_cuts(_p: float) -> void:
	var count: int = int(recipe.get("n", 1))
	var spread: Vector2 = Vector2(_n("sw", 0.0), _n("sh", 0.0))
	for i: int in count:
		var born: float = _time - i * _n("stagger", 0.0)
		if born < 0.0:
			continue
		var angle: float = _n("angle", -35.0) if count == 1 else (_r(i) * 2.0 - 1.0) * _n("tilt", 50.0) + (180.0 if i % 2 == 1 else 0.0)
		var middle: Vector2 = Vector2((_r(i + 20) - 0.5) * spread.x, (_r(i + 40) - 0.5) * spread.y)
		var half: Vector2 = _polar(angle, _n("len", 120.0) * 0.5 * (1.0 if count == 1 else 0.7 + 0.6 * _r(i + 9)))
		var opening: float = _out(born / 0.12)
		var leaving: float = clampf((life - _time) / 0.12, 0.0, 1.0)
		var width: float = _n("w", 9.0) * (0.35 + 0.65 * leaving) * (1.0 + 1.4 * clampf(1.0 - born / 0.1, 0.0, 1.0))
		var tip: Vector2 = middle - half + half * 2.0 * opening
		_needle(middle - half, tip, width + 5.0, Color(tint, 0.55 * leaving))
		_needle(middle - half, tip, width, Color(core, leaving))


## A flying crescent, drawn standing up and pointing forward.
func _shape_wave(_p: float) -> void:
	var beat: float = 1.0 + 0.05 * sin(_time * 40.0)
	var grow: float = _out(_time / 0.15)
	for i: int in 3:
		var back: Vector2 = Vector2(-_n("r", 46.0) - i * 17.0 * grow, 0)
		_arc_blade(_n("r", 46.0) * beat * (1.0 - i * 0.14), _n("w", 24.0) * (1.0 - i * 0.3), -78.0 * grow, 78.0 * grow, 1.0, (0.95 - i * 0.33) * _fade, back)


## Swords that circle an ellipse. n, r, sq, len, speed; `up` keeps the tips pointing at the sky.
func _shape_orbit(_p: float) -> void:
	var alpha: float = _presence()
	var count: int = int(recipe.get("n", 3))
	for i: int in count:
		var angle: float = _time * _n("speed", 120.0) + i * 360.0 / count
		var spot: Vector2 = _polar(angle, _n("r", 40.0) * (0.4 + 0.6 * alpha), _n("sq", 0.35)) + Vector2(0, sin(_time * 3.0 + i) * 2.0)
		var depth: float = 0.72 + 0.28 * sin(deg_to_rad(angle))
		if recipe.has("kind"):
			_thing(str(recipe["kind"]), spot, _time * _n("spin", 0.0) + _n("angle", 0.0), _n("len", 24.0) * depth, alpha * (0.55 + 0.45 * depth))
		else:
			_sword(spot + Vector2(0, _n("len", 24.0) * 0.4), -90.0 if recipe.get("up", true) else angle + 90.0, _n("len", 24.0) * depth, alpha * (0.55 + 0.45 * depth))


## A great sword held upright, point down, that everything breaks on. r is half its height.
func _shape_sword_guard(p: float) -> void:
	var alpha: float = _presence(0.05, 0.12)
	var size: float = _n("r", 44.0)
	_halo(Vector2.ZERO, Vector2(size * 1.5, size * 2.6), Color(tint, alpha * 0.45))
	_sword(Vector2(0, -size * 0.75), 90.0, size * 1.75, alpha * 0.92)
	var shine: float = lerpf(-size * 0.7, size * 0.9, fmod(p * 1.6, 1.0))
	_glint(Vector2(0, shine), size * 0.3 * alpha, Color(core, alpha))


## The flash of steel on steel: a long four-pointed star. r.
func _shape_star_flash(p: float) -> void:
	var reach: float = _n("r", 60.0) * (0.55 + 0.45 * _out(p * 3.0)) * (1.0 - _in(p) * 0.4)
	var alpha: float = 1.0 - _in(p)
	for tone: Array in [[tint, 1.0], [core, 0.6]]:
		var size: float = reach * float(tone[1])
		for turn: float in [0.0, 90.0, 180.0, 270.0]:
			_needle(Vector2.ZERO, _polar(turn - 8.0, size), size * 0.26, Color(tone[0], alpha), 0.12)
			_needle(Vector2.ZERO, _polar(turn + 37.0, size * 0.5), size * 0.18, Color(tone[0], alpha), 0.12)


## Parallel gashes from a paw or jaws. n, len, w.
func _shape_claws(p: float) -> void:
	var count: int = int(recipe.get("n", 3))
	var size: float = _n("len", 60.0)
	var alpha: float = 1.0 - _in(p)
	for i: int in count:
		var lane: float = i - (count - 1) * 0.5
		var top: Vector2 = Vector2(lane * size * 0.26 - size * 0.24, -size * 0.5 + absf(lane) * size * 0.08)
		var tip: Vector2 = top + Vector2(size * 0.42, size) * _out(p * 3.0 - i * 0.12)
		_needle(top, tip, _n("w", 8.0) + 5.0, Color(edge, alpha), 0.45)
		_needle(top, tip, _n("w", 8.0), Color(tint, alpha), 0.45)


## Swords that drop from above and stay planted in the ground, across width w.
func _shape_garden(_p: float) -> void:
	var count: int = int(recipe.get("n", 7))
	for i: int in count:
		var born: float = _time - i * 0.045
		if born < 0.0:
			continue
		var x: float = ((i + 0.5) / count - 0.5) * _n("w", 260.0) + (_r(i) - 0.5) * 14.0
		var fall: float = clampf(born / 0.16, 0.0, 1.0)
		var leaving: float = clampf((life - _time) / 0.35, 0.0, 1.0)
		var length: float = _n("len", 56.0) * (0.8 + 0.45 * _r(i + 7))
		var shiver: float = sin(born * 60.0) * 7.0 * clampf(1.0 - (born - 0.16) / 0.25, 0.0, 1.0) if fall >= 1.0 else 0.0
		var depth: float = (_r(i + 3) - 0.5) * 12.0
		var tip: Vector2 = Vector2(x, depth + 6.0 - (1.0 - _in(fall)) * 230.0)
		var lean: float = 90.0 + (_r(i + 11) - 0.5) * 26.0 + shiver
		_sword(tip - _polar(lean, length), lean, length, leaving)
		if fall >= 1.0:
			var pulse: float = fposmod(_time * 1.3 + i * 0.37, 1.0)
			_glint(tip - _polar(lean, length * (1.0 - pulse)), 7.0 * sin(PI * pulse), Color(core, leaving))


# --- Bursts -----------------------------------------------------------------------------------

func _shape_ring(p: float) -> void:
	var radius: float = lerpf(_n("r0", 10.0), _n("r", 80.0), _out(p))
	var width: float = _n("w", 14.0) * (1.0 - p)
	_ring(Vector2.ZERO, radius, width, Color(tint, 1.0 - _in(p)), _n("sq", 1.0))
	_ring(Vector2.ZERO, radius, width * 0.45, Color(core, 1.0 - _in(p)), _n("sq", 1.0))


## Spikes flying out of a point. n, r, w; `arc` and `angle` limit the direction.
func _shape_burst(p: float) -> void:
	var count: int = _count(9)
	for i: int in count:
		var angle: float = _n("angle", 0.0) + ((i + _r(i) * 0.6) / count - 0.5) * _n("arc", 360.0)
		var reach: float = _n("r", 60.0) * (0.6 + 0.6 * _r(i + 13))
		_needle(_polar(angle, reach * _in(p)), _polar(angle, reach * _out(p / 0.5)), _n("w", 9.0) * (1.0 - p * 0.6), Color(tint if i % 2 == 0 else core, 1.0 - _in(p)), 0.3)


## Small bright specks with gravity g. n, speed, angle, arc, size.
func _shape_sparks(p: float) -> void:
	for i: int in _count(12):
		var way: Vector2 = _polar(_n("angle", -90.0) + (_r(i) - 0.5) * _n("arc", 360.0), 1.0)
		var pace: float = _n("speed", 220.0) * (0.45 + 0.8 * _r(i + 17))
		var t: float = _time
		var spot: Vector2 = Vector2((_r(i + 31) - 0.5) * _n("sw", 0.0), (_r(i + 47) - 0.5) * _n("sh", 0.0)) + way * pace * t * (1.0 - 0.4 * p) + Vector2(0, _n("g", 420.0) * t * t * 0.5)
		var drift: Vector2 = way * pace + Vector2(0, _n("g", 420.0) * t)
		var size: float = _n("size", 5.0) * (0.6 + 0.8 * _r(i + 5)) * (1.0 - p)
		_needle(spot - drift.normalized() * size * 2.2, spot + drift.normalized() * size, size, Color(tint if i % 3 != 0 else core, 1.0), 0.7)


func _shape_glow(p: float) -> void:
	var size: float = _n("r", 60.0) * 2.0 * (0.6 + 0.4 * _out(p * 3.0))
	var alpha: float = (_presence() * (0.8 + 0.2 * sin(_time * 5.0)) if loop else 1.0 - _in(p)) * _n("a", 0.8)
	_halo(Vector2.ZERO, Vector2(size, size * _n("sq", 1.0)), Color(tint, alpha * (1.0 if full() else 0.5)))


## Turning rays of light. n, r, speed, arc.
func _shape_rays(p: float) -> void:
	var count: int = int(recipe.get("n", 10))
	var alpha: float = minf(p / 0.15, (1.0 - p) / 0.6)
	for i: int in count:
		var angle: float = i * 360.0 / count + _time * _n("speed", 60.0)
		var reach: float = _n("r", 90.0) * _out(p * 2.0) * (1.0 if i % 2 == 0 else 0.72)
		var side: float = 180.0 / count * 0.55
		_shade([_polar(angle, 8.0), _polar(angle - side, reach), _polar(angle + side, reach)],
			[Color(core, clampf(alpha, 0.0, 1.0)), Color(tint, 0.0), Color(tint, 0.0)])


# --- Ground -----------------------------------------------------------------------------------

## Splits running along the floor from the impact point. n, r, w.
func _shape_cracks(p: float) -> void:
	var alpha: float = 1.0 - _in((p - 0.4) / 0.6)
	var count: int = int(recipe.get("n", 6))
	for i: int in count:
		var angle: float = i * 360.0 / count + (_r(i) - 0.5) * 16.0
		var reach: float = _n("r", 90.0) * (0.6 + 0.5 * _r(i + 8)) * _out(p / 0.25)
		var path: PackedVector2Array = PackedVector2Array()
		for step: int in 6:
			path.append(_polar(angle + (_r(i * 6 + step) - 0.5) * (30.0 - step * 4.0), reach * step / 5.0, 0.3))
		for step: int in 5:
			var width: float = _n("w", 9.0) * (1.0 - step / 5.5)
			_line(path[step], path[step + 1], Color(edge, alpha), width + 2.0)
		for step: int in 5:
			_line(path[step], path[step + 1], Color(tint.lerp(core, 0.5 * (1.0 - p)), alpha), _n("w", 9.0) * (1.0 - step / 5.5) * 0.7)


## Chunks of earth thrown up. n, speed, size.
func _shape_debris(p: float) -> void:
	for i: int in _count(8):
		var way: Vector2 = _polar(-90.0 + (_r(i) - 0.5) * _n("arc", 130.0), _n("speed", 300.0) * (0.5 + 0.7 * _r(i + 9)))
		var spot: Vector2 = Vector2((_r(i + 21) - 0.5) * _n("sw", 40.0), 0) + way * _time + Vector2(0, 520.0 * _time * _time)
		if spot.y > 4.0:
			continue
		var size: float = _n("size", 8.0) * (0.6 + 0.8 * _r(i + 33))
		_place(spot, _time * (4.0 + 9.0 * _r(i + 2)))
		var alpha: float = 1.0 - _in(p)
		_fan([Vector2(-size, -size * 0.5), Vector2(size * 0.3, -size), Vector2(size, size * 0.2), Vector2(-size * 0.4, size * 0.8)], Color(edge, alpha))
		_fan([Vector2(-size * 0.65, -size * 0.35), Vector2(size * 0.2, -size * 0.68), Vector2(size * 0.6, size * 0.1), Vector2(-size * 0.25, size * 0.45)], Color(tint, alpha))
	_place(Vector2.ZERO)


func _shape_dust(p: float) -> void:
	for i: int in _count(8):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var spot: Vector2 = Vector2(side * _n("r", 60.0) * _out(p) * (0.3 + 0.8 * _r(i)), -12.0 * _out(p) * _r(i + 6))
		_circle(spot, _n("size", 11.0) * (0.5 + 0.7 * _r(i + 12)) * (0.5 + 0.7 * _out(p)) * (1.0 - _in(p)), Color(tint, 0.75 * (1.0 - p)))


## A magic circle lying on the floor. r, speed, points (corners of the inner star).
func _shape_sigil(_p: float) -> void:
	var alpha: float = _presence(0.18, 0.35)
	var radius: float = _n("r", 70.0) * (0.6 + 0.4 * alpha)
	var squash: float = _n("sq", 0.28)
	for ring: Array in [[1.0, 5.0], [0.82, 2.5]]:
		var wide: float = float(ring[1]) * 1.5
		_ring(Vector2.ZERO, radius * float(ring[0]) + 2.0, wide + 4.0, Color(edge, alpha * 0.6), squash)
		_ring(Vector2.ZERO, radius * float(ring[0]), wide, Color(tint, alpha), squash)
	var corners: int = int(recipe.get("points", 5))
	# Even stars need two outlines, because skipping every second corner never reaches the others.
	for turn: int in 2 if corners % 2 == 0 else 1:
		var star: PackedVector2Array = PackedVector2Array()
		for i: int in corners + 1:
			star.append(_polar(_time * _n("speed", 50.0) + (i * 2.0 + turn) * 360.0 / corners, radius * 0.82, squash))
		_polyline(star, Color(core, alpha), 2.5)
	for i: int in 12:
		var spot: Vector2 = _polar(-_time * _n("speed", 50.0) + i * 30.0, radius * 0.91, squash)
		_glint(spot, 4.0, Color(core, alpha))


## A column of light rising from the floor. w, h.
func _shape_pillar(p: float) -> void:
	var width: float = _n("w", 60.0) * (sin(PI * minf(1.0, p * 1.05)) * 0.7 + 0.3 * (1.0 - p))
	var height: float = _n("h", 220.0) * _out(p * 2.5)
	for tone: Array in [[tint, 1.0, 0.55], [core, 0.5, 0.8]]:
		var half: float = width * 0.5 * float(tone[1])
		var alpha: float = float(tone[2]) * (1.0 - _in(p))
		_shade([Vector2(-half, 0), Vector2(half, 0), Vector2(half * 0.8, -height), Vector2(-half * 0.8, -height)],
			[Color(tone[0], alpha), Color(tone[0], alpha), Color(tone[0], 0.0), Color(tone[0], 0.0)])


# --- Body and air -----------------------------------------------------------------------------

## Arrow heads climbing past the hero. n, h, w.
func _shape_chevrons(_p: float) -> void:
	var alpha: float = _presence()
	var count: int = int(recipe.get("n", 4))
	for i: int in count:
		var q: float = fposmod(_time * _n("speed", 1.2) + i / float(count), 1.0)
		var spot: Vector2 = Vector2(((i * 0.618) - floorf(i * 0.618) - 0.5) * _n("w", 50.0), 28.0 - q * _n("h", 80.0))
		var size: float = _n("size", 9.0)
		var strength: float = sin(PI * q) * alpha
		var line: PackedVector2Array = [spot + Vector2(-size, size * 0.7), spot, spot + Vector2(size, size * 0.7)]
		_polyline(line, Color(edge, strength * 0.8), size * 0.75)
		_polyline(line, Color(tint, strength), size * 0.4)


## A shield that snaps together from four plates, then hangs in front of the hero.
func _shape_shield(p: float) -> void:
	var alpha: float = _presence(0.1, 0.25)
	var close: float = 1.0 if loop else _out(p / 0.35)
	var size: float = _n("r", 44.0)
	for i: int in 4:
		var sx: float = -1.0 if i % 2 == 0 else 1.0
		var sy: float = -1.0 if i < 2 else 1.0
		var gap: Vector2 = Vector2(sx, sy) * (3.0 + (1.0 - close) * 46.0)
		var plate: PackedVector2Array
		if sy < 0.0:
			plate = [gap, gap + Vector2(sx * size * 0.72, 0), gap + Vector2(sx * size * 0.72, -size * 0.62), gap + Vector2(0, -size * 0.86)]
		else:
			plate = [gap, gap + Vector2(sx * size * 0.72, 0), gap + Vector2(sx * size * 0.5, size * 0.56), gap + Vector2(0, size)]
		_fan(plate, Color(tint, alpha * _n("a", 0.5)))
		plate.append(plate[0])
		_polyline(plate, Color(core, alpha), 2.5)


## Curved speed lines blowing past. n, w, h, speed; negative speed blows backwards.
func _shape_wind(p: float) -> void:
	var alpha: float = _presence(0.08, 0.2)
	for i: int in _count(7):
		var q: float = fposmod(_r(i) + _time * _n("speed", -2.4) * (0.7 + 0.6 * _r(i + 4)), 1.0) if loop else clampf(p * 1.4 - _r(i) * 0.4, 0.0, 1.0)
		var x: float = (q - 0.5) * _n("w", 120.0) if loop else -q * _n("w", 120.0)
		var y: float = (_r(i + 9) - 0.5) * _n("h", 60.0)
		var length: float = _n("len", 40.0) * (0.5 + 0.8 * _r(i + 15))
		_needle(Vector2(x - length, y), Vector2(x + length * 0.4, y - 2.0), _n("size", 4.0), Color(tint if i % 2 == 0 else core, sin(PI * q) * alpha * 0.9), 0.7)


## Drifting motes. kind: plus, glint, petal, ember, leaf, feather, snow, note, star or bubble; n, w, h.
## `sink` lets them fall instead of rise.
func _shape_motes(_p: float) -> void:
	var alpha: float = _presence(0.12, 0.35)
	var kind: String = str(recipe.get("kind", "glint"))
	for i: int in _count(8):
		var q: float = fposmod(_time * _n("speed", 0.9) * (0.7 + 0.5 * _r(i + 6)) + _r(i), 1.0)
		var height: float = q if not recipe.get("sink", false) else 1.0 - q
		var spot: Vector2 = Vector2((_r(i + 14) - 0.5) * _n("w", 60.0) + sin(_time * 3.0 + i * 2.0) * 5.0, _n("h", 70.0) * (0.45 - height))
		var size: float = _n("size", 6.0) * (0.6 + 0.6 * _r(i + 25)) * sin(PI * q)
		match kind:
			"plus":
				for grow: float in [2.0, 0.0]:
					var color: Color = Color(edge if grow > 0.0 else tint, alpha)
					_box(Rect2(spot - Vector2(size + grow, size * 0.36 + grow), Vector2(size + grow, size * 0.36 + grow) * 2.0), color)
					_box(Rect2(spot - Vector2(size * 0.36 + grow, size + grow), Vector2(size * 0.36 + grow, size + grow) * 2.0), color)
			"petal":
				var way: Vector2 = _polar(_time * 200.0 + i * 70.0, size)
				_needle(spot - way, spot + way, size * 0.9, Color(tint if i % 2 == 0 else core, alpha))
			"ember":
				_circle(spot, size * 0.55, Color(tint, alpha))
				_circle(spot, size * 0.25, Color(core, alpha))
			"leaf":
				var lean: Vector2 = _polar(sin(_time * 4.0 + i) * 60.0 + i * 50.0, size)
				_needle(spot - lean, spot + lean, size * 1.1, Color(edge, alpha), 0.4)
				_needle(spot - lean * 0.8, spot + lean * 0.8, size * 0.7, Color(tint, alpha), 0.4)
			"feather", "star":
				_thing(kind, spot, sin(_time * 3.0 + i) * 40.0 + (70.0 if kind == "feather" else _time * 200.0), size * 2.0, alpha * clampf(size, 0.0, 1.0))
			"curl":  # a small eddy of wind
				var line: PackedVector2Array = PackedVector2Array()
				for step: int in 9:
					line.append(spot + _polar(step * 48.0 + _time * 260.0 + i * 60.0, size * (0.25 + 0.17 * step)))
				_polyline(line, Color(edge, alpha * 0.8), 4.0)
				_polyline(line, Color(tint if i % 2 == 0 else core, alpha), 2.0)
			"snow":
				for arm: int in 3:
					var way: Vector2 = _polar(arm * 60.0 + _time * 60.0, size)
					_line(spot - way, spot + way, Color(tint if i % 2 == 0 else core, alpha), 1.8)
			"note":
				_circle(spot, size * 0.45, Color(tint, alpha))
				_line(spot + Vector2(size * 0.4, 0), spot + Vector2(size * 0.4, -size * 1.5), Color(tint, alpha), 2.0)
				_line(spot + Vector2(size * 0.4, -size * 1.5), spot + Vector2(size * 1.1, -size * 1.1), Color(tint, alpha), 2.5)
			"bubble":
				_circle(spot, size * 0.8 + 1.5, Color(edge, alpha))
				_circle(spot, size * 0.7, Color(tint, alpha * 0.7))
				_circle(spot - Vector2(size, size) * 0.25, size * 0.2, Color(core, alpha))
			_:
				_glint(spot, size, Color(tint if i % 2 == 0 else core, alpha))
