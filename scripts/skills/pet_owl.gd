class_name PetOwl
extends Pet
## Flies behind the hero, shoots feathers at the pack's prey and carries loot home between fights.

const PERCH: Vector2 = Vector2(40, 74)
const FETCH: float = 420.0

var _loot: Drop = null
var _search: float = 0.0
var _full: float = 0.0


func _home() -> Vector2:
	return player.global_position + Vector2(-PERCH.x * player.facing, -PERCH.y + sin(_clock * 2.6) * 6.0)


func _live(delta: float) -> void:
	var prey: Monster = _prey()
	var goal: Vector2 = _home()
	_search -= delta
	_full = maxf(0.0, _full - delta)
	if prey == null:
		if _search <= 0.0:
			_search = 0.3
			_loot = _find_loot()
		if is_instance_valid(_loot) and not _loot.is_queued_for_deletion():
			goal = _loot.position - Vector2(0, 4)
			if position.distance_to(goal) < 26.0:
				_take()
	elif _wait <= 0.0 and prey.center().distance_to(position) < SIGHT + 60.0:
		_wait = every()
		pose_for(9, 0.25)
		var from: Vector2 = position - Vector2(0, 26)
		Game.world.shoot_from_companion(player, from, from.direction_to(prey.center()), _spec())
	var before: float = position.x
	position = position.lerp(goal, 1.0 - exp(-6.0 * delta))
	if prey != null:
		facing = 1 if prey.global_position.x > position.x else -1
	elif absf(position.x - before) > 1.2:
		facing = 1 if position.x > before else -1
	else:
		facing = player.facing
	_sprite.frame = _pose if _pose_time > 0.0 else 4 + floori(_clock * 7.0) % 4


func _find_loot() -> Drop:
	if _full > 0.0 or player.dead or not Settings.get_value("auto_pickup"):
		return null
	var best: Drop = null
	var reach: float = FETCH
	for drop: Drop in Game.world.drops():
		var gap: float = drop.position.distance_to(player.global_position)
		if drop.is_ready_to_take() and gap < reach:
			reach = gap
			best = drop
	return best


func _take() -> void:
	_loot.collect()
	if not _loot.is_queued_for_deletion():
		_full = 15.0  # the bag has no room for it
	_loot = null
