class_name LineGauge
extends Control
## What the hero's job line adds under the health bar: its gauge, or orders and the marked enemy for the hunter
## line. Jobs without either show nothing.

const DARK: Color = Color("3a2a22")

var _note: Label = UiTheme.label("", 14, UiTheme.CREAM, true)
var _key: String = ""
var _flash: float = 0.0
var _last: int = 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(240, 26)
	visible = false
	add_child(_note)


func _process(delta: float) -> void:
	if Game.hero == null or not is_instance_valid(Game.player):
		return
	var gauge: Gauge = Game.player.gauge
	var pack: Pack = Game.player.pack
	visible = gauge.most() > 0 or not pack.pets.is_empty()
	if not visible:
		return
	if gauge.value > _last:
		_flash = 1.0
	_last = gauge.value
	_flash = maxf(0.0, _flash - delta * 3.0)
	var target: Monster = pack.marked()
	var key: String = "%s %d/%d %d %s %d %d" % [Game.player.style.note(), gauge.value, gauge.most(), ceili(_flash * 10.0), pack.order, ceili(pack.mark_time), ceili(pack.frenzy)]
	if key == _key:
		return
	_key = key
	if gauge.most() > 0:
		_note.text = Game.player.style.note()
		_note.position = Vector2(gauge.most() * _step(gauge) + 10.0, 2)
	else:
		_note.text = ("Hunt" if pack.order == Pack.HUNT else "Guard") if pack.order_skill() != "" else "Pack"
		if pack.frenzy > 0.0:
			_note.text += "  Frenzy %ds" % ceili(pack.frenzy)
		if target != null:
			_note.text += "  %s %ds" % [target.def["name"], ceili(pack.mark_time)]
		_note.position = Vector2(34, 2)
	queue_redraw()


func _draw() -> void:
	var gauge: Gauge = Game.player.gauge
	if gauge.most() > 0:
		var full: bool = gauge.value == gauge.most()
		var tone: Color = Color(str(gauge.rules().get("c", "ffc94a")))
		for i: int in gauge.most():
			var lit: bool = i < gauge.value
			var color: Color = (tone.lightened(0.45) if full else tone) if lit else Color("6b5a4c")
			var grow: float = 1.25 if lit and _flash > 0.0 and i == gauge.value - 1 else 1.0
			_pip(str(gauge.rules().get("icon", "sword")), Vector2(12.0 + i * _step(gauge), 13.0), grow, color)
		return
	var hunting: bool = Game.player.pack.order == Pack.HUNT
	_paw(Vector2(14, 15), Color("ffb45e") if hunting else Color("8fc1ff"))


func _step(gauge: Gauge) -> float:
	return 24.0 if gauge.most() <= 5 else 19.0


## One step of the gauge, in the shape the job asks for.
func _pip(icon: String, at: Vector2, grow: float, color: Color) -> void:
	var shape: PackedVector2Array = []
	match icon:
		"sword":
			_blade(at, grow, color)
			return
		"rise": shape = [Vector2(0, -9), Vector2(8, 0), Vector2(8, 7), Vector2(0, -1), Vector2(-8, 7), Vector2(-8, 0)]
		"rock": shape = [Vector2(-9, 4), Vector2(-7, -5), Vector2(0, -9), Vector2(8, -5), Vector2(9, 5), Vector2(3, 9), Vector2(-5, 8)]
		"flame": shape = [Vector2(0, -11), Vector2(4, -4), Vector2(7, 2), Vector2(5, 8), Vector2(0, 10), Vector2(-5, 8), Vector2(-7, 2), Vector2(-5, -3), Vector2(-2, -2)]
		"bolt": shape = [Vector2(3, -11), Vector2(-7, 2), Vector2(-1, 2), Vector2(-3, 11), Vector2(7, -3), Vector2(1, -3)]
		"bolt_ammo": shape = [Vector2(0, -11), Vector2(4, -4), Vector2(2, -4), Vector2(2, 5), Vector2(5, 10), Vector2(0, 7), Vector2(-5, 10), Vector2(-2, 5), Vector2(-2, -4), Vector2(-4, -4)]
		"cut": shape = [Vector2(9, -9), Vector2(4, 2), Vector2(-9, 9), Vector2(-3, -2)]
		"feather": shape = [Vector2(-9, 10), Vector2(-7, 1), Vector2(-2, -6), Vector2(9, -10), Vector2(7, 0), Vector2(1, 6), Vector2(-5, 7)]
		"moon":
			for i: int in 9:
				shape.append(Vector2.from_angle(deg_to_rad(70.0 + i * 27.5)) * 9.0)
			for i: int in 7:
				shape.append(Vector2(5, 0) + Vector2.from_angle(deg_to_rad(265.0 - i * 28.0)) * 8.0)
		"sun":
			for i: int in 16:
				shape.append(Vector2.from_angle(i * TAU / 16.0) * (10.0 if i % 2 == 0 else 6.5))
	for i: int in shape.size():
		shape[i] = at + shape[i] * grow
	draw_colored_polygon(shape, color)
	shape.append(shape[0])
	draw_polyline(shape, DARK, 2.0, true)


## A small upright sword.
func _blade(at: Vector2, grow: float, color: Color) -> void:
	for tone: Array in [[DARK, 2.0], [color, 0.0]]:
		var r: float = float(tone[1])
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(0, -12 - r) * grow, at + Vector2(3.5 + r, -7) * grow, at + Vector2(3.5 + r, 5 + r) * grow,
			at + Vector2(-3.5 - r, 5 + r) * grow, at + Vector2(-3.5 - r, -7) * grow]), tone[0])
		draw_rect(Rect2(at + Vector2(-7 - r, 4 - r) * grow, Vector2(14 + r * 2.0, 3 + r * 2.0) * grow), tone[0])
		draw_rect(Rect2(at + Vector2(-1.5 - r, 6) * grow, Vector2(3 + r * 2.0, 5 + r) * grow), tone[0])


func _paw(at: Vector2, color: Color) -> void:
	for tone: Array in [[DARK, 2.0], [color, 0.0]]:
		var r: float = float(tone[1])
		draw_circle(at + Vector2(0, 3), 6.0 + r, tone[0])
		for i: int in 4:
			draw_circle(at + Vector2(-8.0 + i * 5.33, -3.0 - (3.5 if i in [1, 2] else 0.0)), 2.6 + r, tone[0])
