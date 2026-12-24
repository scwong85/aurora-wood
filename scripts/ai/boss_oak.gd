class_name BossOak
extends Monster
## Grandmother Oak: a rooted, three-phase boss. Every attack is telegraphed.
## Phase 1 roots, phase 2 adds acorn rain and minions, phase 3 adds shockwaves and speed.

const ROOT_DELAY: float = 0.95
const ACORN_DELAY: float = 1.0

var phase: int = 1
var _step: int = 0
var _timer: float = 2.5
var _engaged: bool = false


func _think(delta: float) -> void:
	var player: Player = Game.player
	facing = -1
	if state == State.HIT:
		set_state(State.ROAM)
	_moving = false
	if player == null or player.dead:
		return
	if not _engaged:
		if absf(player.global_position.x - global_position.x) > 760.0 and aggro <= 0.0:
			return
		_engaged = true
		Sound.play("roar")
	_update_phase()
	if phase >= 2:
		_summon(delta, true)
	if state == State.WINDUP and state_time > 0.6:
		set_state(State.CHARGE)
	elif state == State.CHARGE and state_time > 0.5:
		set_state(State.ROAM)
	_timer -= delta
	if _timer <= 0.0:
		set_state(State.WINDUP)
		_attack(player)
		_timer = [3.0, 2.6, 2.0][phase - 1]


func _update_phase() -> void:
	var ratio: float = hp / float(def["hp"])
	var thresholds: Array = def["phases"]
	while phase < thresholds.size() and ratio <= float(thresholds[phase]):
		phase += 1
		_step = 0
		_timer = 2.0
		Sound.play("roar")
		Game.world.shake(10.0)
		Game.toast(["", "", "Her branches begin to shake!", "Grandmother Oak is burning with fever!"][phase], Color("ffb36b"))


func _attack(player: Player) -> void:
	var patterns: Array = [
		["roots", "roots", "line"],
		["roots", "acorns", "line", "acorns"],
		["wave", "acorns", "roots", "wave", "line"],
	][phase - 1]
	var pattern: String = patterns[_step % patterns.size()]
	_step += 1
	var spread: float = 74.0
	match pattern:
		"roots":
			for i: int in range(-1, 2) if phase > 1 else range(0, 1):
				_root(player.global_position.x + i * spread * 1.4, ROOT_DELAY)
		"line":
			for i: int in 7:
				_root(global_position.x - 130.0 - i * spread, 0.8 + i * 0.16)
		"acorns":
			for i: int in 5 + phase * 2:
				var x: float = Game.rng.randf_range(span.x + 40.0, global_position.x - 60.0)
				if i < 2:
					x = player.global_position.x + (i * 2 - 1) * 30.0
				_hazard("acorn", Rect2(x - 20.0, home.y - 340.0, 40.0, 340.0), ACORN_DELAY + i * 0.18, 0.85)
		"wave":
			_hazard("wave", Rect2(global_position.x - 90.0, home.y - 30.0, 46.0, 30.0), 0.8, 1.0)


func _root(x: float, delay: float) -> void:
	_hazard("root", Rect2(x - 27.0, home.y - 92.0, 54.0, 92.0), delay, 1.0)


func _hazard(kind: String, area: Rect2, delay: float, power: float) -> void:
	Game.world.add_hazard(kind, area, delay, self, float(def["attack"]) * power * (1.15 if phase == 3 else 1.0))
