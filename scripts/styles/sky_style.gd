class_name SkyStyle
extends Playstyle
## Lancer and Dragoon: fight in the air. Attacks keep the hero aloft, the gauge shows height, and a dive hits
## harder the further it falls. A dive that connects bounces the hero back up.

const PIP: float = 40.0  # pixels of height for one step of the gauge
const HANG_FALL: float = 24.0
const HANG_TIME: float = 3.2
const LINGER: float = 0.35  # still floating this long after an attack, time to choose the next one
const EARLY: float = 0.25
const DIVE_SPEED: float = 1150.0
const DIVE_DRIFT: float = 220.0
const DIVE_STEER: float = 520.0
const BESIDE: float = 40.0  # where a dive lands next to its enemy
const SAFE_BOUNCE: float = 0.4
const PER_PIP: float = 0.16
const ENDLESS: float = 640.0
const REACH_DOWN: float = 170.0

var _hang: float = HANG_TIME
var _linger: float = 0.0
var _dive: Dictionary = {}
var _top: float = 0.0
var _falling: bool = false
var _wait: float = 0.0
var _from: float = 0.0
var _goal: float = 0.0
var _prey: Monster = null


func clear() -> void:
	if not _dive.is_empty() and not player.is_climbing():
		player.fall_through(false)
	_dive = {}
	_falling = false


func busy() -> bool:
	return not _dive.is_empty()


## Skills pressed a little too soon count as soon as the last move is over.
func early() -> float:
	return EARLY


## The gauge says when a dive is worth it.
func note() -> String:
	var high: bool = not busy() and player.gauge.value >= ceili(player.gauge.most() * 0.4)
	for id: String in ["piercing_dive", "heavenfall"]:
		if high and Game.hero.skill_level(id) > 0 and not player.cooldowns.has(id):
			return "Dive!"
	return "Height"


func airborne() -> bool:
	return not player.is_on_floor() and not player.is_climbing()


func tick(delta: float) -> void:
	var height: float = Game.world.map.floor_below(player.global_position) - player.global_position.y
	player.gauge.value = clampi(roundi(height / PIP), 0, player.gauge.most()) if airborne() else 0
	_linger = LINGER if player.attack_lock > 0.0 else maxf(0.0, _linger - delta)
	if not airborne():
		_hang = HANG_TIME
		_linger = 0.0
	if not _dive.is_empty():
		_plunge(delta)
	elif airborne() and _linger > 0.0 and _hang > 0.0 and player.velocity.y > 0.0 and not (player.attack_lock <= 0.0 and Input.is_action_pressed("move_down")):
		_hang -= delta
		player.velocity.y = minf(player.velocity.y, HANG_FALL)


func _plunge(delta: float) -> void:
	if player.is_staggered() or player.is_climbing():
		clear()
		return
	player.attack_lock = maxf(player.attack_lock, 0.12)
	player.invulnerable = maxf(player.invulnerable, 0.12)
	_wait += delta
	if not _falling:
		# Wait for the top of the leap; a hero already in the air is there at once.
		if player.velocity.y < -40.0 and _wait < 0.6:
			return
		_falling = true
		_wait = 0.0
		_top = player.global_position.y
		_goal = _aim_for()
	elif player.is_on_floor() or _wait > 1.6:
		_land()
		return
	player.fall_through(player.global_position.y < _goal - DIVE_SPEED * delta - 4.0)
	player.velocity = Vector2(_steer(delta), DIVE_SPEED)


## A dive bends towards the enemy it is meant for.
func _steer(delta: float) -> float:
	if not is_instance_valid(_prey) or not _prey.is_hittable():
		return player.facing * DIVE_DRIFT
	var gap: float = _prey.global_position.x - player.global_position.x
	return clampf(signf(gap) * maxf(0.0, absf(gap) - BESIDE) / delta, -DIVE_STEER, DIVE_STEER)


## How deep the dive goes: to the nearest enemy below, else back to where a leap began, else to the first ground.
## Wooden platforms on the way do not stop it.
func _aim_for() -> float:
	var goal: float = INF
	var x: float = player.global_position.x + player.facing * 60.0
	_prey = null
	for monster: Monster in Game.world.monsters():
		var floor_y: float = Game.world.map.floor_below(monster.global_position - Vector2(0, 8))
		if monster.is_hittable() and absf(monster.global_position.x - x) < 220.0 and floor_y > _top + 20.0:
			goal = minf(goal, floor_y)
			if _prey == null or absf(monster.global_position.x - x) < absf(_prey.global_position.x - x):
				_prey = monster
	return goal if goal < INF else _from


func _land() -> void:
	var spec: Dictionary = _dive
	clear()
	var look: Dictionary = spec["fx"]
	var fallen: float = maxf(0.0, player.global_position.y - _top)
	var steps: float = minf(fallen / PIP, float(player.gauge.most()))
	spec["percent"] = float(spec["percent"]) * (1.0 + steps * PER_PIP * (1.0 + float(Game.stats()["dive_power"]) / 100.0))
	player.velocity = Vector2.ZERO
	Game.world.fx(look.get("land", []), player.global_position, Color(str(spec["tint"])), player.facing)
	if Game.world.shared != null:
		Game.world.shared.look(str(spec["key"]), 0, "land", player.global_position, player.facing)
	Game.world.shake(float(look.get("land_shake", 6.0)) * (0.7 + steps * 0.08))
	Sound.play(str(look.get("land_sound", "impact_heavy")))
	Game.world.freeze(float(look.get("freeze", 0.0)))
	var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
	var area: Rect2 = Rect2(player.global_position - Vector2(size.x * 0.5, size.y - 12.0), size)
	var met: bool = Game.world.monsters().any(func(m: Monster) -> bool: return m.is_hittable() and area.intersects(m.hurt_rect()))
	SkillCaster.hit_area(player, area, spec)
	# Endless Sky turns every dive into the start of the next one.
	var bounce: float = maxf(float(spec["skill"].get("bounce", 0.0)), ENDLESS if Game.hero.skill_level("endless_sky") > 0 else 0.0)
	if met and bounce > 0.0:
		player.velocity.y = -bounce
		player.cooldowns.erase("vault")
		player.invulnerable = maxf(player.invulnerable, SAFE_BOUNCE)
		player.attack_lock = 0.1


func prepare(spec: Dictionary) -> void:
	if spec["kind"] == "dive":
		_from = -INF if airborne() else player.global_position.y
	if spec["kind"] == "dive" and not airborne():
		player.velocity.y = -float(spec["skill"]["hop"])
	elif spec["skill"].has("rise"):
		player.velocity.y = minf(player.velocity.y, -float(spec["skill"]["rise"]))
		_hang = HANG_TIME


func strike(spec: Dictionary) -> void:
	_dive = spec
	_falling = false
	_wait = 0.0


## From the air, a spear also reaches what stands below.
func reach(area: Rect2, _spec: Dictionary) -> Rect2:
	return area.grow_individual(0, 0, 0, REACH_DOWN) if airborne() else area
