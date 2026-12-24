class_name PetWolf
extends Pet
## Runs along the ground, leaps up and down between platforms, and bites whatever the pack hunts.

const STEP: float = 20.0  # height difference it can simply walk over
const BITE_RANGE: float = 62.0

var _air: Dictionary = {}
var _still: float = 0.0


func _home() -> Vector2:
	var back: float = player.global_position.x - player.facing * 46.0
	var here: Vector2 = Vector2(back, _floor(Vector2(back, player.global_position.y)))
	return here if absf(here.y - player.global_position.y) < 60.0 else player.global_position


func _floor(point: Vector2) -> float:
	return Game.world.map.floor_below(point - Vector2(0, 8))


func _live(delta: float) -> void:
	if not _air.is_empty():
		_fly_through(delta)
		return
	var prey: Monster = _prey()
	var goal: Vector2 = position
	if prey != null:
		var side: float = -1.0 if prey.global_position.x > position.x else 1.0
		goal = Vector2(prey.global_position.x + side * (prey.size().x * 0.4 + 14.0), _floor(prey.global_position))
		if goal.y >= Game.world.map.bounds().end.y:
			goal = position  # it hovers over nothing
		elif position.distance_to(goal) < BITE_RANGE and _wait <= 0.0:
			_bite(prey)
			return
	elif player.is_on_floor() and (absf(player.global_position.x - position.x) > 78.0 or absf(player.global_position.y - position.y) > STEP):
		goal = _home()
	_run_to(goal, delta)
	_still = _still + delta if goal == position and prey == null else 0.0
	if _pose_time <= 0.0 and (player.dead or _still > 6.0):
		_sprite.frame = REST


func _run_to(goal: Vector2, delta: float) -> void:
	var gap: float = goal.x - position.x
	var hurry: float = RUN * (1.3 if absf(gap) > 220.0 else 1.0)
	var next: Vector2 = Vector2(move_toward(position.x, goal.x, hurry * delta), position.y)
	next.y = _floor(next)
	var blocked: bool = Game.world.map.is_solid(Vector2i(((next + Vector2(signf(gap) * 10.0, -14.0)) / MapData.TILE).floor()))
	if absf(goal.y - position.y) > STEP and absf(gap) < 260.0 or absf(next.y - position.y) > STEP or blocked:
		# A ledge, a gap or a wall lies between here and there.
		var far: float = position.distance_to(goal)
		if far > 4.0:
			leap(goal, 34.0 + maxf(0.0, position.y - goal.y) * 0.35, clampf(far / 620.0, 0.24, 0.6))
		return
	if absf(gap) > 2.0:
		facing = 1 if gap > 0.0 else -1
	elif _prey() == null:
		facing = player.facing
	position = next
	if _pose_time > 0.0:
		_sprite.frame = _pose
	else:
		_sprite.frame = 4 + floori(_clock * 13.0) % 4 if absf(gap) > 2.0 else floori(_clock * 3.0) % 4


func _bite(prey: Monster) -> void:
	_wait = every()
	var way: int = 1 if prey.global_position.x > position.x else -1
	var ground: float = _floor(prey.global_position)
	var landing: Vector2 = Vector2(prey.global_position.x + way * 26.0, ground)
	if absf(_floor(landing) - ground) > STEP:
		landing = position  # no room behind it: back to where it came from
	var height: float = maxf(18.0, ground - prey.center().y - 10.0)
	leap(landing, height, 0.26 + height * 0.0012, _sink_teeth.bind(weakref(prey)), 0.5)


func _sink_teeth(target: WeakRef) -> void:
	var prey: Monster = target.get_ref()
	if prey != null and prey.is_hittable():
		Sound.play("bite")
		SkillCaster.hit_monster(player, prey, _spec())


## An arc to a spot on the ground. `hit` runs once when `hit_at` of the way is done.
func leap(to: Vector2, height: float, seconds: float, hit: Callable = Callable(), hit_at: float = 0.5) -> void:
	_air = {"from": position, "to": to, "height": height, "length": seconds, "time": 0.0, "hit": hit, "at": hit_at}
	if absf(to.x - position.x) > 1.0:
		facing = 1 if to.x > position.x else -1


func _fly_through(delta: float) -> void:
	_air["time"] = float(_air["time"]) + delta
	var share: float = minf(float(_air["time"]) / float(_air["length"]), 1.0)
	position = (_air["from"] as Vector2).lerp(_air["to"], share) - Vector2(0, sin(share * PI) * float(_air["height"]))
	_sprite.frame = 8 if share < 0.12 else 9
	var hit: Callable = _air["hit"]
	if hit.is_valid() and share >= float(_air["at"]):
		_air["hit"] = Callable()
		hit.call()
	if share >= 1.0:
		_air = {}


func _come_home() -> void:
	_air = {}
	super()
