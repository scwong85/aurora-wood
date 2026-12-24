class_name LightStyle
extends Playstyle
## Cleric and Lightbringer: holy hits heal, and healing beyond full health becomes a shield of Light. The shield takes
## damage and strengthens attacks, or Judgement throws it all at one enemy. The only line that holds ground.

const PER_HIT: float = 0.004
const FADE: float = 0.012  # share of the largest shield lost each second
const HOLY_GROUND: float = 1.2

var shield: float = 0.0
var zone: SkillField = null


func clear() -> void:
	shield = 0.0
	player.gauge.value = 0


func most() -> float:
	return float(Game.stats()["max_hp"]) * (0.5 if rank() == 3 else 0.3)


func overheal(amount: int) -> void:
	shield = minf(shield + amount, most())


func tick(delta: float) -> void:
	shield = clampf(shield - most() * FADE * delta, 0.0, most())
	player.gauge.value = ceili(shield / most() * player.gauge.most())


func note() -> String:
	return "Light  %d" % ceili(shield) if shield > 0.0 else "Light"


func spend() -> int:
	var pips: int = player.gauge.value
	shield = 0.0
	player.gauge.value = 0
	return pips


func soften(damage: int, _attacker: Node2D) -> int:
	var taken: int = mini(damage, ceili(shield))
	if taken > 0:
		shield = maxf(0.0, shield - taken)
		Sound.play("guard")
		Game.world.fx(DB.effects["mend"]["shield"], player.center(), Color("fff0b8"))
	return damage - taken


func on_ground() -> bool:
	return is_instance_valid(zone) and not zone.is_queued_for_deletion() and zone.area.intersects(player.hurt_rect())


func damage_mult(_monster: Monster, spec: Dictionary) -> float:
	return HOLY_GROUND if spec["element"] == "holy" and on_ground() and spec["kind"] != "field" else 1.0


func landed(_monster: Monster, spec: Dictionary) -> void:
	if spec["element"] == "holy" and spec["kind"] != "field":
		player.restore(ceili(float(Game.stats()["max_hp"]) * PER_HIT), 0, false)


## Light Step returns to the hero's own holy ground from anywhere near.
func move(_skill: Dictionary, _level: int) -> bool:
	if not is_instance_valid(zone) or zone.is_queued_for_deletion() or on_ground():
		return false
	var spot: Vector2 = Vector2(zone.area.get_center().x, zone.area.end.y - 6.0)
	if spot.distance_to(player.global_position) > 900.0:
		return false
	jump_to(spot)
	player.invulnerable = maxf(player.invulnerable, 0.5)
	show_fx("light_step", "cast", spot, player.facing)
	return true
