class_name EarthStyle
extends Playstyle
## Crusher and Earthbreaker: hold a skill key to charge the blow, shrugging off hits meanwhile. A full charge raises
## a pillar of rock that stops monsters and their shots, and heavy blows shatter pillars for more damage.

const STAGES: Array[float] = [0.3, 0.7, 1.15]
const TOUGH: float = 0.55  # share of damage taken while charging
const SHATTER_PERCENT: float = 260.0

var _id: String = ""
var _action: String = ""
var _time: float = 0.0
var pillars: Array[RockPillar] = []


func clear() -> void:
	_id = ""
	player.gauge.value = 0
	for pillar: RockPillar in standing():
		pillar.queue_free()
	pillars.clear()


func busy() -> bool:
	return _id != ""


func steady() -> bool:
	return busy()


func soften(damage: int, _attacker: Node2D) -> int:
	return ceili(damage * TOUGH) if busy() else damage


func press(id: String, action: String) -> bool:
	if not DB.skills[id].has("charge"):
		return false
	if not SkillCaster.can_cast(player, id, Input.is_action_just_pressed(action)):
		return true
	_id = id
	_action = action
	_time = 0.0
	player.gauge.value = 0
	player.swing("raise", 1.4)
	return true


func stage() -> int:
	var reached: int = 0
	for at: float in STAGES:
		reached += int(_time >= at)
	return mini(reached, player.gauge.most())


func tick(delta: float) -> void:
	if not busy():
		return
	if player.is_climbing() or player.status.has("stun"):
		_id = ""
		player.gauge.value = 0
		return
	_time += delta * (1.0 + 0.08 * Game.hero.skill_level("mountain_king") + float(Game.stats()["charge_speed"]) / 100.0)
	player.attack_lock = maxf(player.attack_lock, 0.1)
	if stage() > player.gauge.value:
		player.gauge.value = stage()
		var full: bool = player.gauge.value == player.gauge.most()
		show_fx(_id, "gather", player.global_position + Vector2(0, -26))
		Sound.play("stone" if full else "charge")
		if full:
			Game.world.shake(3.0)
	if not Input.is_action_pressed(_action):
		release()


## Lets the blow go with whatever has been gathered.
func release() -> void:
	var id: String = _id
	_id = ""
	player.attack_lock = 0.0
	SkillCaster.cast(player, id, true)
	player.gauge.value = 0


func prepare(spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if not skill.has("charge"):
		return
	var held: int = player.gauge.value
	spec["percent"] = float(spec["percent"]) * (1.0 + held * float(skill["charge"]) / 100.0)
	spec["raise"] = held > 0 and held == player.gauge.most()
	if held > 0:
		spec["range"] = float(spec["range"]) * (1.0 + held * 0.08)
		if spec["aoe"].has("w"):
			spec["aoe"] = (spec["aoe"] as Dictionary).merged({"w": float(spec["aoe"]["w"]) * (1.0 + held * 0.1)}, true)


func striking(spec: Dictionary) -> void:
	if spec.get("raise", false):
		raise_pillar(player.global_position + Vector2(player.facing * 96.0, 0))
		Game.world.shake(9.0)


## Stone Garden: a row of pillars bursts from the ground ahead.
func strike(spec: Dictionary) -> void:
	for i: int in int(spec["skill"]["pillars"]):
		var spot: Vector2 = player.global_position + Vector2(player.facing * (84.0 + i * 88.0), 0)
		raise_pillar(spot)
		SkillCaster.hit_area(player, Rect2(spot - Vector2(48, 110), Vector2(96, 120)), spec)


func standing() -> Array[RockPillar]:
	var found: Array[RockPillar] = []
	for pillar: Variant in pillars:
		if is_instance_valid(pillar) and not (pillar as RockPillar).broken:
			found.append(pillar)
	return found


func most_pillars() -> int:
	return [1, 1, 1, 3, 5][rank()] + ceili(Game.hero.skill_level("mountain_king") * 0.5)


func raise_pillar(spot: Vector2) -> void:
	var map: MapData = Game.world.map
	var ground: float = map.floor_below(spot - Vector2(0, 8))
	if absf(ground - spot.y) > 40.0 or map.is_solid(Vector2i(((spot - Vector2(0, 14)) / MapData.TILE).floor())):
		return
	pillars = standing()
	if pillars.size() >= most_pillars():
		pillars.pop_front().crumble()
	var pillar: RockPillar = RockPillar.new()
	pillar.position = Vector2(spot.x, ground)
	pillars.append(pillar)
	Game.world.add_child(pillar)
	if Game.world.shared != null:
		Game.world.shared.pillar(pillar.position)


func struck(area: Rect2, spec: Dictionary) -> void:
	if not (spec.get("skill", {}) as Dictionary).get("breaks", false):
		return
	for pillar: RockPillar in standing():
		if area.intersects(pillar.body()):
			pillar.crumble()
			_shatter(pillar.global_position)


func _shatter(spot: Vector2) -> void:
	var spec: Dictionary = {
		"kind": "aoe", "percent": SHATTER_PERCENT * (1.0 + float(Game.stats()["pillar_power"]) / 100.0), "hits": 1, "targets": 8,
		"element": "neutral", "tint": "d9a86a", "vfx": "hit", "follow_up": false, "level": 1, "fx": DB.effects["stone_garden"], "skill": {},
	}
	Game.world.fx(DB.effects["stone_garden"]["burst"], spot, Color("d9a86a"), player.facing)
	Game.world.shake(7.0)
	Sound.play("quake")
	SkillCaster.hit_area(player, Rect2(spot - Vector2(130, 130), Vector2(260, 145)), spec)
