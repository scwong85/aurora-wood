class_name MonsterMoves
extends RefCounted
## What a monster can do besides walking and bumping. The `move` block in monsters.json names one special attack with
## its range, wind-up and cooldown. Ranged monsters use `fire` with their `shot` block. All of them announce themselves.

const FALLOFF: float = 1.4  # a move is ready again after its cooldown, give or take

var monster: Monster = null
var active: bool = false
var _wait: float = 2.0
var _goal: Vector2 = Vector2.ZERO


func _init(owner: Monster) -> void:
	monster = owner
	_wait = Game.rng.randf_range(1.0, 3.0)


## Returns true while the special attack is in charge of the monster.
func tick(delta: float, player: Node2D, hunting: bool) -> bool:
	var move: Dictionary = monster.def["move"]
	if active and monster.state not in [Monster.State.WINDUP, Monster.State.CHARGE, Monster.State.RECOVER]:
		stop()  # a hit broke it off
	if not active:
		_wait -= delta
		if _wait > 0.0 or not hunting or monster.state != Monster.State.ROAM or not _in_reach(player, move):
			return false
		active = true
		_goal = player.center()
		monster.facing = 1 if player.global_position.x > monster.global_position.x else -1
		monster.set_state(Monster.State.WINDUP)
		Game.world.number(monster.center() - Vector2(0, monster.size().y * 0.5), "!", Color("ffd257"), true)
		return true
	match monster.state:
		Monster.State.WINDUP:
			if monster.state_time > float(move.get("windup", 0.6)):
				monster.set_state(Monster.State.CHARGE)
				if move["kind"] != "swoop":
					_strike(player, move)
				else:
					Sound.play("dash")
		Monster.State.CHARGE:
			if move["kind"] == "swoop":
				_swoop(delta, move)
			elif monster.state_time > 0.35:
				monster.set_state(Monster.State.RECOVER)
		Monster.State.RECOVER:
			if monster.state_time > 0.45:
				monster.set_state(Monster.State.ROAM)
				stop()
	return true


func stop() -> void:
	active = false
	_wait = float(monster.def["move"]["cooldown"]) * Game.rng.randf_range(0.85, FALLOFF)


func _in_reach(player: Node2D, move: Dictionary) -> bool:
	var gap: Vector2 = player.global_position - monster.global_position
	return absf(gap.x) < float(move["range"]) and absf(gap.x) > float(move.get("nearest", 0.0)) \
		and absf(gap.y) < float(move.get("height", 100.0)) + absf(monster.position.y - monster.home.y)


func _strike(player: Node2D, move: Dictionary) -> void:
	var attack: float = float(monster.def["attack"]) * monster.status.attack_mult() * float(move.get("power", 0.9))
	match str(move["kind"]):
		"shoot":
			fire(monster, player, move["shot"], float(move.get("power", 0.9)))
		"stomp":
			# A shock runs along the ground to both sides: jump over it.
			Game.world.shake(4.0)
			Sound.play("impact_heavy")
			for side: float in [-1.0, 1.0]:
				_send(monster, move["shot"], Vector2(side, 0), monster.global_position + Vector2(side * monster.size().x * 0.4, -10), Vector2.INF, 1.0, float(move.get("power", 0.9)))
		"erupt":
			# Something breaks out of the ground, one spot after the other.
			var count: int = int(move.get("count", 1))
			var start: float = player.global_position.x if count == 1 else monster.global_position.x + monster.facing * (monster.size().x * 0.5 + 34.0)
			for i: int in count:
				var x: float = start + monster.facing * i * 62.0
				var ground: float = Game.world.map.floor_below(Vector2(x, monster.home.y - 30.0) if count > 1 else player.global_position - Vector2(0, 8))
				if count == 1 or absf(ground - monster.home.y) < 40.0:
					Game.world.add_hazard(str(move["art"]), Rect2(x - 23.0, ground - 78.0, 46.0, 78.0), 0.75 + i * 0.18, monster, attack)
		"cloud":
			var width: float = float(move.get("width", 150.0))
			Game.world.add_hazard(str(move["art"]), Rect2(monster.global_position.x - width * 0.5, monster.home.y - 74.0, width, 74.0), 0.45, monster, attack)


## Down onto the spot where the hero stood, then back up.
func _swoop(delta: float, move: Dictionary) -> void:
	var step: Vector2 = _goal - monster.center()
	monster.position += step.limit_length(float(move["speed"]) * delta)
	if step.length() < 8.0 or monster.state_time > 0.9:
		monster.set_state(Monster.State.RECOVER)


# --- Shots ------------------------------------------------------------------------------------

## Lets a shot go in its pattern: one, a fan, a ring with a gap, a volley, or a mirrored pair.
static func fire(from: Monster, player: Node2D, shot: Dictionary, power: float = 1.0) -> void:
	var aim: Vector2 = from.center().direction_to(player.center())
	var goal: Vector2 = Vector2(player.global_position.x, Game.world.map.floor_below(player.global_position - Vector2(0, 8)))
	var count: int = int(shot.get("count", 1))
	match str(shot.get("pattern", "one")):
		"fan":
			for i: int in count:
				_send(from, shot, aim.rotated((i - (count - 1) * 0.5) * float(shot.get("spread", 0.3))), from.center(), goal, 1.0, power)
		"ring":
			# Two shots are missing on the far side, and the ring turns each time.
			var turn: float = Game.rng.randf() * TAU
			for i: int in count:
				_send(from, shot, Vector2.from_angle(turn + i * TAU / (count + 2.0)), from.center(), goal, 1.0, power)
		"pair":
			for side: float in [-1.0, 1.0]:
				_send(from, shot, aim, from.center(), goal, side, power)
		"spray":
			# Lobbed shots that come down side by side.
			for i: int in count:
				_send(from, shot, aim, from.center(), goal + Vector2((i - (count - 1) * 0.5) * float(shot.get("gap", 80.0)), 0), 1.0, power)
		"volley":
			var tween: Tween = from.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			for i: int in count:
				tween.tween_callback(func() -> void:
					if from.state != Monster.State.DEAD and is_instance_valid(player):
						_send(from, shot, from.center().direction_to(player.center()), from.center() + Vector2((i - (count - 1) * 0.5) * 18.0, -14.0), goal, 1.0, power))
				tween.tween_interval(float(shot.get("every", 0.22)))
		_:
			_send(from, shot, Vector2(signf(aim.x), 0) if shot.get("motion", "") == "ground" else aim, from.center(), goal, 1.0, power)


static func _send(from: Monster, shot: Dictionary, way: Vector2, spot: Vector2, goal: Vector2, side: float, power: float) -> void:
	Game.world.shoot_from_monster(from, way, shot, spot, goal, side, power)
