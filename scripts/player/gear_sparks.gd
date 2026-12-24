class_name GearSparks
extends Node2D
## Quiet motion for the best gear: stars that twinkle along a weapon, and a small aura for a full top-tier outfit.
## Kept faint and close to the hero, so skills and boss warnings always read first. Off with "Full skill effects".

const OUTFIT: Array[String] = ["hat", "top", "bottom", "shoes", "gloves", "weapon"]

var color: Color = Color.WHITE
var strength: int = 0  # 4 legendary, 5 mythic
var along: float = 0.0  # weapon length; 0 draws the aura instead
var _time: float = randf() * 10.0


func setup(gem: Color, tier: int, length: float = 0.0) -> void:
	color = gem.lightened(0.25)
	strength = tier
	along = length
	visible = tier >= 4
	set_process(visible)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not FxBase.full():
		return
	if along > 0.0:
		for i: int in strength - 1:
			var life: float = fposmod(_time * 0.45 + i * 0.37, 1.0)
			var side: float = sin(i * 2.4 + floorf(_time * 0.45 + i * 0.37) * 1.9)
			_star(Vector2(along * (0.35 + 0.6 * fposmod(i * 0.43 + floorf(_time * 0.45 + i * 0.37) * 0.29, 1.0)), side * 12.0 - life * 6.0), 8.5 * sin(life * PI), Color(color, 0.95))
		return
	# A soft ring on the ground, then motes that rise and fade.
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.3))
	var breath: float = 0.5 + 0.5 * sin(_time * 1.8)
	draw_circle(Vector2.ZERO, 27.0, Color(color, 0.10 + 0.05 * breath))
	draw_arc(Vector2.ZERO, 27.0 + breath, 0.0, TAU, 40, Color(color, 0.35), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for i: int in 6 if strength >= 5 else 4:
		var life: float = fposmod(_time * 0.28 + i * 0.381, 1.0)
		var spot: Vector2 = Vector2(sin(i * 2.1 + _time * 0.6) * 25.0, -4.0 - life * 58.0)
		_star(spot, 3.2 * sin(life * PI), Color(color, 0.7))
	if strength >= 5:  # a slow halo of shards behind the shoulders
		var middle: Vector2 = Vector2(-2, -44)
		draw_arc(middle, 31.0, 0.0, TAU, 48, Color(color, 0.28), 1.5, true)
		for i: int in 8:
			var way: Vector2 = Vector2.from_angle(_time * 0.35 + i * TAU / 8.0)
			var out: float = 34.0 + 1.5 * sin(_time * 2.0 + i)
			var wide: Vector2 = way.orthogonal() * 2.2
			draw_colored_polygon(PackedVector2Array([middle + way * (out - 4.0), middle + way * out + wide, middle + way * (out + 7.0), middle + way * out - wide]), Color(color, 0.55))


func _star(at: Vector2, size: float, tone: Color) -> void:
	if size < 0.4:
		return
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 8:
		points.append(at + Vector2.from_angle(i * PI / 4.0) * size * (1.0 if i % 2 == 0 else 0.24))
	draw_colored_polygon(points, tone)
	draw_circle(at, size * 0.2, Color(1, 1, 1, tone.a))
