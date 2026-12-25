class_name Hazard
extends Node2D
## A telegraphed area attack: shows a warning, then strikes.

const DIR: String = "res://assets/sprites/fx/"
## Each art has one shape: pillars rise, falls drop, waves roll along the floor, clouds hang in the air.
const SHAPES: Dictionary = {
	"root": "pillar", "geyser": "pillar", "ice": "pillar", "spout": "pillar", "lightning": "pillar", "beam": "pillar",
	"thorn": "pillar", "antler": "pillar", "seed": "fall", "lightdrop": "fall", "petals": "wave", "aurora": "wave",
	"spores": "cloud", "dust": "cloud",
	"acorn": "fall", "bubble": "fall", "icicle": "fall", "sunstone": "fall", "hail": "fall", "comet": "fall",
	"wave": "wave", "tide": "wave", "frostwave": "wave", "dune": "wave", "gust": "wave", "eclipse": "wave",
}
const SPLASH: Dictionary = {
	"acorn": Color("d9a86a"), "bubble": Color("9fe4f0"), "icicle": Color("cfeeff"),
	"sunstone": Color("ffb45e"), "hail": Color("d6f0ff"), "comet": Color("ffe07a"),
	"seed": Color("d9b8ff"), "lightdrop": Color("8fffe0"),
}
const CLOUDS: Dictionary = {"spores": Color("a6d65a"), "dust": Color("b79ae8")}
const CLOUD_TIME: float = 2.4
const SPINNING: Array[String] = ["acorn", "sunstone", "hail", "lightdrop"]

var kind: String = "root"
var area: Rect2 = Rect2()
var delay: float = 1.0
var attack: float = 10.0
var source: Dictionary = {}
var direction: int = -1
var shape: String = "pillar"
var _time: float = 0.0
var _struck: bool = false
var _done: bool = false
var _sprite: Sprite2D = Sprite2D.new()
var _x: float = 0.0


func _ready() -> void:
	shape = SHAPES[kind]
	if shape != "cloud":
		_sprite.texture = load(DIR + "hazard_%s.png" % kind)
	_sprite.visible = false
	_sprite.flip_h = direction > 0
	add_child(_sprite)
	_x = area.position.x


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time < delay:
		return
	if not _struck:
		_struck = true
		_sprite.visible = true
		Sound.play("root" if shape != "fall" else "drop")
		if shape == "pillar":
			Game.world.shake(3.0)
	var active: float = _time - delay
	var hit: Rect2 = area
	match shape:
		"pillar":
			var rise: float = clampf(active / 0.12, 0.0, 1.0) * clampf((0.85 - active) / 0.25, 0.0, 1.0)
			_fit(area.size.y)
			_sprite.scale.y *= maxf(rise, 0.01)
			_sprite.position = Vector2(area.get_center().x, area.end.y - area.size.y * rise * 0.5)
			hit = Rect2(area.position.x, area.end.y - area.size.y * rise, area.size.x, area.size.y * rise)
			_finish(active > 0.85)
		"fall":
			var y: float = area.position.y + 0.5 * 900.0 * active * active
			_fit(30.0)
			_sprite.rotation = active * 5.0 if kind in SPINNING else 0.0
			_sprite.position = Vector2(area.get_center().x, y)
			hit = Rect2(area.get_center().x - 13.0, y - 13.0, 26.0, 26.0)
			if y >= area.end.y - 10.0:
				Game.world.vfx("impact", Vector2(area.get_center().x, area.end.y - 12.0), SPLASH[kind], 1, 0.7)
				_finish(true)
		"cloud":
			hit = area.grow_individual(-area.size.x * 0.12, -10, -area.size.x * 0.12, 0)
			_finish(active > CLOUD_TIME)
		"wave":
			_x += direction * 260.0 * delta
			_fit(area.size.y * 1.5)
			_sprite.position = Vector2(_x + area.size.x * 0.5, area.get_center().y - 4.0)
			hit = Rect2(_x, area.position.y, area.size.x, area.size.y)
			_finish(_x < 0.0 or _x > Game.world.map.bounds().end.x)
	var player: Player = Game.player
	if not _done and player != null and hit.intersects(player.hurt_rect()):
		player.hurt(source, attack, hit.get_center().x)


func _fit(height: float) -> void:
	var factor: float = height / _sprite.texture.get_height()
	_sprite.scale = Vector2(factor, factor)


func _finish(done: bool) -> void:
	if done:
		_done = true
		queue_free()


func _draw() -> void:
	if _time >= delay:
		if shape == "cloud":
			_puffs()
		return
	var pulse: float = 0.22 + (0.0 if Settings.get_value("fewer_flashes") else 0.16 * sin(_time * 14.0))
	var safe: bool = Settings.get_value("safe_colors")
	if safe:
		pulse += 0.3
	var warn: Color = Color(1.0, 0.92, 0.2) if safe else Color(1.0, 0.35, 0.2)
	var fill: float = clampf(_time / delay, 0.0, 1.0)
	if shape == "wave":
		var left: float = 0.0 if direction < 0 else area.position.x
		var right: float = area.end.x if direction < 0 else Game.world.map.bounds().end.x
		var strip: Rect2 = Rect2(left, area.position.y, right - left, area.size.y)
		draw_rect(strip, Color(warn, pulse * 0.6))
		if safe:
			_stripes(strip)
		return
	draw_rect(area, Color(warn, pulse * (0.45 if shape == "fall" else 0.8)))
	if safe:
		_stripes(area)
	draw_rect(Rect2(area.position.x, area.end.y - 5.0, area.size.x * fill, 5.0), Color(1.0, 0.55, 0.25, 0.9) if not safe else Color.WHITE)


## Soft round puffs drifting about, with a rim that shows how far they reach.
func _puffs() -> void:
	var active: float = _time - delay
	var alpha: float = clampf(active / 0.25, 0.0, 1.0) * clampf((CLOUD_TIME - active) / 0.5, 0.0, 1.0)
	var tint: Color = CLOUDS[kind]
	for i: int in 9:
		var spot: Vector2 = Vector2(area.position.x + area.size.x * (0.1 + 0.1 * i), area.end.y - 14.0 - 40.0 * absf(sin(i * 2.4 + active * 0.7)))
		draw_circle(spot, 21.0 + 3.0 * sin(active * 3.0 + i), Color(tint.darkened(0.55), 0.28 * alpha))
		draw_circle(spot, 17.0 + 3.0 * sin(active * 3.0 + i), Color(tint, 0.4 * alpha))


## Slanted dark lines, so the danger area is a pattern and not only a colour.
func _stripes(where: Rect2) -> void:
	var lines: PackedVector2Array = []
	var x: float = where.position.x - where.size.y
	while x < where.end.x:
		# The line runs from (x, bottom) up to (x + height, top); keep the part inside the area.
		var from: float = maxf(x, where.position.x)
		var to: float = minf(x + where.size.y, where.end.x)
		if to > from:
			lines.append(Vector2(from, where.end.y - (from - x)))
			lines.append(Vector2(to, where.end.y - (to - x)))
		x += 22.0
	if not lines.is_empty():
		draw_multiline(lines, Color(0.12, 0.08, 0.1, 0.6), 3.0)
	draw_rect(where, Color(0.12, 0.08, 0.1, 0.8), false, 2.0)
