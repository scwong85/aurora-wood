class_name DungeonChest
extends Node2D
## The reward of a vault or a finished run. Press Up beside it.

var run: DungeonRun = null
var last: bool = false
var opened: bool = false
var _time: float = 0.0


func _ready() -> void:
	z_index = -2
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE * (1.25 if last else 1.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func unlock() -> void:
	if opened:
		return
	opened = true
	Sound.play("chime")
	Game.world.vfx("levelup", global_position - Vector2(0, 30), Color("ffe58a"), 1, 1.1)
	Game.world.spill(run.chest(Game.rng, Game.hero, last), global_position - Vector2(0, 30))
	Game.save.call_deferred()


func _draw() -> void:
	var dark: Color = Color("3a2a22")
	var wood: Color = Color("a8683a") if not last else Color("6f58b8")
	var gold: Color = Color("ffd257")
	draw_rect(Rect2(-27, -25, 54, 25), dark)
	draw_rect(Rect2(-24, -22, 48, 19), wood)
	var lid: float = -22.0 if not opened else -34.0
	draw_colored_polygon(PackedVector2Array([Vector2(-27, lid + 1), Vector2(-24, lid - 15), Vector2(-14, lid - 20), Vector2(14, lid - 20), Vector2(24, lid - 15), Vector2(27, lid + 1)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(-23, lid - 2), Vector2(-21, lid - 13), Vector2(-13, lid - 17), Vector2(13, lid - 17), Vector2(21, lid - 13), Vector2(23, lid - 2)]), wood.lightened(0.15))
	for x: float in [-17.0, 12.0]:
		draw_rect(Rect2(x, -23, 5, 21), gold)
		draw_rect(Rect2(x, lid - 16, 5, 15), gold)
	if opened:
		draw_rect(Rect2(-22, -34, 44, 11), Color("fff0b8"))
		return
	draw_circle(Vector2(0, -20), 6.0, dark)
	draw_circle(Vector2(0, -20), 4.0, gold)
	draw_arc(Vector2(0, -24), 40.0 + sin(_time * 3.0) * 3.0, 0.0, TAU, 32, Color(gold, 0.35), 3.0)
