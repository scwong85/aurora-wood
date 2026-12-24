class_name HeroShadow
extends Node2D
## The dark double of the claw line. It stays where it was left until its time runs out.

const TINT: Color = Color("4a3a88")

var time: float = 10.0
var facing: int = 1
var fading: bool = false
var _clock: float = 0.0
var _body: Node2D = null


func _ready() -> void:
	z_index = 3
	_body = Game.player.doll.ghost(TINT)
	_body.position = Vector2.ZERO
	add_child(_body)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 0.85, 0.2)
	Events.map_changed.connect(queue_free.unbind(1))


func _physics_process(delta: float) -> void:
	_clock += delta
	time -= delta
	_body.scale.x = absf(_body.scale.x) * facing
	_body.position.y = sin(_clock * 3.0) * 1.5
	if time <= 0.0 and not fading:
		fade()


func fade() -> void:
	fading = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)


func nearest(reach: float) -> Monster:
	var best: Monster = null
	for monster: Monster in Game.world.monsters():
		var gap: float = monster.center().distance_to(global_position + Vector2(0, -26))
		if monster.is_hittable() and gap < reach:
			reach = gap
			best = monster
	return best
