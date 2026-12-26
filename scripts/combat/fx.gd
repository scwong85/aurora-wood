class_name Fx
extends FxShapes
## One animated layer of a skill effect, drawn in code from a recipe in data/effects.
## A recipe names a `shape` and its numbers, so a new look is a data change. Angles are in
## degrees: 0 points where the hero faces, -90 is up. `life` is in seconds.


# --- Things in flight -------------------------------------------------------------------------

## Shots flying forward side by side. kind, n, len, gap, spin; `trail` adds a streak behind.
func _shape_missile(_p: float) -> void:
	var count: int = int(recipe.get("n", 1))
	for i: int in count:
		var lane: float = i - (count - 1) * 0.5
		var spot: Vector2 = Vector2(-absf(lane) * _n("lag", 10.0), lane * _n("gap", 12.0) + sin(_time * 14.0 + i * 2.0) * _n("wave", 0.0))
		var size: float = _n("len", 34.0)
		if recipe.has("trail"):
			_needle(spot - Vector2(_n("trail", 60.0) * clampf(_time / 0.12, 0.0, 1.0), 0), spot, size * _n("tw", 0.24), Color(tint, 0.55 * _fade), 0.9)
		_thing(str(recipe.get("kind", "arrow")), spot, _time * _n("spin", 0.0) + i * 30.0 * signf(_n("spin", 0.0)), size, _fade)


## Things that drop from the sky onto a strip of ground w wide. kind, n, len, h, slope, stagger.
func _shape_fall(_p: float) -> void:
	var count: int = _count(8)
	var drop: float = _n("drop", 0.16)
	for i: int in count:
		var born: float = _time - i * _n("stagger", 0.03)
		if born < 0.0:
			continue
		var fall: float = clampf(born / drop, 0.0, 1.0)
		var after: float = born - drop
		var ground: Vector2 = Vector2(((i * 0.618 + _r(0)) - floorf(i * 0.618 + _r(0)) - 0.5) * _n("w", 200.0), (_r(i + 5) - 0.5) * _n("depth", 12.0))
		var way: Vector2 = Vector2(_n("slope", 0.25), 1.0).normalized()
		var tip: Vector2 = ground - way * _n("h", 260.0) * (1.0 - fall)
		var size: float = _n("len", 34.0) * (0.8 + 0.4 * _r(i + 9))
		var alpha: float = 1.0 - clampf(after / _n("stay", 0.2), 0.0, 1.0)
		if fall < 1.0:
			_needle(tip - way * size * 2.6, tip, size * 0.3, Color(tint, 0.5), 0.9)
		if alpha > 0.0 and (fall < 1.0 or recipe.get("stick", true)):
			_thing(str(recipe.get("kind", "arrow")), tip, rad_to_deg(way.angle()) + (_time * _n("spin", 0.0) if fall < 1.0 else 0.0), size, alpha)
		if after > 0.0 and after < 0.18:
			_glint(ground, size * 0.7 * (1.0 - after / 0.18), Color(core, 1.0))


# --- Fire, ice, lightning, earth --------------------------------------------------------------

## A row of flames. n, w, h.
func _shape_flames(_p: float) -> void:
	var alpha: float = _presence(0.12, 0.3)
	var count: int = _count(9)
	for i: int in count:
		var x: float = ((i + 0.5) / count - 0.5) * _n("w", 120.0)
		var middle: float = 1.0 - 0.45 * absf(x) / maxf(1.0, _n("w", 120.0) * 0.5)
		var flick: float = 0.75 + 0.25 * sin(_time * (13.0 + 5.0 * _r(i)) + i * 1.9)
		_tongue(Vector2(x, (_r(i + 3) - 0.5) * 6.0), _n("w", 120.0) / count * 1.7, _n("h", 60.0) * middle * flick * alpha, sin(_time * 9.0 + i) * 8.0, clampf(alpha * 1.4, 0.0, 1.0))


## Fire that climbs in a turning column. w, h.
func _shape_twister(_p: float) -> void:
	var alpha: float = _presence(0.12, 0.25)
	var rows: int = int(recipe.get("n", 7))
	for i: int in rows:
		var u: float = i / float(rows)
		var spin: float = _time * _n("speed", 700.0) + i * 65.0
		var shift: Vector2 = Vector2(sin(_time * 6.0 + u * 4.0) * 7.0 * u, -_n("h", 120.0) * u * alpha)
		_arc_blade(_n("w", 70.0) * 0.5 * (0.45 + 0.75 * u), _n("thick", 12.0), spin, spin + 220.0, 0.3, alpha, shift)


## Points bursting out of the ground across w, h high. kind: ice, rock or thorn.
## `run` makes them erupt one after another, moving forward.
func _shape_spikes(_p: float) -> void:
	var count: int = int(recipe.get("n", 7))
	var kind: String = str(recipe.get("kind", "ice"))
	for i: int in count:
		var born: float = _time - i * _n("run", 0.0)
		if born < 0.0:
			continue
		var u: float = (i + 0.5) / count
		var leaving: float = 1.0 if loop else clampf((life - _time) / 0.2, 0.0, 1.0)
		var grow: float = _out(born / 0.14) * leaving * _fade
		var height: float = _n("h", 70.0) * (0.6 + 0.6 * _r(i)) * (1.0 if recipe.has("run") else 1.25 - 1.1 * absf(u - 0.5)) * grow
		var half: float = _n("w", 160.0) / count * (0.62 if kind != "thorn" else 0.3)
		var foot: Vector2 = Vector2((u - 0.5) * _n("w", 160.0), (_r(i + 4) - 0.5) * 8.0)
		var tip: Vector2 = foot + Vector2((u - 0.5) * height * 0.7 + (_r(i + 8) - 0.5) * 14.0, -height)
		if height < 2.0:
			continue
		_solid([foot - Vector2(half, 0), foot.lerp(tip, 0.55) - Vector2(half * 0.75, 0), tip, foot.lerp(tip, 0.45) + Vector2(half * 0.75, 0), foot + Vector2(half, 0)], tint, clampf(grow * 2.0, 0.0, 1.0))
		if kind == "ice":
			_fan([foot - Vector2(half * 0.7, 0), foot.lerp(tip, 0.55) - Vector2(half * 0.55, 0), tip, foot - Vector2(half * 0.05, 0)], Color(core, 0.8 * grow))
		elif kind == "rock":
			_fan([foot.lerp(tip, 0.3) - Vector2(half * 0.5, 0), tip, foot.lerp(tip, 0.4) + Vector2(half * 0.1, 0)], Color(core, 0.5 * grow))


## A weathered pillar of stacked rock standing on the ground. w, h.
func _shape_stones(_p: float) -> void:
	var grow: float = _out(_time / 0.18) * _fade
	var half: float = _n("w", 46.0) * 0.5
	var tall: float = _n("h", 92.0) * grow
	for i: int in 4:
		var low: float = -tall * i / 4.0 + (5.0 if i == 0 else 1.0)
		var high: float = -tall * (i + 1) / 4.0
		var wide: float = half * (1.12 - 0.17 * i + 0.1 * (_r(i) - 0.5))
		var shift: float = (_r(i + 9) - 0.5) * 7.0
		_solid([Vector2(shift - wide, low), Vector2(shift - wide * 0.92, lerpf(low, high, 0.75)), Vector2(shift - wide * 0.62, high),
			Vector2(shift + wide * 0.7, high), Vector2(shift + wide, lerpf(low, high, 0.6)), Vector2(shift + wide * 0.94, low)], tint, _fade)
		_fan([Vector2(shift - wide * 0.78, lerpf(low, high, 0.25)), Vector2(shift - wide * 0.74, lerpf(low, high, 0.8)), Vector2(shift - wide * 0.5, high + 2.0),
			Vector2(shift + wide * 0.1, high + 2.0), Vector2(shift - wide * 0.3, lerpf(low, high, 0.4))], Color(core, 0.55 * _fade))


## Forked lightning striking down onto a strip w wide, or along `angle`. n, h.
func _shape_lightning(p: float) -> void:
	var beat: int = floori(_time / 0.05)
	var count: int = _count(1)
	var alpha: float = _fade if loop else 1.0 - _in(p)
	for i: int in count:
		if _time < i * _n("stagger", 0.0):
			continue
		var foot: Vector2 = Vector2(0.0 if count == 1 else ((i + 0.5) / count - 0.5) * _n("w", 200.0) + (_r(i + beat) - 0.5) * 20.0, 0)
		var way: Vector2 = _polar(_n("angle", -90.0), 1.0)
		var line: PackedVector2Array = PackedVector2Array([foot])
		for step: int in range(1, 9):
			line.append(foot + way * _n("h", 260.0) * step / 8.0 + way.orthogonal() * (_r(i * 8 + step + beat * 5) - 0.5) * _n("jag", 46.0))
		var wide: float = _n("size", 7.0) * (1.0 - 0.5 * p)
		for fork: int in [3, 5]:
			var twig: PackedVector2Array = [line[fork], line[fork] + Vector2((_r(fork + beat) - 0.5) * 70.0, 30.0) , line[fork] + Vector2((_r(fork + beat) - 0.5) * 120.0, 56.0)]
			_polyline(twig, Color(tint, alpha * 0.8), wide * 0.55)
		_polyline(line, Color(edge, alpha * 0.6), wide * 2.2)
		_polyline(line, Color(tint, alpha), wide * 1.4)
		_polyline(line, Color(core, alpha), wide * 0.55)


# --- Sky --------------------------------------------------------------------------------------

## A blazing disc with a restless edge. r.
func _shape_sun(p: float) -> void:
	var grow: float = _presence(0.25, 0.15) if loop else _out(p * 2.2) * clampf((1.0 - p) / 0.12, 0.0, 1.0)
	var radius: float = _n("r", 60.0) * grow
	if radius < 1.0:
		return
	_halo(Vector2.ZERO, Vector2.ONE * radius * 4.6, Color(tint, 0.75))
	for tone: Array in [[edge, 1.34], [tint, 1.18], [core, 0.86]]:
		var rim: PackedVector2Array = PackedVector2Array()
		for i: int in 36:
			rim.append(_polar(i * 10.0, radius * float(tone[1]) * (1.0 + (0.13 if i % 2 == 0 else -0.03) * sin(_time * 12.0 + i * 1.7))))
		_fan(rim, Color(tone[0], 1.0))


## A crescent moon, or with `eclipse` a black sun inside a ring of light. r.
func _shape_moon(p: float) -> void:
	var alpha: float = _presence(0.2, 0.3)
	var radius: float = _n("r", 46.0) * (0.75 + 0.25 * alpha)
	_halo(Vector2.ZERO, Vector2.ONE * radius * 4.0, Color(tint, 0.6 * alpha))
	if recipe.get("eclipse", false):
		var slide: float = (1.0 - _out(p * 3.0)) * radius * 1.6
		_circle(Vector2.ZERO, radius * 1.1, Color(tint, alpha))
		_circle(Vector2.ZERO, radius * 1.03, Color(core, alpha))
		_circle(Vector2(slide, -slide * 0.4), radius, Color(edge, alpha))
		return
	# Two arcs that meet at the horns: the round back, and a flatter one hollowing out the front.
	for tone: Array in [[edge, 1.09, 0.0], [tint, 1.0, 0.0], [core, 0.93, 0.13]]:
		var last: Array[Vector2] = []
		for i: int in 25:
			var t: float = i / 24.0 * 2.0 - 1.0
			var back: Vector2 = _polar(180.0 + _n("angle", 0.0) + t * 125.0, radius * float(tone[1]))
			var hollow: Vector2 = (Vector2(0.45 - float(tone[2]), 0.0) * radius + _polar(180.0 + t * 99.0, radius * 0.828)).rotated(deg_to_rad(_n("angle", 0.0)))
			if i > 0:
				_fan([last[0], back, hollow, last[1]], Color(tone[0], alpha))
			last = [back, hollow]


## A pair of wings opening from the shoulders. r.
func _shape_wings(p: float) -> void:
	var alpha: float = _presence(0.12, 0.3)
	var spread: float = (1.0 + 0.08 * sin(_time * 6.0)) if loop else _out(p * 2.5)
	var size: float = _n("r", 60.0)
	for side: float in [-1.0, 1.0]:
		# Feathers hang from an arm that rises from the shoulder and reaches out to the tip.
		for i: int in range(7, -1, -1):
			var u: float = i / 7.0
			var root: Vector2 = Vector2(side * (3.0 + u * size * 0.62 * spread), -sin(u * 2.0) * size * 0.5 * spread)
			var angle: float = deg_to_rad(lerpf(82.0, -22.0, u * spread))
			var way: Vector2 = Vector2(cos(angle) * side, sin(angle)) * size * (0.42 + 0.34 * u)
			_needle(root - way * 0.12, root + way * 1.05, size * 0.2 + 4.0, Color(edge, alpha * 0.8), 0.55)
			_needle(root - way * 0.1, root + way, size * 0.2, Color(tint, alpha), 0.55)
			_needle(root, root + way * 0.75, size * 0.08, Color(core, alpha), 0.5)


## The four open blades of a weather vane, turning. Each is folded along its middle, so it has a light and a dark half.
## r, n, speed.
func _shape_vane(p: float) -> void:
	var alpha: float = _presence(0.12, 0.25)
	var size: float = _n("r", 60.0) * (1.0 if loop else 0.5 + 0.5 * _out(p * 3.0))
	var turn: float = _time * _n("speed", 70.0) + (0.0 if loop else -200.0 * (1.0 - _out(p * 2.0)))
	var count: int = int(_n("n", 4))
	for i: int in count:
		var way: float = turn + i * 360.0 / count
		var tip: Vector2 = _polar(way, size)
		var front: Vector2 = _polar(way + 25.0, size * 0.62)
		var back: Vector2 = _polar(way - 13.0, size * 0.42)
		var root: Vector2 = _polar(way, size * 0.13)
		_solid([root, front, tip, back], tint, alpha)
		_fan([root, tip, back], Color(tint.lerp(edge, 0.45), alpha))
		_line(root, tip, Color(core, alpha), 2.0)
	_circle(Vector2.ZERO, size * 0.12 + 2.5, Color(edge, alpha))
	_circle(Vector2.ZERO, size * 0.12, Color(core, alpha))


## Great blades of wind that cross the whole ground, from the left and from the right in turn. n, w, r, thick, stagger.
## `c2` is the colour of those that come from the right.
func _shape_gale(_p: float) -> void:
	var near: Color = tint
	var near_edge: Color = edge
	for i: int in int(_n("n", 4)):
		var way: float = 1.0 if i % 2 == 0 else -1.0
		var u: float = (_time - i * _n("stagger", 0.22)) / _n("cross", 0.42)
		if u <= 0.0 or u >= 1.0:
			continue
		if way < 0.0 and recipe.has("c2"):
			tint = Color(str(recipe["c2"]))
			edge = tint.darkened(0.5)
		var lean: float = (0.16 if i % 4 < 2 else -0.16) * way
		_place(Vector2(way * (u - 0.5) * _n("w", 640.0), 0), lean + (0.0 if way > 0.0 else PI))
		for k: int in 2:
			_arc_blade(_n("r", 150.0) * (1.0 - 0.2 * k), _n("thick", 46.0) * (1.0 - 0.45 * k), -74.0, 74.0, 1.0, sin(PI * u) * (1.0 - 0.45 * k), Vector2(-_n("r", 150.0) * 0.7 - k * 34.0, 0))
		tint = near
		edge = near_edge
	_place(Vector2.ZERO)


## A flat ring that hangs in the air, such as a halo. r, sq.
func _shape_halo(_p: float) -> void:
	var alpha: float = _presence()
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in 33:
		line.append(_polar(i * 11.25, _n("r", 16.0), _n("sq", 0.3)) + Vector2(0, sin(_time * 2.5) * 1.5))
	_polyline(line, Color(edge, alpha * 0.8), _n("w", 3.0) + 3.0)
	_polyline(line, Color(tint, alpha), _n("w", 3.0))
	_polyline(line, Color(core, alpha), _n("w", 3.0) * 0.4)


## Stars that light up one after the other, with beams between them. n, w, h, size.
func _shape_constellation(_p: float) -> void:
	var alpha: float = _presence(0.1, 0.4)
	var count: int = int(_n("n", 6))
	var last: Vector2 = Vector2.ZERO
	for i: int in count:
		var born: float = clampf((_time - i * 0.07) / 0.14, 0.0, 1.0)
		var u: float = i / float(count - 1)
		var high: float = 0.2 if i % 2 == 0 else 0.86
		var spot: Vector2 = Vector2((u - 0.5) * _n("w", 400.0), -_n("h", 200.0) * (high + 0.09 * sin(i * 2.7)) + sin(_time * 2.0 + i) * 3.0)
		if i > 0 and born > 0.0:
			var tip: Vector2 = last.lerp(spot, born)
			var beat: float = 0.75 + 0.25 * sin(_time * 14.0 + i * 1.9)
			_line(last, tip, Color(edge, alpha * 0.5), 12.0)
			_line(last, tip, Color(tint, alpha * beat), 7.0)
			_line(last, tip, Color(core, alpha), 2.5)
		last = spot
	for i: int in count:
		if _time < i * 0.07:
			break
		var u: float = i / float(count - 1)
		var high: float = 0.2 if i % 2 == 0 else 0.86
		var spot: Vector2 = Vector2((u - 0.5) * _n("w", 400.0), -_n("h", 200.0) * (high + 0.09 * sin(i * 2.7)) + sin(_time * 2.0 + i) * 3.0)
		_glint(spot, _n("size", 24.0) * (1.0 + 0.15 * sin(_time * 6.0 + i)), Color(tint, alpha))
		_glint(spot, _n("size", 24.0) * 0.6, Color(core, alpha))


# --- Living things ----------------------------------------------------------------------------

## A spirit head that lunges forward with open jaws. kind: dragon, wolf, owl or wolf_face; size, reach.
func _shape_beast(p: float) -> void:
	var kind: String = str(recipe.get("kind", "dragon"))
	var alpha: float = clampf(p / 0.1, 0.0, 1.0) * (1.0 - _in((p - 0.55) / 0.45)) * _n("a", 0.95)
	var size: float = _n("size", 60.0) * (0.8 + 0.3 * _out(p * 2.0))
	var at: Vector2 = Vector2(_n("reach", 120.0) * _out(p * 1.5), 0).rotated(deg_to_rad(_n("angle", 0.0)))
	_place(at, deg_to_rad(_n("angle", 0.0)), Vector2.ONE * size / 60.0)
	if kind == "falcon":
		_draw_falcon(_presence(0.1, 0.25) * _n("a", 0.95))
	elif kind == "owl":
		_draw_owl(at, size / 60.0, p, alpha)
	elif kind == "wolf_face":
		_draw_wolf_face(at, size / 60.0, p, alpha)
	else:
		var gape: float = 8.0 + 14.0 * sin(PI * clampf(p * 1.3, 0.0, 1.0))
		# A streaming neck, the lower jaw, the upper jaw, then horns or ears.
		for i: int in 4:
			_needle(Vector2(-20 - i * 6, -12 + i * 8), Vector2(-100 - 14 * (i % 2), -20 + i * 13 + sin(_time * 14.0 + i) * 7.0), 22.0, Color(tint if i % 2 == 0 else edge, alpha * 0.75), 0.15)
		_solid([Vector2(-26, 4), Vector2(38, gape), Vector2(30, gape + 9), Vector2(-14, gape + 14)], tint, alpha)
		_solid([Vector2(-32, 2), Vector2(-26, -24), Vector2(4, -28), Vector2(26, -14 - gape * 0.3), Vector2(50, -8 - gape * 0.4), Vector2(46, -gape * 0.3), Vector2(0, 2)], tint, alpha)
		for i: int in 4:
			_fan([Vector2(8 + i * 10, -gape * 0.25), Vector2(16 + i * 10, -gape * 0.3), Vector2(13 + i * 10, 8 - gape * 0.2)], Color(core, alpha))
		if kind == "dragon":
			for y: float in [-22.0, -14.0]:
				_needle(Vector2(-10, y), Vector2(-58, y - 26), 11.0, Color(core, alpha), 0.2)
		else:
			_solid([Vector2(-22, -20), Vector2(-26, -48), Vector2(-4, -25)], tint, alpha)
		_needle(Vector2(2, -18), Vector2(18, -13), 7.0, Color(core, alpha))
	_place(Vector2.ZERO)


## A falcon seen from the side, flying forward: long pointed wings that beat, a hooked beak and a narrow tail.
## `tail` adds streaming plumes, as a phoenix has.
func _draw_falcon(alpha: float) -> void:
	var beat: float = sin(_time * _n("beat", 11.0))
	for i: int in int(_n("tail", 0.0)):
		var end: Vector2 = Vector2(-104.0 - 14.0 * (i % 2), (i - 1) * 17.0 + sin(_time * 10.0 + i * 1.6) * 9.0)
		_needle(Vector2(-30, 2), end, 15.0, Color(edge, alpha * 0.8), 0.7)
		_needle(Vector2(-30, 2), end * 0.96, 9.0, Color(tint if i % 2 == 0 else core, alpha), 0.7)
	_solid([Vector2(-22, -3), Vector2(-60, -9), Vector2(-64, 0), Vector2(-58, 8), Vector2(-22, 6)], tint.lerp(edge, 0.25), alpha)
	_falcon_wing(Vector2(12, -6), beat * 0.8, 0.8, tint.lerp(edge, 0.45), alpha)
	_solid([Vector2(-28, 0), Vector2(-8, -10), Vector2(14, -11), Vector2(23, -15), Vector2(33, -14), Vector2(37, -8), Vector2(33, -1), Vector2(14, 9), Vector2(-10, 9)], tint, alpha)
	_fan([Vector2(-14, 5), Vector2(10, 0), Vector2(29, -3), Vector2(13, 8), Vector2(-8, 8)], Color(core, alpha))
	_fan([Vector2(34, -12), Vector2(42, -8), Vector2(41, -1), Vector2(37, -5), Vector2(34, -5)], Color("ffb03c", alpha))
	_circle(Vector2(30, -9), 2.6, Color("241a2c", alpha))
	_falcon_wing(Vector2(3, -5), beat, 1.0, tint, alpha)


## Four long feathers that share one bent leading edge, the outermost the longest.
func _falcon_wing(root: Vector2, beat: float, size: float, color: Color, alpha: float) -> void:
	var wrist: Vector2 = root + Vector2(14, -25 + 13.0 * beat) * size
	var tip: Vector2 = wrist + Vector2(-62, -40 + 34.0 * beat) * size
	for i: int in 5:
		var u: float = i / 4.0
		var from: Vector2 = root.lerp(wrist, 1.0 - u * 0.8)
		var to: Vector2 = tip.lerp(root + Vector2(-34, 4) * size, u)
		_needle(from, to, (24.0 - i * 1.5) * size, Color(edge, alpha), 0.3)
		_needle(from.lerp(to, 0.03), from.lerp(to, 0.95), (18.0 - i * 1.5) * size, Color(color if i % 2 == 0 else color.lerp(core, 0.35), alpha), 0.3)
	_solid([root + Vector2(-9, 3) * size, root + Vector2(9, 2) * size, wrist + Vector2(3, 0), wrist + Vector2(-8, -3) * size], color, alpha)


## Owls glide in upright and facing the player, whichever way they travel.
func _draw_owl(at: Vector2, grow: float, p: float, alpha: float) -> void:
	_place(at, 0.0, Vector2.ONE * grow)
	var flap: float = sin(p * 16.0) * 12.0
	for side: float in [-1.0, 1.0]:
		for i: int in 5:
			var tip: Vector2 = Vector2(side * (66.0 - i * 9.0), -26.0 + i * 14.0 - flap)
			_needle(Vector2(side * 10.0, -4.0 + i * 4.0), tip * 1.07, 19.0, Color(edge, alpha), 0.6)
			_needle(Vector2(side * 10.0, -4.0 + i * 4.0), tip, 14.0, Color(tint, alpha), 0.6)
	_solid([Vector2(-20, -16), Vector2(-22, -40), Vector2(-8, -31), Vector2(8, -31), Vector2(22, -40), Vector2(20, -16), Vector2(19, 12), Vector2(0, 32), Vector2(-19, 12)], tint, alpha)
	for side: float in [-1.0, 1.0]:
		_circle(Vector2(side * 9.0, -14), 9.5, Color(edge, alpha))
		_circle(Vector2(side * 9.0, -14), 7.5, Color(core, alpha))
		_circle(Vector2(side * 8.0, -13), 3.5, Color("241a2c", alpha))
	_fan([Vector2(-4, -8), Vector2(4, -8), Vector2(0, 2)], Color("ffb03c", alpha))
	for i: int in 3:
		_line(Vector2(-7 + i * 7, 8), Vector2(-4 + i * 7, 12), Color(edge, alpha), 2.0)


## A great wolf looking straight at the player, howling as it fades.
func _draw_wolf_face(at: Vector2, grow: float, p: float, alpha: float) -> void:
	_place(at, 0.0, Vector2.ONE * grow)
	var gape: float = 15.0 * _out(clampf((p - 0.25) * 4.0, 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for i: int in 5:  # the ruff
			var tip: Vector2 = Vector2(side * (62.0 - i * 8.0), -8.0 + i * 15.0 + sin(_time * 9.0 + i) * 3.0)
			_needle(Vector2(side * 14.0, -8.0 + i * 5.0), tip, 19.0, Color(edge if i % 2 == 0 else tint, alpha * 0.9), 0.4)
		_solid([Vector2(side * 10, -28), Vector2(side * 27, -62), Vector2(side * 36, -14)], tint, alpha)
		_fan([Vector2(side * 18, -28), Vector2(side * 27, -52), Vector2(side * 31, -20)], Color(edge, alpha))
	_solid([Vector2(-10, 18), Vector2(10, 18), Vector2(8, 26 + gape), Vector2(0, 30 + gape), Vector2(-8, 26 + gape)], tint, alpha)
	_fan([Vector2(-7, 18), Vector2(7, 18), Vector2(5, 22 + gape), Vector2(-5, 22 + gape)], Color(edge, alpha))
	_solid([Vector2(-36, -14), Vector2(-18, -34), Vector2(18, -34), Vector2(36, -14), Vector2(30, 6), Vector2(15, 20), Vector2(-15, 20), Vector2(-30, 6)], tint, alpha)
	_fan([Vector2(-11, 0), Vector2(0, -8), Vector2(11, 0), Vector2(15, 18), Vector2(0, 25), Vector2(-15, 18)], Color(core, alpha))
	_fan([Vector2(-6, 6), Vector2(6, 6), Vector2(0, 14)], Color("241a2c", alpha))
	for side: float in [-1.0, 1.0]:
		_fan([Vector2(side * 9, -7), Vector2(side * 14, -14), Vector2(side * 26, -17), Vector2(side * 20, -7)], Color("241a2c", alpha))
		_circle(Vector2(side * 17, -11), 3.0, Color("ffe27a", alpha))
		_fan([Vector2(side * 5, 20), Vector2(side * 11, 18), Vector2(side * 8, 32)], Color("ffffff", alpha))


## A beast's paw print. As a mark it hangs in the air and beats. size.
func _shape_paw(p: float) -> void:
	var alpha: float = _presence(0.12, 0.3)
	var grow: float = _n("size", 16.0) * ((1.0 + 0.1 * sin(_time * 7.0)) if loop else 1.5 - 0.5 * _out(p * 3.0))
	var bob: Vector2 = Vector2(0, sin(_time * 3.0) * 2.5) if loop else Vector2.ZERO
	for tone: Array in [[edge, 2.5], [tint, 0.0]]:
		var color: Color = Color(tone[0], alpha)
		_circle(bob + Vector2(0, grow * 0.3), grow * 0.52 + float(tone[1]), color)
		for side: float in [-1.0, 1.0]:
			_circle(bob + Vector2(side * grow * 0.72, -grow * 0.2), grow * 0.24 + float(tone[1]), color)
			_circle(bob + Vector2(side * grow * 0.28, -grow * 0.58), grow * 0.26 + float(tone[1]), color)
	_circle(bob + Vector2(-grow * 0.12, grow * 0.16), grow * 0.16, Color(core, alpha * 0.8))


## Curling brambles growing out of the ground. n, w, h.
func _shape_vines(_p: float) -> void:
	var alpha: float = _presence(0.2, 0.3)
	var count: int = int(recipe.get("n", 6))
	for i: int in count:
		var foot: Vector2 = Vector2(((i + 0.5) / count - 0.5) * _n("w", 200.0), (_r(i) - 0.5) * 8.0)
		var turn: float = 1.0 if i % 2 == 0 else -1.0
		var height: float = _n("h", 60.0) * (0.7 + 0.6 * _r(i + 5))
		var line: PackedVector2Array = PackedVector2Array()
		for step: int in 12:
			var u: float = step / 11.0 * alpha
			line.append(foot + Vector2(turn * (sin(u * 5.0 + sin(_time * 2.0 + i) * 0.3) * 17.0 + u * 12.0), -height * (u - 0.35 * u * u * u)))
		_polyline(line, Color(edge, alpha), 8.0)
		_polyline(line, Color(tint, alpha), 4.5)
		for step: int in range(2, 11, 2):
			var side: Vector2 = (line[step + 1] - line[step - 1]).orthogonal().normalized() * (9.0 if step % 4 == 0 else -9.0)
			_fan([line[step] - side.orthogonal() * 0.35, line[step] + side, line[step] + side.orthogonal() * 0.35], Color(core, alpha))


# --- Smoke, sight and glass -------------------------------------------------------------------

## Rolling puffs. n, w, h, size.
func _shape_smoke(p: float) -> void:
	var alpha: float = _presence(0.12, 0.4)
	for i: int in _count(9):
		var q: float = fposmod(_time * 0.35 + _r(i), 1.0) if loop else p
		var spread: float = 1.0 if loop else 0.35 + 0.65 * _out(p * 1.6)
		var spot: Vector2 = Vector2((_r(i + 7) - 0.5) * _n("w", 80.0) * spread + sin(_time * 1.6 + i) * 8.0, (0.5 - _r(i + 11)) * _n("h", 50.0) - q * 16.0)
		var size: float = _n("size", 18.0) * (0.6 + 0.7 * _r(i + 19)) * (0.7 + 0.5 * q)
		var level: float = alpha * _n("a", 0.6) * (sin(PI * q) if loop else 1.0 - _in(p))
		_circle(spot, size, Color(edge, level * 0.8))
		_circle(spot - Vector2(size, size) * 0.16, size * 0.78, Color(tint, level))


## A sight that closes in on its mark. r.
func _shape_reticle(p: float) -> void:
	var alpha: float = _presence(0.08, 0.2)
	var radius: float = _n("r", 26.0) * (1.0 if loop else 1.0 + 1.6 * (1.0 - _out(p * 2.2)))
	for tone: Array in [[edge, 5.5], [tint, 2.5]]:
		_ring(Vector2.ZERO, radius + float(tone[1]) * 0.5, float(tone[1]), Color(tone[0], alpha))
		for i: int in 4:
			_line(_polar(i * 90.0 + _time * _n("speed", 60.0), radius * 0.55), _polar(i * 90.0 + _time * _n("speed", 60.0), radius * 1.4), Color(tone[0], alpha), float(tone[1]))
	_circle(Vector2.ZERO, 2.5, Color(core, alpha))


## Two crossed rapiers with a petal where they meet, over the Duelist's Rival. size.
func _shape_rapiers(_p: float) -> void:
	var alpha: float = _presence(0.12, 0.2)
	var size: float = _n("size", 22.0) * (1.0 + 0.05 * sin(_time * 4.0) + 0.9 * (1.0 - _out(_time * 5.0)))
	for way: int in [1, -1]:
		var line: Vector2 = Vector2(way * 0.62, 0.78)
		var side: Vector2 = line.orthogonal()
		var grip: Vector2 = -line * size * 0.55
		_solid([line * size, grip + side * size * 0.13, grip - side * size * 0.13], core, alpha, 2.5)
		_line(grip - side * size * 0.3, grip + side * size * 0.3, Color(edge, alpha), size * 0.26)
		_line(grip - side * size * 0.24, grip + side * size * 0.24, Color(tint, alpha), size * 0.12)
		_line(grip, grip - line * size * 0.34, Color(edge, alpha), size * 0.22)
		_circle(grip - line * size * 0.36, size * 0.13, Color(tint, alpha))
	_circle(Vector2(0, size * 0.02), size * 0.26, Color(edge, alpha))
	_circle(Vector2(0, size * 0.02), size * 0.17, Color(tint, alpha))


## Tall panes of glass standing around the hero. n, r, h.
func _shape_panes(p: float) -> void:
	var alpha: float = _presence(0.15, 0.25)
	var count: int = int(recipe.get("n", 4))
	for i: int in count:
		var angle: float = i * 360.0 / count + _time * _n("speed", 50.0)
		var spot: Vector2 = _polar(angle, _n("r", 40.0) * (1.0 if loop else _out(p * 2.5)), 0.28)
		var half: float = _n("h", 60.0) * 0.5
		var thin: float = _n("w", 13.0) * (0.35 + 0.65 * absf(sin(deg_to_rad(angle))))
		_solid([spot + Vector2(0, -half), spot + Vector2(thin, -half * 0.4), spot + Vector2(thin, half * 0.4), spot + Vector2(0, half), spot + Vector2(-thin, half * 0.4), spot + Vector2(-thin, -half * 0.4)], tint, alpha * _n("a", 0.5), 1.5)
		_line(spot + Vector2(-thin * 0.4, half * 0.4), spot + Vector2(thin * 0.5, -half * 0.45), Color(core, alpha), 2.0)


## A long ribbon trailing behind a dash. len, w, wave.
func _shape_ribbon(p: float) -> void:
	var alpha: float = _presence(0.06, 0.25)
	for band: int in int(recipe.get("n", 2)):
		for tone: Array in [[edge, 3.0], [tint, 0.0], [core, -_n("w", 14.0) * 0.55]]:
			var upper: PackedVector2Array = PackedVector2Array()
			var lower: PackedVector2Array = PackedVector2Array()
			for i: int in 18:
				var u: float = i / 17.0
				var spot: Vector2 = Vector2(-u * _n("len", 160.0) * _out(p * 3.0 + 0.1), sin(u * 7.0 - _time * 12.0 + band * 2.4) * _n("wave", 9.0) + (band - 0.5) * _n("gap", 16.0))
				var half: float = maxf(0.0, (_n("w", 14.0) + float(tone[1])) * 0.5 * sin(PI * minf(1.0, 0.12 + u)) * (1.0 - p * 0.6))
				upper.append(spot - Vector2(0, half))
				lower.append(spot + Vector2(0, half))
			_strip(upper, lower, Color(tone[0], alpha))
