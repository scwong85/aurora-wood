class_name Companion
extends Node2D
## A helper called by a skill. It floats behind the hero, shoots at monsters in reach, and
## leaves when the buff of the same id runs out. The look is borrowed from a monster sheet.

const FOLLOW: Vector2 = Vector2(38, 62)

var id: String = ""
var player: Player = null
var spec: Dictionary = {}
var every: float = 1.2
var _clock: float = 0.0
var _wait: float = 0.6
var _pose: float = 0.0
var _sprite: Sprite2D = Sprite2D.new()


func _ready() -> void:
	var look: Dictionary = DB.skills[id]["companion"]
	_sprite.texture = load(Monster.DIR + str(look["sprite"]) + ".png")
	_sprite.hframes = 6
	_sprite.vframes = 2
	_sprite.self_modulate = Color(str(look.get("tint", "ffffff")))
	var frame: float = _sprite.texture.get_width() / 6.0
	_sprite.scale = Vector2.ONE * float(look["size"]) / frame
	add_child(_sprite)
	position = _spot()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 0.92, 0.3)


func _spot() -> Vector2:
	return player.global_position + Vector2(-FOLLOW.x * player.facing, -FOLLOW.y + sin(_clock * 2.6) * 6.0)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not Game.hero.buffs.has(id):
		queue_free()
		return
	_clock += delta
	_wait -= delta
	_pose = maxf(0.0, _pose - delta)
	var target: Vector2 = _spot()
	position = target if position.distance_to(target) > 500.0 else position.lerp(target, 1.0 - exp(-6.0 * delta))
	var prey: Monster = _nearest() if not player.dead and not Game.world.is_town() else null
	if prey != null:
		_sprite.flip_h = prey.global_position.x < global_position.x
		if _wait <= 0.0:
			_wait = every
			_pose = 0.25
			Game.world.shoot_from_companion(player, position, position.direction_to(prey.center()), spec)
	else:
		_sprite.flip_h = player.facing < 0
	_sprite.frame = 9 if _pose > 0.0 else 4 + floori(_clock * 7.0) % 4


func _nearest() -> Monster:
	var best: Monster = null
	var reach: float = float(spec["range"])
	for monster: Monster in Game.world.monsters():
		var gap: float = monster.center().distance_to(position)
		if monster.is_hittable() and gap < reach:
			reach = gap
			best = monster
	return best
