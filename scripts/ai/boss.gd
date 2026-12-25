class_name Boss
extends Monster
## A boss of three or four phases, driven by the "script" block in monsters.json. Every attack is telegraphed.
## `patterns` lists the attack cycle of each phase; `pillar`, `fall` and `wave` name the hazard art.
## Rooted bosses stay where they stand. Bosses with "roams" glide after the hero.

const SPREAD: float = 74.0
const KEEP_AWAY: float = 130.0
const RAIN_STEP: float = 46.0

var phase: int = 1
var _step: int = 0
var _timer: float = 2.5
var _engaged: bool = false


func _think(delta: float) -> void:
	var player: Node2D = Game.world.prey(self)
	if state == State.HIT:
		set_state(State.ROAM)
	_moving = false
	if player == null or player.dead:
		return
	if not _engaged:
		facing = -1
		if absf(player.global_position.x - global_position.x) > 760.0 and aggro <= 0.0:
			return
		_engaged = true
		Sound.play("roar")
	_update_phase()
	if phase >= 2 and def.has("summon"):
		_summon(delta, true)
	if state == State.WINDUP and state_time > 0.6:
		set_state(State.CHARGE)
	elif state == State.CHARGE and state_time > 0.5:
		set_state(State.ROAM)
	if def["script"].get("roams", false) and state == State.ROAM:
		_glide(player, delta)
	_timer -= delta
	if _timer <= 0.0:
		set_state(State.WINDUP)
		_attack(player)
		_timer = [3.0, 2.6, 2.0, 1.75][phase - 1]


func _glide(player: Node2D, delta: float) -> void:
	var gap: float = player.global_position.x - global_position.x
	facing = 1 if gap > 0.0 else -1
	_moving = absf(gap) > KEEP_AWAY
	if _moving:
		_shift(facing * float(def["speed"]) * delta)


func _update_phase() -> void:
	var ratio: float = hp / float(def["hp"])
	var thresholds: Array = def["phases"]
	while phase < thresholds.size() and ratio <= float(thresholds[phase]):
		phase += 1
		_step = 0
		_timer = 2.0
		Sound.play("roar")
		Game.world.shake(10.0)
		_cry()


func _cry() -> void:
	if phase >= 2 and phase - 2 < def["script"]["cries"].size():
		Game.toast(str(def["script"]["cries"][phase - 2]), Color("ffb36b"))


func come_alive() -> void:
	super()
	modulate.a = 1.0
	_engaged = _engaged or aggro > 0.0 or phase > 1
	_timer = maxf(_timer, 1.5)


## A friend's game says how far the fight is.
func follow(row: PackedFloat32Array) -> void:
	super(row)
	if int(row[6]) > phase:
		phase = clampi(int(row[6]), 1, 4)
		Sound.play("roar")
		Game.world.shake(10.0)
		_cry()


func _attack(player: Node2D) -> void:
	var patterns: Array = def["script"]["patterns"][phase - 1]
	var pattern: String = str(patterns[_step % patterns.size()])
	_step += 1
	facing = 1 if player.global_position.x > global_position.x else -1  # no safe spot behind a rooted boss
	match pattern:
		"pillars":
			for i: int in range(-1, 2) if phase > 1 else range(0, 1):
				_pillar(player.global_position.x + i * SPREAD * 1.4, 0.95)
		"line":
			for i: int in 7:
				_pillar(global_position.x + facing * (130.0 + i * SPREAD), 0.8 + i * 0.16)
		"curtain":
			# Two beats of alternating pillars: step into the gap, then back out of it.
			var x: float = span.x + 40.0
			var index: int = 0
			while x < span.y - 20.0:
				_pillar(x, 1.0 + 0.95 * (index % 2))
				x += SPREAD * 1.25
				index += 1
		"rain":
			for i: int in 5 + phase * 2:
				var x: float = Game.rng.randf_range(span.x + 40.0, span.y - 40.0)
				if i < 2:
					x = player.global_position.x + (i * 2 - 1) * 30.0
				_hazard("fall", Rect2(x - 20.0, home.y - 340.0, 40.0, 340.0), 1.0 + i * 0.18, 0.85)
		"wave":
			_hazard("wave", Rect2(global_position.x + facing * 67.0 - 23.0, home.y - 30.0, 46.0, 30.0), 0.8, 1.0)
		"pincer":
			# One wave from each end of the arena: jump the first, then the second.
			for side: int in [1, -1]:
				_hazard("wave", Rect2(span.x if side > 0 else span.y - 46.0, home.y - 30.0, 46.0, 30.0), 0.9, 1.0, side)
		"downpour":
			_downpour(player)
		"fan":
			var from: Vector2 = Vector2(global_position.x, home.y - 40.0)
			var aim: Vector2 = from.direction_to(player.center())
			for i: int in range(-phase, phase + 1):
				Game.world.shoot_from_monster(self, aim.rotated(i * 0.22), def["script"]["shot"])
		"spiral":
			_spiral()
		"cage":
			# Walls rise on both sides, then the middle goes too: stay in for one beat and leave on the next.
			for side: float in [-1.0, 1.0]:
				_pillar(player.global_position.x + side * 92.0, 0.85)
				_pillar(player.global_position.x + side * 148.0, 0.85)
			for i: int in range(-1, 2):
				_pillar(player.global_position.x + i * 50.0, 2.1)
		"stampede":
			# Three waves from the far side, one jump each.
			var side: int = 1 if player.global_position.x > (span.x + span.y) * 0.5 else -1
			for i: int in 3:
				_hazard("wave", Rect2(span.x if side > 0 else span.y - 46.0, home.y - 30.0, 46.0, 30.0), 0.9 + i * 0.95, 0.9, side)
		"blink":
			_blink(player)


## Two sheets of falling hazards, each with one dry spot a short walk from the hero.
func _downpour(player: Node2D) -> void:
	var dry: float = player.global_position.x
	for beat: int in 2:
		dry += 110.0 * (1.0 if Game.rng.randf() < 0.5 else -1.0)
		if dry < span.x + 70.0 or dry > span.y - 70.0:
			dry = clampf(player.global_position.x, span.x + 180.0, span.y - 180.0)
		var x: float = span.x + 20.0
		while x < span.y:
			if absf(x - dry) > 62.0:
				_hazard("fall", Rect2(x - 20.0, home.y - 340.0, 40.0, 340.0), 1.25 + beat * 1.35, 0.85)
			x += RAIN_STEP


## Three rings of shots, each turned a little from the last, with room to stand between them.
func _spiral() -> void:
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for ring: int in 3:
		tween.tween_interval(0.5)
		tween.tween_callback(func() -> void:
			if state == State.DEAD:
				return
			for i: int in 10:
				Game.world.shoot_from_monster(self, Vector2.from_angle((i + ring / 3.0) * TAU / 10.0), def["script"]["shot"]))


## Fades out and reappears on the hero's other side. Harmless until fully visible again.
func _blink(player: Node2D) -> void:
	var side: float = 1.0 if player.global_position.x >= global_position.x else -1.0
	var target: float = player.global_position.x + side * 260.0
	var edge: float = size().x * 0.5
	if target < span.x + edge or target > span.y - edge:
		target = player.global_position.x - side * 260.0
	Sound.play("portal")
	modulate.a = 0.0
	position.x = clampf(target, span.x + edge, span.y - edge)
	reset_physics_interpolation()
	facing = 1 if player.global_position.x > position.x else -1
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func _pillar(x: float, delay: float) -> void:
	_hazard("pillar", Rect2(x - 27.0, home.y - 92.0, 54.0, 92.0), delay, 1.0)


func _hazard(shape: String, area: Rect2, delay: float, power: float, direction: int = 0) -> void:
	Game.world.add_hazard(str(def["script"][shape]), area, delay, self,
		float(def["attack"]) * power * (1.15 if phase >= 3 else 1.0), direction)
