class_name WindStyle
extends Playstyle
## Windhover: two stances. In Stoop the blade is folded, and attacks dash through enemies, which gives Wind. In Hover it is
## open, and every cut leaves the blade as a slash. Those with Wind behind them pierce the whole line.

const REACH: float = 190.0  # how far a dash looks for enemies
const PLAIN_DASH: float = 100.0
const PAST: float = 30.0  # room behind the last enemy passed
const MOST_WIND: int = 3  # for one dash
const STOOP_PACE: float = 1.12
const FLOAT_FALL: float = 70.0
const QUICKER: float = 0.5  # seconds off Slipstream for each enemy a slash hits
const TURN_COST: int = 2  # for the cut that comes with a turn at full Wind
const SPREAD: float = 11.0

var open: bool = false


## What the weapon looks like in the hands of this job, or "" for itself.
static func blade_for(job: String, weapon: Dictionary, unfolded: bool) -> String:
	var blade: String = str(DB.classes[job].get("blade", ""))
	return "" if blade == "" or weapon.get("weapon_type", "") != "dagger" else blade + ("_2" if unfolded else "_1")


func clear() -> void:
	open = false
	player.doll.hold("")


func note() -> String:
	return "Wind  Hover" if open else "Wind  Stoop"


func pace() -> float:
	return 1.0 if open else STOOP_PACE


func tick(_delta: float) -> void:
	player.doll.hold(blade_for(job, DB.item(str(Game.hero.equipment.get("weapon", {}).get("id", ""))), open))
	# Hovering: falls slowly while cutting.
	if open and player.attack_lock > 0.0 and not player.is_on_floor() and not player.is_climbing() and not player.swims():
		player.velocity.y = minf(player.velocity.y, FLOAT_FALL)


## Turn the Wind. It costs next to no time, so it fits between two cuts.
func act(skill: Dictionary, level: int) -> void:
	open = not open
	player.attack_lock = minf(player.attack_lock, 0.14)
	if player.gauge.value < player.gauge.most():
		return
	player.gauge.value -= TURN_COST
	var spec: Dictionary = SkillCaster.spec_for(skill, level)
	var size: Vector2 = Vector2(float(skill["aoe"]["w"]), float(skill["aoe"]["h"]))
	show_fx(str(skill["id"]), "burst", player.center(), player.facing)
	Sound.play("blade_finish")
	Game.world.shake(5.0)
	SkillCaster.hit_area(player, Rect2(player.center() - size * 0.5, size), spec)


func move(_skill: Dictionary, _level: int) -> bool:
	player.gauge.gain(1)
	return false


func prepare(spec: Dictionary) -> void:
	if (spec["skill"] as Dictionary).has("slash"):
		if open:
			_slash(spec)
		else:
			_dash_through(spec)
	elif open and str(spec["key"]) == "weapon:dagger":
		_fly(spec, "dagger:wind", 210.0)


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
	var slash: Dictionary = spec["skill"]["slash"]
	player.swing("back", player.attack_lock)
	if player.gauge.value > 0:
		player.gauge.value -= 1
		spec["percent"] = float(spec["percent"]) * float(slash["percent"]) / 100.0
		_fly(spec, "windcut:slash", float(slash["range"]))
	else:
		spec["targets"] = 2
		spec["percent"] = float(spec["percent"]) * 0.8
		_fly(spec, "windcut:breeze", float(slash["range"]) * 0.6)


func _fly(spec: Dictionary, look: String, reach_px: float) -> void:
	spec["kind"] = "projectile"
	spec["projectile"] = ""
	spec["range"] = reach_px
	spec["key"] = look
	spec["fx"] = DB.effects[look]
	spec["flies"] = true


## Crossing Gale: three slashes that spread.
func strike(spec: Dictionary) -> void:
	spec["flies"] = true
	var from: Vector2 = player.center() + Vector2(player.facing * 14.0, -2.0)
	var ahead_way: Vector2 = Projectile.aim(from, player.facing, float(spec["range"]))
	for turn: float in [-SPREAD, 0.0, SPREAD]:
		Game.world.shoot_from_companion(player, from, ahead_way.rotated(deg_to_rad(turn)), spec)


func landed(monster: Monster, spec: Dictionary) -> void:
	var met: Dictionary = spec.get_or_add("met", {})
	if met.has(monster):
		return
	met[monster] = true
	if spec.get("flies", false):
		if player.cooldowns.has("slipstream"):
			player.cooldowns["slipstream"] = maxf(0.05, float(player.cooldowns["slipstream"]) - QUICKER)
	elif (spec["skill"] as Dictionary).has("slash") and met.size() <= MOST_WIND:
		player.gauge.gain(1)
