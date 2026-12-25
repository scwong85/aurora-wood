class_name LightStyle
extends Playstyle
## Cleric and Lightbringer: holy hits heal, and healing beyond full health becomes a shield of Light. The shield takes
## damage and strengthens attacks, or Judgement throws it all at one enemy. The only line that holds ground.

const PER_HIT: float = 0.004
const FADE: float = 0.012  # share of the largest shield lost each second
const BURST_REST: float = 6.0
const HOLY_GROUND: float = 1.2

var shield: float = 0.0
var zone: SkillField = null
var _burst_wait: float = 0.0


func clear() -> void:
	shield = 0.0
	player.gauge.value = 0


func most() -> float:
	return float(Game.stats()["max_hp"]) * ((0.5 if rank() >= 3 else 0.3) + 0.06 * Game.hero.skill_level("unbreaking_light")) * (1.0 + float(Game.stats()["shield_size"]) / 100.0)


func overheal(amount: int) -> void:
	shield = minf(shield + amount, most())


## First Morning fills the whole shield.
func fill() -> void:
	shield = most()
	player.restore(int(Game.stats()["max_hp"]), 0)


func tick(delta: float) -> void:
	_burst_wait = maxf(0.0, _burst_wait - delta)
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
		if shield <= 0.0 and _burst_wait <= 0.0 and Game.hero.skill_level("unbreaking_light") > 0:
			_burst()
	return damage - taken


## Unbreaking Light: a shield that is broken through goes off in the attacker's face.
func _burst() -> void:
	_burst_wait = BURST_REST
	player.invulnerable = maxf(player.invulnerable, 1.0)
	var spec: Dictionary = SkillCaster.spec_for(DB.skills["unbreaking_light"], Game.hero.skill_level("unbreaking_light"))
	show_fx("unbreaking_light", "burst", player.center(), player.facing)
	Game.world.shake(8.0)
	Sound.play("dawn_burst")
	SkillCaster.hit_area(player, Rect2(player.center() - Vector2(210, 120), Vector2(420, 240)), spec)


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
