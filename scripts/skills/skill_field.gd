class_name SkillField
extends Node2D
## A patch of ground or air left by a skill that keeps striking monsters inside it.

const MOTES: int = 16

var player: Player = null
var spec: Dictionary = {}
var area: Rect2 = Rect2()
var life: float = 5.0
var every: float = 0.5
var _time: float = 0.0
var _next: float = 0.0


func _ready() -> void:
	var look: Dictionary = spec.get("fx", {})
	for data: Dictionary in look.get("field", []):
		var layer: Fx = Fx.new()
		layer.setup(data.merged({"life": life}, true), Color(str(spec["tint"])))
		layer.position = Vector2(area.get_center().x + float(data.get("x", 0)), area.end.y - 4.0 + float(data.get("y", 0)))
		add_child(layer)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= life or not is_instance_valid(player) or player.dead:
		queue_free()
		return
	if _time < _next:
		return
	_next += every
	var spot: Vector2 = area.position + Vector2(Game.rng.randf(), Game.rng.randf_range(0.35, 0.85)) * area.size
	var look: Dictionary = spec.get("fx", {})
	if look.has("tick"):
		Game.world.fx(look["tick"], spot, Color(str(spec["tint"])))
		Sound.play(str(look.get("tick_sound", "swing")))
	else:
		Game.world.vfx(str(spec["vfx"]), spot, Color(str(spec["tint"])), 1, area.size.x / 260.0)
	SkillCaster.hit_area(player, area, spec)
	var pull: float = float((spec.get("skill", {}) as Dictionary).get("pull", 0.0))
	if pull > 0.0:
		for monster: Monster in Game.world.monsters():
			var gap: float = area.get_center().x - monster.global_position.x
			if monster.is_hittable() and absf(gap) > 20.0 and area.grow(90.0).intersects(monster.hurt_rect()):
				monster.shove(signf(gap) * minf(pull, absf(gap) * 5.0))
	if float(spec.get("heal_pct", 0.0)) > 0.0 and Game.world.shared != null:
		Game.world.shared.heal(float(spec["heal_pct"]) / 100.0, area)
	if float(spec.get("heal_pct", 0.0)) > 0.0 and area.intersects(player.hurt_rect()):
		player.restore(ceili(float(spec["heal_pct"]) / 100.0 * float(Game.stats()["max_hp"])), 0)


func _draw() -> void:
	if (spec.get("fx", {}) as Dictionary).has("field"):
		return
	var tint: Color = Color(str(spec["tint"]))
	var fade: float = clampf(minf(_time / 0.25, (life - _time) / 0.5), 0.0, 1.0)
	var pulse: float = 0.85 + 0.15 * sin(_time * 7.0)
	var base: Vector2 = Vector2(area.get_center().x, area.end.y - 4.0)
	draw_set_transform(base, 0.0, Vector2(1.0, 0.16))
	for ring: Array in [[0.5, 0.16], [0.4, 0.2], [0.26, 0.24]]:
		draw_circle(Vector2.ZERO, area.size.x * float(ring[0]) * pulse, Color(tint, float(ring[1]) * fade))
	draw_set_transform(Vector2.ZERO)
	for i: int in MOTES:
		var rise: float = fposmod(_time * (0.35 + 0.05 * (i % 4)) + i * 0.37, 1.0)
		var x: float = area.position.x + area.size.x * fposmod(i * 0.618, 1.0) + sin(_time * 2.0 + i) * 6.0
		var size: float = (2.0 + i % 3) * (1.0 - rise * 0.6)
		draw_circle(Vector2(x, area.end.y - rise * area.size.y), size, Color(tint.lightened(0.3), (1.0 - rise) * 0.8 * fade))
