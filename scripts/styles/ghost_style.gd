class_name GhostStyle
extends Playstyle
## Duelist and Phantom: blink behind an enemy and stab it in the back. Every attack that connects adds a combo point,
## two from behind, and finishers spend them. Vanish hides the hero until the next strike.

const BACKSTAB: float = 1.35
const FROM_HIDING: float = 1.6
const DAZE: float = 1.5
const AFTERIMAGE: float = 2.0  # how long a blink strengthens the next strike
const STEP: float = 0.13  # one figure of the Danse Macabre

var _hidden: float = 0.0
var _after: float = 0.0
var _dance: Array[Monster] = []
var _dance_spec: Dictionary = {}
var _beat: float = 0.0


func clear() -> void:
	_hidden = 0.0
	_after = 0.0
	_dance.clear()
	_dance_spec = {}


func busy() -> bool:
	return not _dance_spec.is_empty()


func hidden() -> bool:
	return _hidden > 0.0


func note() -> String:
	return "Hidden %ds" % ceili(_hidden) if hidden() else "Combo"


func tick(delta: float) -> void:
	_after = maxf(0.0, _after - delta)
	if busy():
		_dance_on(delta)
	if _hidden <= 0.0:
		return
	_hidden -= delta
	for monster: Monster in Game.world.monsters():
		monster.aggro = 0.0


func act(skill: Dictionary, level: int) -> void:
	_hidden = Scaling.value(skill["duration"], level)
	say("Hidden", "d9c9ff")


func prepare(spec: Dictionary) -> void:
	spec["ambush"] = hidden()
	_hidden = 0.0
	if _after > 0.0:
		_after = 0.0
		spec["percent"] = float(spec["percent"]) * (1.0 + 0.1 * Game.hero.skill_level("afterimage"))
		player.gauge.gain(1)
		Game.world.ghosts(player, Color("d9c9ff"), 5)
	if spec["skill"].get("sure", false):
		spec["ambush"] = true


## Danse Macabre: from one back to the next, until everyone near has been asked for a dance.
func strike(spec: Dictionary) -> void:
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and monster.center().distance_to(player.center()) < float(spec["range"]) and _spot_behind(monster) != Vector2.INF:
			_dance.append(monster)
	_dance.sort_custom(func(a: Monster, b: Monster) -> bool: return a.center().distance_to(player.center()) < b.center().distance_to(player.center()))
	_dance = _dance.slice(0, int(spec["targets"]))
	# With few partners the dance goes round again.
	while not _dance.is_empty() and _dance.size() < int(spec["targets"]):
		_dance.append(_dance[_dance.size() - 1] if _dance.size() == 1 else _dance[_dance.size() - 2])
	if _dance.is_empty():
		say("Nobody to dance with", "d9c9ff")
		return
	_dance_spec = spec
	_beat = 0.0


func _dance_on(delta: float) -> void:
	player.attack_lock = maxf(player.attack_lock, 0.05)
	player.invulnerable = maxf(player.invulnerable, 0.3)
	_beat -= delta
	if _beat > 0.0:
		return
	_beat = STEP
	while not _dance.is_empty():
		var partner: Variant = _dance.pop_front()
		if not is_instance_valid(partner) or not (partner as Monster).is_hittable():
			continue
		var monster: Monster = partner
		var spot: Vector2 = _spot_behind(monster)
		if spot == Vector2.INF:
			continue
		_step_behind(monster, spot)
		player.swing("stab", STEP)
		Sound.play("dagger")
		show_fx("danse_macabre", "stand", spot + Vector2(0, -30), player.facing)
		SkillCaster.hit_monster(player, monster, _dance_spec)
		return
	_dance_spec = {}


func behind(monster: Monster) -> bool:
	return (1 if monster.global_position.x >= player.global_position.x else -1) == monster.facing


func damage_mult(monster: Monster, spec: Dictionary) -> float:
	var power: float = FROM_HIDING if spec.get("ambush", false) else 1.0
	if spec.get("ambush", false) or behind(monster):
		power *= BACKSTAB + float(Game.stats()["back_power"]) / 100.0
	return power


## One attack scores once, however many hits or enemies it has.
func landed(monster: Monster, spec: Dictionary) -> void:
	if spec.get("scored", false):
		return
	spec["scored"] = true
	var back: bool = spec.get("ambush", false) or behind(monster)
	if back:
		Game.world.number(monster.center() - Vector2(0, monster.size().y * 0.5 + 24.0), "BACKSTAB", Color("ff9fc0"))
	if back and not monster.is_hittable() and float(Game.stats()["ambush_kill"]) > 0.0:
		_hidden = maxf(_hidden, float(Game.stats()["ambush_kill"]))
		say("Hidden", "d9c9ff")
	if not (spec["skill"] as Dictionary).has("spends"):
		player.gauge.gain(2 if back else 1)


## Appears behind the enemy ahead, which needs a moment to turn round. With nobody near it is a plain dash.
func move(skill: Dictionary, level: int) -> bool:
	if not skill.has("blink"):
		return false
	var prey: Monster = ahead(Scaling.value(skill["blink"], level))
	if prey == null:
		return false
	var spot: Vector2 = _spot_behind(prey)
	if spot == Vector2.INF:
		return false
	_step_behind(prey, spot)
	player.invulnerable = maxf(player.invulnerable, float(skill["iframes"]))
	show_fx(str(skill["id"]), "cast", spot + Vector2(0, -30), player.facing)
	return true


## Free ground at the enemy's back, or in front of it if there is none, or INF.
func _spot_behind(prey: Monster) -> Vector2:
	var map: MapData = Game.world.map
	for side: int in [-prey.facing, prey.facing]:
		var x: float = prey.global_position.x + side * (prey.size().x * 0.5 + 20.0)
		var spot: Vector2 = Vector2(x, map.floor_below(Vector2(x, prey.global_position.y - 8.0)))
		if absf(spot.y - prey.global_position.y) > 110.0 or map.is_solid(Vector2i(((spot - Vector2(0, 14)) / MapData.TILE).floor())) \
				or x < 14.0 or x > map.bounds().end.x - 14.0:
			continue
		return spot
	return Vector2.INF


func _step_behind(prey: Monster, spot: Vector2) -> void:
	var side: int = 1 if spot.x > prey.global_position.x else -1
	prey.daze(DAZE, -side)
	jump_to(spot)
	player.facing = -side
	_after = AFTERIMAGE if Game.hero.skill_level("afterimage") > 0 else 0.0
