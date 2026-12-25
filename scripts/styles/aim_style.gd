class_name AimStyle
extends Playstyle
## Marksman and Hawkshot: stand still to take aim, which makes shots stronger and more often critical. Five bolts, the
## last one heavy, then a reload. Tumble reloads at once.

const AIM_TIME: float = 1.3
const AIM_POWER: float = 0.35
const AIM_CRIT: float = 25.0
const KEEP: float = 0.6  # share of the aim left after a shot
const RELOAD: float = 1.0
const LAST_BOLT: float = 1.5
const FAR: float = 240.0

var aim: float = 0.0
var reload: float = 0.0
var _idle: float = 0.0
var _sight: Fx = null
var _target: Monster = null


func begin() -> void:
	player.gauge.value = player.gauge.most()


func clear() -> void:
	aim = 0.0
	reload = 0.0
	player.gauge.value = player.gauge.most()
	_drop_sight()


func note() -> String:
	return "Reloading" if reload > 0.0 else "Aimed!" if aim >= 1.0 else "Bolts"


func tick(delta: float) -> void:
	var still: bool = absf(player.velocity.x) < 12.0 and player.is_on_floor() and not player.is_staggered()
	aim = clampf(aim + (delta * _quick() / AIM_TIME if still else -delta * (2.2 - 0.3 * _unblinking())), 0.0, 1.0)
	_idle += delta
	if reload > 0.0:
		reload -= delta
		if reload <= 0.0:
			_load_up()
	elif player.gauge.value == 0 or (_idle > 2.0 and player.gauge.value < player.gauge.most()):
		reload = RELOAD / _quick()
		Sound.play("sheathe")
	_show_sight()


func _quick() -> float:
	return 1.0 + float(Game.stats()["aim_speed"]) / 100.0


func _load_up() -> void:
	reload = 0.0
	player.gauge.value = player.gauge.most()
	Sound.play("crossbow")


func _uses_bolts(kind: String) -> bool:
	return kind == "projectile"


## Topping up a half-full crossbow never keeps the hero from firing; only an empty one does.
func allows(skill: Dictionary) -> bool:
	return reload <= 0.0 or player.gauge.value > 0 or not _uses_bolts(str(skill.get("kind", "projectile" if skill.is_empty() else ""))) or skill.get("loads", false)


func prepare(spec: Dictionary) -> void:
	if not _uses_bolts(str(spec["kind"])):
		return
	_idle = 0.0
	if player.gauge.value > 0:
		reload = 0.0
	spec["aim"] = aim
	if spec["skill"].get("sure", false):
		spec["aim"] = 1.0
	aim *= KEEP + 0.06 * _unblinking()
	if spec["skill"].get("loads", false):
		_load_up()
	elif not spec["skill"].has("spends"):
		spec["last"] = player.gauge.value == 1
		player.gauge.value = maxi(0, player.gauge.value - 1)
		if spec["last"]:
			say("Last bolt", "ffd86b")


## Unblinking: the aim outlasts shots and footsteps.
func _unblinking() -> int:
	return Game.hero.skill_level("unblinking")


func damage_mult(monster: Monster, spec: Dictionary) -> float:
	var power: float = 1.0 + AIM_POWER * float(spec.get("aim", 0.0))
	if spec.get("last", false):
		power *= LAST_BOLT
	if monster.center().distance_to(player.center()) > FAR:
		power *= 1.0 + float(Game.stats()["far_power"]) / 100.0
	return power


func sharpen(stats: Dictionary, spec: Dictionary) -> void:
	stats["crit_rate"] = float(stats["crit_rate"]) + AIM_CRIT * float(spec.get("aim", 0.0))


## Tumble comes up with a full crossbow and keeps most of the aim.
func move(_skill: Dictionary, _level: int) -> bool:
	_load_up()
	return false


# --- The sight on the enemy the next bolt will hit --------------------------------------------

func _show_sight() -> void:
	var target: Monster = ahead(520.0, 60.0) if aim > 0.35 else null
	if is_instance_valid(_target) and target == _target:
		_sight.modulate.a = 0.35 + 0.65 * aim
		_sight.scale = Vector2.ONE * (1.7 - 0.7 * aim)
		return
	_drop_sight()
	if target == null:
		return
	_target = target
	_sight = Fx.new()
	_sight.setup({"shape": "reticle", "r": 17, "speed": 40, "loop": true, "c": "ff6a4c", "edge": "5a1c1c", "z": 4}, Color("ff6a4c"))
	_sight.position = Vector2(0, -target.size().y * 0.5)
	target.add_child(_sight)


func _drop_sight() -> void:
	if is_instance_valid(_sight):
		_sight.ending = true
	_sight = null
	_target = null
