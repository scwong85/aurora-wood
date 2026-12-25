class_name WindStyle
extends Playstyle
## Windhover, Galewing and Skyreaver: two stances. In Stoop the blade is folded, and attacks dash through enemies, which gives
## Wind. In Hover it is open, and every cut leaves the blade as a slash. Those with Wind behind them pierce the whole line.
## Galewing's cuts land a second time (`echo`). Skyreaver has a Windmate in the other stance, and can hold both at once.

const REACH: float = 190.0  # how far a dash looks for enemies
const PLAIN_DASH: float = 100.0
const PAST: float = 30.0  # room behind the last enemy passed
const MOST_WIND: int = 3  # for one dash
const STOOP_PACE: float = 1.12
const FLOAT_FALL: float = 70.0
const QUICKER: float = 0.5  # seconds off Slipstream for each enemy a slash hits
const TURN_COST: int = 2  # for the cut that comes with a turn at full Wind
const SPREAD: float = 11.0
const FRESH: float = 2.5  # how long a turn strengthens the next skill
const RISE: float = 560.0
const PASSES: int = 3
const PASS_TIME: float = 0.19

var open: bool = false
var both: float = 0.0  # seconds left with both stances at once
var _fresh: float = 0.0
var _later: Array[Dictionary] = []  # cuts still to come: {"time", "run"}
var _passes: int = 0
var _pass_spec: Dictionary = {}
var _pass_time: float = 0.0


## What the weapon looks like in the hands of this job, or "" for itself.
static func blade_for(job_id: String, weapon: Dictionary, unfolded: bool) -> String:
	var blade: String = str(DB.classes[job_id].get("blade", ""))
	return "" if blade == "" or weapon.get("weapon_type", "") != "dagger" else blade + ("_2" if unfolded else "_1")


## Blade and aura, for the hero and for friends.
static func show_stance(doll: PaperDoll, job_id: String, weapon: Dictionary, unfolded: bool, twice: bool) -> void:
	doll.hold(blade_for(job_id, weapon, unfolded or twice))
	var wind: bool = DB.classes[job_id].get("style", "") == "wind"
	doll.surround("" if not wind else "stance:both" if twice else "stance:hover" if unfolded else "stance:stoop", 0.76 + 0.12 * int(DB.classes[job_id]["tier"]))


func clear() -> void:
	open = false
	both = 0.0
	_fresh = 0.0
	_later.clear()
	_passes = 0
	player.doll.hold("")
	player.doll.surround("")


func busy() -> bool:
	return _passes > 0


func note() -> String:
	return "Both skies %ds" % ceili(both) if both > 0.0 else "HOVER" if open else "STOOP"


func tone() -> Color:
	return Color(str(player.gauge.rules()["open"])) if open or both > 0.0 else super()


func pace() -> float:
	return 1.0 if open and both <= 0.0 else STOOP_PACE


func tick(delta: float) -> void:
	both = maxf(0.0, both - delta)
	_fresh = maxf(0.0, _fresh - delta)
	show_stance(player.doll, job, DB.item(str(Game.hero.equipment.get("weapon", {}).get("id", ""))), open, both > 0.0)
	for cut: Dictionary in _later.duplicate():
		cut["time"] = float(cut["time"]) - delta
		if float(cut["time"]) <= 0.0:
			_later.erase(cut)
			(cut["run"] as Callable).call()
	if _passes > 0:
		_storm_on(delta)
	# Hovering: falls slowly while cutting.
	if open and player.attack_lock > 0.0 and not player.is_on_floor() and not player.is_climbing() and not player.swims():
		player.velocity.y = minf(player.velocity.y, FLOAT_FALL)


func _soon(time: float, run: Callable) -> void:
	_later.append({"time": time, "run": run})


# --- Turning and moving -----------------------------------------------------------------------

func act(skill: Dictionary, level: int) -> void:
	if skill["type"] == "mate":
		Game.hero.buffs[skill["id"]] = {"time": Scaling.value(skill["duration"], level), "stats": {}}
	else:
		_turn(skill, level)


## Turn the Wind. It costs next to no time, so it fits between two cuts.
func _turn(skill: Dictionary, level: int) -> void:
	open = not open
	_fresh = FRESH
	player.attack_lock = minf(player.attack_lock, 0.14)
	show_fx(str(skill["id"]), "hover" if open else "stoop", player.center(), player.facing)
	say("HOVER" if open else "STOOP", "ffd06a" if open else "7fe0d0")
	if player.gauge.value < player.gauge.most():
		return
	player.gauge.value -= TURN_COST
	var spec: Dictionary = SkillCaster.spec_for(skill, level)
	spec["turn"] = true
	spec["percent"] = float(spec["percent"]) * (1.0 + float(Game.stats()["turn_power"]) / 100.0) * (1.0 + 0.1 * Game.hero.skill_level("ever_aloft"))
	var size: Vector2 = Vector2(float(skill["aoe"]["w"]), float(skill["aoe"]["h"]))
	show_fx(str(skill["id"]), "burst", player.center(), player.facing)
	Sound.play("blade_finish")
	Game.world.shake(5.0)
	SkillCaster.hit_area(player, Rect2(player.center() - size * 0.5, size), spec)


func move(_skill: Dictionary, _level: int) -> bool:
	player.gauge.gain(1)
	return false


# --- Cutting ----------------------------------------------------------------------------------

func prepare(spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if skill.is_empty():
		if open and str(spec["key"]) == "weapon:dagger":
			_fly(spec, "dagger:wind", 210.0)
		return
	if _fresh > 0.0:
		_fresh = 0.0
		spec["percent"] = float(spec["percent"]) * (1.0 + float(Game.stats()["turn_power"]) / 100.0)
	if not skill.has("slash"):
		return
	_call_mate(spec.duplicate())
	if both > 0.0:
		var slash: Dictionary = spec.duplicate()
		_strong(slash)
		spec["slash"] = slash
		_dash_through(spec)
	elif open:
		_slash(spec)
	else:
		_dash_through(spec)


## Past everybody within reach, up to the last of them. With nobody ahead but somebody behind, the hero turns round, so
## holding the key goes back and forth through a crowd.
func _dash_through(spec: Dictionary) -> void:
	var length: float = _way_through(player.facing)
	if length <= 0.0 and Input.get_axis("move_left", "move_right") == 0.0:
		length = _way_through(-player.facing)
		if length > 0.0:
			player.facing = -player.facing
	length = _until_ledge(length if length > 0.0 else PLAIN_DASH)
	spec["from"] = player.global_position.x
	spec["range"] = 44.0 + length * 0.4  # the strike lands just before the dash ends
	Game.world.ghosts(player, Color(str(spec["tint"])), 4)
	player.dash(length, 0.24)


func _way_through(way: int) -> float:
	var length: float = 0.0
	for monster: Monster in Game.world.monsters():
		var gap: Vector2 = monster.center() - player.center()
		if monster.is_hittable() and gap.x * way > 0.0 and gap.x * way < REACH and absf(gap.y) < 80.0:
			length = maxf(length, gap.x * way + monster.size().x * 0.5 + PAST)
	return minf(length, REACH + 50.0)


## A dash on the ground stays on it.
func _until_ledge(length: float) -> float:
	if not player.is_on_floor():
		return length
	var feet: Vector2 = player.global_position
	var safe: float = 0.0
	while safe < length:
		var next: Vector2 = feet + Vector2(player.facing * (safe + 16.0), -8.0)
		if Game.world.map.floor_below(next) > feet.y + 20.0:
			return safe
		safe += 16.0
	return length


## A cut that flies. Without Wind it is only a breeze.
func _slash(spec: Dictionary) -> void:
	player.swing("back", player.attack_lock)
	if player.gauge.value > 0:
		if Game.rng.randf() * 100.0 >= float(Game.stats()["wind_luck"]):
			player.gauge.value -= 1
		_strong(spec)
	else:
		spec["targets"] = 2
		spec["percent"] = float(spec["percent"]) * 0.8
		_fly(spec, "windcut:breeze", float(spec["skill"]["slash"]["range"]) * 0.6)


func _strong(spec: Dictionary) -> void:
	var slash: Dictionary = spec["skill"]["slash"]
	spec["percent"] = float(spec["percent"]) * float(slash["percent"]) / 100.0
	_fly(spec, str(spec["skill"]["id"]) + ":slash", float(slash["range"]))
	spec["girth"] = 24.0 if rank() >= 4 else 7.0


func _fly(spec: Dictionary, look: String, reach_px: float) -> void:
	spec["kind"] = "projectile"
	spec["projectile"] = ""
	spec["range"] = reach_px
	spec["key"] = look
	spec["fx"] = DB.effects[look]
	spec["flies"] = true


func _throw(spec: Dictionary, from: Vector2, way: Vector2) -> void:
	spec["range"] = float(spec["range"]) / 1.3  # companions reach further
	Game.world.shoot_from_companion(player, from, way, spec)


## The wind that comes after a slash. The one after a dash is in `struck`.
func striking(spec: Dictionary) -> void:
	if spec.has("slash"):
		var slash: Dictionary = spec["slash"]
		var spot: Vector2 = player.center()
		_throw(slash, spot, Projectile.aim(spot, player.facing, float(slash["range"])))
		_echo_slash(slash)
	elif spec.get("flies", false):
		_echo_slash(spec)
	if (spec["skill"] as Dictionary).has("both"):
		both = Scaling.value(spec["skill"]["both"], int(spec["level"]))


func _echo_slash(spec: Dictionary) -> void:
	if not (spec["skill"] as Dictionary).has("echo"):
		return
	var second: Dictionary = _echo_of(spec)
	_fly(second, "wind:echo", float(spec["skill"]["slash"]["range"]))
	var way: int = player.facing
	_soon(0.16, func() -> void: _throw(second, player.center(), Projectile.aim(player.center(), way, float(second["range"]))))


func _echo_of(spec: Dictionary) -> Dictionary:
	var second: Dictionary = spec.duplicate()
	second.erase("slash")
	second["percent"] = float(spec["percent"]) * float(spec["skill"]["echo"]) / 100.0
	second["follow_up"] = false
	second["echo"] = true
	second["met"] = spec.get_or_add("met", {})
	return second


func struck(area: Rect2, spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if not skill.has("echo") or spec.get("echo", false):
		return
	var second: Dictionary = _echo_of(spec)
	var way: int = player.facing
	_soon(0.26, func() -> void:
		show_fx(str(skill["id"]), "echo", area.get_center(), way)
		SkillCaster.hit_area(player, area, second))


## The Windmate answers with the other stance.
func _call_mate(spec: Dictionary) -> void:
	if not Game.hero.buffs.has("windmate"):
		return
	spec["percent"] = float(spec["percent"]) * Scaling.value(DB.skills["windmate"]["share"], Game.hero.skill_level("windmate")) / 100.0
	spec["follow_up"] = false
	spec["echo"] = true  # leaves no echo of its own
	spec["mate"] = true
	var way: int = player.facing
	if open and both <= 0.0:
		spec["fx"] = DB.effects["windmate:dive"]
		_soon(0.3, func() -> void:
			var from: Vector2 = player.center()
			show_fx("windmate", "stand", from, way)
			Sound.play("hawk")
			SkillCaster.hit_area(player, Rect2(from + Vector2(-20.0 if way > 0 else -240.0, -50.0), Vector2(260.0, 90.0)), spec))
	else:
		_fly(spec, "windmate:slash", float(spec["skill"]["slash"]["range"]))
		_soon(0.3, func() -> void:
			# It aims for itself, from above the shoulder.
			var from: Vector2 = player.center() + Vector2(-way * 30.0, -44.0)
			var prey: Monster = _nearest()
			_throw(spec, from, from.direction_to(prey.center()) if prey != null else Vector2(way, 0.1).normalized()))


func _nearest() -> Monster:
	var best: Monster = null
	var gap: float = 420.0
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and monster.center().distance_to(player.center()) < gap:
			gap = monster.center().distance_to(player.center())
			best = monster
	return best


# --- Skills of their own kind -----------------------------------------------------------------

func strike(spec: Dictionary) -> void:
	match str(spec["kind"]):
		"gale":
			_crossing_gale(spec)
		"updraft":
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			SkillCaster.hit_area(player, Rect2(player.global_position - Vector2(size.x * 0.5, size.y - 10.0), size), spec)
			player.velocity.y = -RISE
			player.invulnerable = maxf(player.invulnerable, 0.35)
		"storm":
			if open:
				spec["hits"] = int(spec["hits"]) * PASSES
				spec["girth"] = 90.0
				_fly(spec, "storm_front:slash", float(spec["range"]))
				var from: Vector2 = player.center() + Vector2(player.facing * 14.0, -20.0)
				_throw(spec, from, Vector2(player.facing, 0.0))
			else:
				_passes = PASSES
				_pass_spec = spec
				_pass_time = 0.0


## Crossing Gale: three slashes that spread.
func _crossing_gale(spec: Dictionary) -> void:
	spec["flies"] = true
	var from: Vector2 = player.center() + Vector2(player.facing * 14.0, -2.0)
	var ahead_way: Vector2 = Projectile.aim(from, player.facing, float(spec["range"]))
	for turn: float in [-SPREAD, 0.0, SPREAD]:
		Game.world.shoot_from_companion(player, from, ahead_way.rotated(deg_to_rad(turn)), spec)


## Storm Front in Stoop: through them, back, and through again.
func _storm_on(delta: float) -> void:
	player.attack_lock = maxf(player.attack_lock, 0.08)
	player.invulnerable = maxf(player.invulnerable, 0.3)
	_pass_time -= delta
	if _pass_time > 0.0:
		return
	if _passes < PASSES:
		player.facing = -player.facing
	_passes -= 1
	_pass_time = PASS_TIME
	var length: float = _until_ledge(maxf(_way_through(player.facing), 170.0))
	var start: Vector2 = player.center()
	Game.world.ghosts(player, Color(str(_pass_spec["tint"])), 5)
	player.swing("dive", PASS_TIME)
	player.dash(length, 0.4)
	Sound.play("dash")
	show_fx("storm_front", "stand", start + Vector2(player.facing * length * 0.5, 0.0), player.facing)
	SkillCaster.hit_area(player, Rect2(start - Vector2(0.0, 45.0), Vector2(0.0, 80.0)).expand(start + Vector2(player.facing * (length + 30.0), 0.0)).grow_individual(24.0, 0.0, 24.0, 0.0), _pass_spec)


# --- Hitting ----------------------------------------------------------------------------------

func landed(monster: Monster, spec: Dictionary) -> void:
	var met: Dictionary = spec.get_or_add("met", {})
	if met.has(monster):
		return
	met[monster] = true
	if spec.get("turn", false):
		if met.size() <= 2 and Game.hero.skill_level("ever_aloft") > 0:
			player.gauge.gain(1)
	elif spec.get("flies", false):
		if player.cooldowns.has("slipstream"):
			player.cooldowns["slipstream"] = maxf(0.05, float(player.cooldowns["slipstream"]) - QUICKER)
	elif (spec["skill"] as Dictionary).has("slash") and met.size() <= (1 if spec.has("mate") else MOST_WIND):
		player.gauge.gain(1)
