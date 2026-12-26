class_name FeatherStyle
extends Playstyle
## Fletcher, Arrowwing and Seraph: arrows float around the hero, and grow back with time and hits. While any are there, the
## formation they float in helps: the Halo stops a hit, the Fan shoots along, the Spear lends its point. Release fires them
## all, in a way that belongs to the formation. Ascend turns them into wings, which last until the last feather is gone.
## With the wings of an Arrowwing two formations work at once.

const NAMES: Array[String] = ["HALO", "FAN", "SPEAR"]
const TONES: Array[String] = ["8ff0c8", "9fc8ff", "c9a8ff"]
const GROW_TIME: float = 1.8  # for one arrow
const GROW_HIT: float = 0.5  # of an arrow, for an attack that hits
const SPEAR_POWER: float = 1.22
const WEAR_SHOT: float = 0.5  # of a feather, for an attack
const FEATHER_TIME: float = 4.0  # one falls by itself after this long
const GLIDE_FALL: float = 70.0
const HOP: float = 0.9
const WINGED_RELEASE: float = 1.25
const TWICE: float = 0.62  # for each of two formations at once
const SPLIT_TURN: float = 9.0
const QUILLS: int = 2  # arrows that Guardian Quill needs
const TRAP_TIME: float = 8.0
const MOST_TRAPS: int = 2

var formation: int = Quiver.FAN
var last: int = Quiver.HALO
var winged: bool = false
var _growth: float = 0.0
var _wear: float = 0.0
var _block: float = 0.0
var _blocked: bool = false
var _hopped: bool = false
var _quiver: Quiver = null
var _traps: Array[Dictionary] = []


func begin() -> void:
	player.gauge.value = player.gauge.most()


func clear() -> void:
	winged = false
	_wear = 0.0
	_growth = 0.0
	_block = 0.0
	_later.clear()
	for trap: Dictionary in _traps:
		_drop_trap(trap)
	_traps.clear()
	if is_instance_valid(_quiver):
		_quiver.queue_free()
	_quiver = null


func note() -> String:
	var text: String = NAMES[formation] + (" + " + NAMES[last] if twice() else "")
	return "Wings: " + text if winged else text


func tone() -> Color:
	return Color(TONES[formation])


func pace() -> float:
	return 1.08 if winged else 1.0


## The wings of an Arrowwing hold two formations.
func twice() -> bool:
	return winged and rank() >= 3


func holds(form: int) -> bool:
	return player.gauge.value > 0 and (formation == form or twice() and last == form)


## How good the hero is at a formation: the wait of the Halo, the share of the Fan, the point of the Spear.
func _value(key: String) -> float:
	return Scaling.value(DB.skills["formation"][key], maxi(1, Game.hero.skill_level("formation")))


## What friends need to draw the same arrows.
func code() -> int:
	return Quiver.code_of(formation, last if twice() else Quiver.NONE, winged, player.gauge.value)


func tick(delta: float) -> void:
	_blocked = false
	_block = maxf(0.0, _block - delta)
	_run_later(delta)
	_tick_traps(delta)
	if winged:
		_use_feather(delta / FEATHER_TIME)
	else:
		_grow(delta / GROW_TIME)
	if player.is_on_floor() or player.is_climbing():
		_hopped = false
	elif winged and Game.world.course == null and not player.swims() and Input.is_action_pressed("jump"):
		player.velocity.y = minf(player.velocity.y, GLIDE_FALL)
	if not is_instance_valid(_quiver):
		_quiver = Quiver.new()
		player.add_child(_quiver)
	_quiver.rank = rank()
	_quiver.facing = player.facing
	_quiver.read(code())
	_quiver.modulate = player.doll.modulate


func _grow(part: float) -> void:
	if player.gauge.value >= player.gauge.most():
		_growth = 0.0
		return
	_growth += part
	if _growth >= 1.0:
		_growth -= 1.0
		player.gauge.gain(1)


## Wings lose a feather now and then, and one with every second attack. A negative `part` puts them back.
func _use_feather(part: float) -> void:
	_wear += part
	if _wear >= 1.0:
		_wear -= 1.0
		player.gauge.value = maxi(0, player.gauge.value - 1)
	elif _wear <= -1.0:
		_wear += 1.0
		player.gauge.gain(1)
	if player.gauge.value <= 0:
		_fold()


func _fold() -> void:
	winged = false
	_wear = 0.0
	_growth = 0.0
	show_fx("ascend", "fold", player.center(), player.facing)
	Sound.play("rustle")


## A second jump, once, while the wings are out.
func hop() -> bool:
	if not winged or _hopped or player.swims() or Game.world.course != null:
		return false
	_hopped = true
	player.velocity.y = -float(Game.stats()["jump_velocity"]) * HOP
	show_fx("ascend", "hop", player.global_position, player.facing)
	Sound.play("wing")
	return true


# --- Skills of their own kind -----------------------------------------------------------------

func allows(skill: Dictionary) -> bool:
	match str(skill.get("type", "")):
		"ascend":
			if winged:
				return false
			if player.gauge.value < player.gauge.most():
				Game.toast("Your wings need all your arrows")
				return false
		"quill":
			return player.gauge.value >= QUILLS
	return player.gauge.value > 0 if skill.get("kind", "") == "release" else true


func act(skill: Dictionary, level: int) -> void:
	match str(skill["type"]):
		"formation":
			_change(skill)
		"ascend":
			_ascend()
		"quill":
			player.gauge.value -= QUILLS
			player.status.clear()
			Game.hero.buffs[skill["id"]] = {"time": Player.LENT_SHIELD_TIME, "stats": {},
				"shield": int(Scaling.value(skill["shield_pct"], level) / 100.0 * float(Game.stats()["max_hp"]))}
			SkillCaster._bless(player, skill, level)


## The next formation, or with up the Halo and with down the Spear.
func _change(skill: Dictionary) -> void:
	var next: int = (formation + 1) % NAMES.size()
	if Input.is_action_pressed("move_up") and formation != Quiver.HALO:
		next = Quiver.HALO
	elif Input.is_action_pressed("move_down") and formation != Quiver.SPEAR:
		next = Quiver.SPEAR
	last = formation
	formation = next
	player.attack_lock = minf(player.attack_lock, 0.08)
	show_fx(str(skill["id"]), ["halo", "fan", "spear"][formation], player.center(), player.facing)
	say(NAMES[formation], TONES[formation])


func _ascend() -> void:
	winged = true
	_wear = 0.0
	_hopped = false
	player.invulnerable = maxf(player.invulnerable, 0.5)
	if not player.swims() and Game.world.course == null:
		player.velocity.y = minf(player.velocity.y, -300.0)
	say("ASCEND", "e6dcff", true)


func move(skill: Dictionary, level: int) -> bool:
	_lay_trap(skill, level)
	return false


# --- The arrow Featherstep leaves behind --------------------------------------------------------

func _lay_trap(skill: Dictionary, level: int) -> void:
	if _traps.size() >= MOST_TRAPS:
		_drop_trap(_traps.pop_front())
	var art: Node2D = Node2D.new()
	art.position = player.global_position
	art.z_index = 4
	for data: Dictionary in DB.effects["featherstep"]["stand"]:
		var layer: Fx = Fx.new()
		layer.setup(data.merged({"loop": true}), Color(str(skill["tint"])))
		layer.position = Vector2(float(data.get("x", 0)), float(data.get("y", 0)))
		art.add_child(layer)
	Game.world.add_child(art)
	_traps.append({"spot": player.global_position, "time": TRAP_TIME, "art": art, "spec": _tuned(SkillCaster.spec_for(skill, level))})


func _drop_trap(trap: Dictionary) -> void:
	if is_instance_valid(trap["art"]):
		(trap["art"] as Node2D).queue_free()


func _tick_traps(delta: float) -> void:
	for trap: Dictionary in _traps.duplicate():
		trap["time"] = float(trap["time"]) - delta
		var spot: Vector2 = trap["spot"]
		var near: Rect2 = Rect2(spot - Vector2(26, 60), Vector2(52, 64))
		var met: bool = Game.world.monsters().any(func(m: Monster) -> bool: return m.is_hittable() and near.intersects(m.hurt_rect()))
		# It gives the hero a moment to get away first.
		if met and float(trap["time"]) < TRAP_TIME - 0.25:
			var spec: Dictionary = trap["spec"]
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			show_fx("featherstep", "burst", spot)
			Sound.play("glass_burst")
			SkillCaster.hit_area(player, Rect2(spot - Vector2(size.x * 0.5, size.y - 10.0), size), spec)
			trap["time"] = 0.0
		if float(trap["time"]) <= 0.0:
			_drop_trap(trap)
			_traps.erase(trap)


# --- Shooting ---------------------------------------------------------------------------------

## Floating arrows hit harder with some passives.
func _tuned(spec: Dictionary) -> Dictionary:
	spec["percent"] = float(spec["percent"]) * (1.0 + float(Game.stats()["arrow_power"]) / 100.0)
	return spec


func prepare(spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if skill.get("kind", "") == "field":
		_tuned(spec)
	if spec["kind"] != "projectile" or float(Scaling.value(skill.get("cooldown"), 1)) > 0.0:
		return
	spec["main"] = true
	if holds(Quiver.SPEAR):
		spec["sharp"] = true
		spec["percent"] = float(spec["percent"]) * SPEAR_POWER
		if not skill.is_empty():
			spec["targets"] = int(spec["targets"]) + 3


func sharpen(stats: Dictionary, spec: Dictionary) -> void:
	if spec.get("sharp", false):
		stats["crit_rate"] = float(stats["crit_rate"]) + _value("point")
		stats["crit_damage"] = float(stats["crit_damage"]) + 2.0 * _value("point")


func striking(spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if skill.get("ascends", false):
		player.gauge.gain(player.gauge.most())
		_ascend()
	if not spec.get("main", false):
		return
	if skill.has("split") and player.gauge.value > 0:
		_split(spec)
	if holds(Quiver.FAN):
		_throw(_dart("formation:dart", "formation", float(spec["percent"]) * int(spec["hits"]) * _value("along") / 100.0), Game.rng.randi() % 5, _nearest(460.0))
	if winged:
		var level: int = maxi(1, Game.hero.skill_level("ascend"))
		var prey: Monster = _nearest(480.0)
		for i: int in 2:
			_throw(_dart("ascend:feather", "ascend", Scaling.value(DB.skills["ascend"]["damagePercent"], level)), i, prey)
		if Game.rng.randf() * 100.0 >= float(Game.stats()["feather_luck"]):
			_use_feather(WEAR_SHOT)


## Prism Shot breaks in three on its way through the floating arrows.
func _split(spec: Dictionary) -> void:
	var from: Vector2 = player.center()
	var way: Vector2 = Projectile.aim(from, player.facing, float(spec["range"]))
	for turn: float in [-SPLIT_TURN, SPLIT_TURN]:
		var side: Dictionary = spec.duplicate()
		side.erase("main")
		side["follow_up"] = false
		side["percent"] = float(spec["percent"]) * float(spec["skill"]["split"]) / 100.0
		side["key"] = str(spec["skill"]["id"]) + ":split"
		side["fx"] = DB.effects[side["key"]]
		side["range"] = float(spec["range"]) / 1.3
		Game.world.shoot_from_companion(player, from, way.rotated(deg_to_rad(turn)), side)


func _dart(look: String, id: String, percent: float) -> Dictionary:
	var skill: Dictionary = DB.skills[id]
	return _tuned({"kind": "projectile", "range": 480.0, "percent": percent, "hits": 1, "targets": 1, "projectile": "", "element": "neutral",
		"tint": skill["tint"], "vfx": "hit", "aoe": {}, "level": 1, "fx": DB.effects[look], "skill": {}, "spent": 0, "key": look, "follow_up": false})


## From where the arrow floats to its prey, or straight ahead.
func _throw(spec: Dictionary, index: int, prey: Monster) -> void:
	var from: Vector2 = player.global_position + (_quiver.spot(index) if is_instance_valid(_quiver) else Quiver.MIDDLE)
	var way: Vector2 = from.direction_to(prey.center()) if is_instance_valid(prey) else Vector2(player.facing, 0.05).normalized()
	Game.world.shoot_from_companion(player, from, way, spec)


func _near(range_px: float) -> Array[Monster]:
	var found: Array[Monster] = []
	var from: Vector2 = player.center()
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and monster.center().distance_to(from) < range_px:
			found.append(monster)
	found.sort_custom(func(a: Monster, b: Monster) -> bool: return a.center().distance_squared_to(from) < b.center().distance_squared_to(from))
	return found


## Who stands ahead comes first.
func _nearest(range_px: float) -> Monster:
	var found: Monster = ahead(range_px, 200.0)
	if found != null:
		return found
	var all: Array[Monster] = _near(range_px)
	return null if all.is_empty() else all[0]


func strike(spec: Dictionary) -> void:
	_tuned(spec)
	var forms: Array[int] = [formation]
	if twice() and last != formation:
		forms.append(last)
		spec["percent"] = float(spec["percent"]) * TWICE
	if spec["kind"] == "release":
		var arrows: int = player.gauge.spend()
		if winged:
			spec["percent"] = float(spec["percent"]) * WINGED_RELEASE
			_fold()
		for form: int in forms:
			_release(form, arrows, spec.duplicate())
	else:
		spec["percent"] = float(spec["percent"]) * (1.0 + float(spec["skill"]["per_arrow"]) / 100.0 * player.gauge.value)
		for form: int in forms:
			_rain(form, spec.duplicate())


func _release(form: int, arrows: int, spec: Dictionary) -> void:
	var percent: float = float(spec["percent"])
	match form:
		Quiver.HALO:
			spec["hits"] = mini(arrows, 6)
			spec["percent"] = percent * arrows * 0.5 / int(spec["hits"])
			spec["targets"] = 12
			show_fx("release", "burst", player.center(), player.facing)
			Sound.play("blade_wide")
			var area: Rect2 = Rect2(player.center(), Vector2.ZERO).grow_individual(170.0, 110.0, 170.0, 60.0)
			SkillCaster.hit_area(player, area, spec)
			for monster: Monster in Game.world.monsters():
				if monster.is_hittable() and area.intersects(monster.hurt_rect()):
					monster.shove(260.0 if monster.global_position.x >= player.global_position.x else -260.0)
		Quiver.FAN:
			# Each one looks for its own prey, the closest first.
			var prey: Array[Monster] = _near(480.0)
			for i: int in arrows:
				var dart: Dictionary = spec.duplicate()
				dart.merge({"kind": "projectile", "range": 480.0, "hits": 1, "targets": 1, "key": "release:fan", "fx": DB.effects["release:fan"], "follow_up": false}, true)
				var goal: Monster = null if prey.is_empty() else prey[i % prey.size()]
				_soon(0.035 * i, func() -> void:
					Sound.play("bow")
					_throw(dart, i, goal if is_instance_valid(goal) and goal.is_hittable() else _nearest(480.0)))
		Quiver.SPEAR:
			spec.merge({"kind": "projectile", "range": 480.0, "hits": 3, "percent": percent * arrows * 0.95 / 3.0, "targets": 10, "girth": 20.0, "key": "release:spear",
				"fx": DB.effects["release:spear"], "sharp": true}, true)
			var from: Vector2 = player.center() + Vector2(player.facing * 10.0, -4.0)
			Game.world.shake(5.0)
			Sound.play("crossbow_big")
			Game.world.shoot_from_companion(player, from, Projectile.aim(from, player.facing, 560.0), spec)


## Arrowfall: around the hero, over everybody ahead, or all of it on one enemy.
func _rain(form: int, spec: Dictionary) -> void:
	var feet: Vector2 = Game.world.ground_below(player.global_position)
	var size: Vector2 = Vector2(440.0, 260.0)
	match form:
		Quiver.FAN:
			size.x = 520.0
			feet.x += player.facing * 270.0
		Quiver.SPEAR:
			size = Vector2(130.0, 340.0)
			spec["percent"] = float(spec["percent"]) * 1.45
			spec["targets"] = 3
			spec["sharp"] = true
			var prey: Monster = _nearest(480.0)
			feet = Game.world.ground_below(prey.global_position - Vector2(0, 8)) if prey != null else feet + Vector2(player.facing * 200.0, 0)
	if form != Quiver.HALO:
		spec["status"] = {}
	show_fx("arrowfall", ["halo", "fan", "spear"][form], feet, player.facing)
	SkillCaster.hit_area(player, Rect2(feet - Vector2(size.x * 0.5, size.y - 12.0), size), spec)


# --- Hitting and being hit --------------------------------------------------------------------

func landed(_monster: Monster, spec: Dictionary) -> void:
	if not spec.get("main", false) or spec.get("counted", false):
		return
	spec["counted"] = true
	if not winged:
		_grow(GROW_HIT)
	elif Game.hero.skill_level("everplume") > 0:
		_use_feather(-(0.2 + 0.04 * Game.hero.skill_level("everplume")))


## An arrow of the Halo takes the whole hit. The next one needs a while to get into place.
func soften(damage: int, _attacker: Node2D) -> int:
	if damage <= 0 or _block > 0.0 or not holds(Quiver.HALO):
		return damage
	_block = _value("block")
	_blocked = true
	player.gauge.value -= 1
	show_fx("formation", "shield", player.center(), player.facing)
	Sound.play("guard")
	say("BLOCK", TONES[Quiver.HALO])
	return 0


func steady() -> bool:
	return _blocked
