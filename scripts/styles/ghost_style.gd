class_name GhostStyle
extends Playstyle
## Duelist and Phantom: blink behind an enemy and stab it in the back. Every attack that connects adds a combo point,
## two from behind, and finishers spend them. Vanish hides the hero until the next strike.

const BACKSTAB: float = 1.35
const FROM_HIDING: float = 1.6
const DAZE: float = 1.3

var _hidden: float = 0.0


func clear() -> void:
	_hidden = 0.0


func hidden() -> bool:
	return _hidden > 0.0


func note() -> String:
	return "Hidden %ds" % ceili(_hidden) if hidden() else "Combo"


func tick(delta: float) -> void:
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
	if not (spec["skill"] as Dictionary).has("spends"):
		player.gauge.gain(2 if back else 1)


## Appears behind the enemy ahead, which needs a moment to turn round. With nobody near it is a plain dash.
func move(skill: Dictionary, level: int) -> bool:
	if not skill.has("blink"):
		return false
	var prey: Monster = ahead(Scaling.value(skill["blink"], level))
	if prey == null:
		return false
	var map: MapData = Game.world.map
	for side: int in [-prey.facing, prey.facing]:
		var x: float = prey.global_position.x + side * (prey.size().x * 0.5 + 20.0)
		var spot: Vector2 = Vector2(x, map.floor_below(Vector2(x, prey.global_position.y - 8.0)))
		if absf(spot.y - prey.global_position.y) > 110.0 or map.is_solid(Vector2i(((spot - Vector2(0, 14)) / MapData.TILE).floor())) \
				or x < 14.0 or x > map.bounds().end.x - 14.0:
			continue
		prey.daze(DAZE, -side)
		jump_to(spot)
		player.facing = -side
		player.invulnerable = maxf(player.invulnerable, float(skill["iframes"]))
		show_fx(str(skill["id"]), "cast", spot + Vector2(0, -30), player.facing)
		return true
	return false
