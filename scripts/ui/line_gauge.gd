class_name LineGauge
extends Control
## What the hero's job line adds under the health bar: Edge for the sword line, orders and the marked enemy for the
## hunter line. Jobs without either show nothing.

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
	var key: String = "%d/%d %d %s %d %d" % [gauge.value, gauge.most(), ceili(_flash * 10.0), pack.order, ceili(pack.mark_time), ceili(pack.frenzy)]
	if key == _key:
		return
	_key = key
	if gauge.most() > 0:
		_note.text = str(gauge.rules()["name"])
		_note.position = Vector2(gauge.most() * 24.0 + 10.0, 2)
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
		for i: int in gauge.most():
			var lit: bool = i < gauge.value
			var color: Color = Color("fff0a8") if full else Color("ffc94a")
			_blade(Vector2(12.0 + i * 24.0, 13.0), (1.25 if lit and _flash > 0.0 and i == gauge.value - 1 else 1.0), color if lit else Color("6b5a4c"))
		return
	var hunting: bool = Game.player.pack.order == Pack.HUNT
	_paw(Vector2(14, 15), Color("ffb45e") if hunting else Color("8fc1ff"))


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
