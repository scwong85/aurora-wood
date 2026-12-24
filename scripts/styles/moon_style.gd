class_name MoonStyle
extends Playstyle
## Nightblade and Moonshade: thrown stars come back and cut a second time, so it matters where the hero stands. A
## shadow left behind throws copies and can change places with the hero. Caught stars become Moons.

const COPY: float = 0.4

var shadow: HeroShadow = null


func clear() -> void:
	if has_shadow():
		shadow.fade()
	shadow = null


func has_shadow() -> bool:
	return is_instance_valid(shadow) and not shadow.fading


func note() -> String:
	return "Moons  Shadow %ds" % ceili(shadow.time) if has_shadow() else "Moons"


func leave_shadow(seconds: float) -> void:
	clear()
	shadow = HeroShadow.new()
	shadow.time = seconds
	shadow.facing = player.facing
	shadow.position = player.global_position
	Game.world.add_child(shadow)


## First press leaves the shadow, the next one changes places with it.
func act(skill: Dictionary, level: int) -> void:
	if not has_shadow():
		leave_shadow(Scaling.value(skill["duration"], level))
		player.cooldowns["shadow_twin"] = 0.4
		return
	var there: Vector2 = shadow.global_position
	shadow.global_position = player.global_position
	shadow.reset_physics_interpolation()
	show_fx("shadow_twin", "cast", player.global_position, player.facing)
	jump_to(there)
	player.invulnerable = maxf(player.invulnerable, 0.45)


## Moonlit Step leaves the shadow where the step began.
func move(skill: Dictionary, _level: int) -> bool:
	if skill.get("leaves_shadow", false):
		leave_shadow(10.0)
	return false


func share() -> float:
	return COPY + float(Game.stats()["shadow_power"]) / 100.0


## The shadow does whatever the hero does.
func striking(spec: Dictionary) -> void:
	if not has_shadow():
		return
	var copy: Dictionary = spec.duplicate()
	copy["percent"] = float(spec["percent"]) * share()
	copy["follow_up"] = false
	copy["status"] = {}
	copy["copy"] = true
	var look: Dictionary = spec["fx"]
	match str(spec["kind"]):
		"projectile":
			var from: Vector2 = shadow.global_position + Vector2(0, -26)
			var prey: Monster = shadow.nearest(float(spec["range"]))
			if prey != null:
				shadow.facing = 1 if prey.center().x > from.x else -1
				Game.world.shoot_from_companion(player, from, from.direction_to(prey.center()), copy)
		"aoe":
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			Game.world.fx(look.get("strike", []), shadow.global_position + Vector2(0, -30), Color("8f7fd6"), shadow.facing)
			SkillCaster.hit_area(player, Rect2(shadow.global_position - Vector2(size.x * 0.5, size.y * 0.5 + 24.0), size), copy)


## A returning star has reached the hand.
func caught(spec: Dictionary) -> void:
	if not spec.get("copy", false):
		player.gauge.gain(1)
