class_name SkillCaster
extends RefCounted
## Runs basic attacks and data-driven skills for the player.

const HIT_POINT: float = 0.42  # fraction of the swing at which damage lands


static func basic_attack(player: Player) -> void:
	var weapon: Dictionary = Game.hero.weapon_type()
	var delay: float = float(Game.stats()["attack_delay"])
	player.swing(str(weapon["anim"]), delay)
	Sound.play("swing" if weapon["kind"] == "melee" else ("cast" if weapon.get("magic", false) else "shoot"))
	var spec: Dictionary = {
		"kind": weapon["kind"], "range": weapon["range"], "percent": 100.0, "hits": 1, "targets": 1,
		"projectile": weapon.get("projectile", ""), "element": "neutral", "tint": "ffffff",
		"vfx": "slash" if weapon["anim"] == "swing" else "hit",
	}
	_after(player, delay * HIT_POINT, func() -> void: _strike(player, spec))


## `fresh` is false while the key is held, so failure messages are not repeated every frame.
static func cast(player: Player, id: String, fresh: bool = true) -> bool:
	var level: int = Game.hero.skill_level(id)
	if level <= 0 or player.cooldowns.has(id):
		return false
	var skill: Dictionary = DB.skills[id]
	if not fresh and skill["type"] != "active":
		return false
	if player.status.has("seal"):
		if fresh:
			Game.toast("Your skills are sealed")
		return false
	var cost: int = int(Scaling.value(skill.get("mpCost"), level))
	if Game.hero.mp < cost:
		if fresh:
			Game.toast("Not enough MP", Color("8fb8ff"))
		return false
	Game.hero.mp -= cost
	var cooldown: float = Scaling.value(skill.get("cooldown"), level)
	if cooldown > 0.0:
		player.cooldowns[id] = cooldown
	var delay: float = float(Game.stats()["attack_delay"]) * 1.05
	player.swing(str(skill["anim"]), delay if skill["type"] == "active" else 0.35)
	var tint: Color = Color(str(skill["tint"]))
	match str(skill["type"]):
		"active":
			Sound.play({"projectile": "shoot", "aoe": "burst"}.get(skill["kind"], "swing") if skill.get("projectile", "") != "bolt" else "cast")
			_after(player, delay * HIT_POINT, func() -> void: _strike(player, _spec(skill, level)))
		"buff":
			Game.hero.buffs[id] = {
				"time": Scaling.value(skill["duration"], level), "stats": CharacterData.scaled_stats(skill, level),
			}
			Sound.play("buff")
			Events.stats_changed.emit()
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.1)
		"heal":
			Sound.play("heal")
			player.restore(int(Scaling.value(skill["heal"], level)), 0)
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.0)
		"movement":
			Sound.play("dash")
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, player.facing, 1.0)
	if skill.has("dash"):
		player.dash(Scaling.value(skill["dash"], level), float(skill.get("iframes", 0.0)))
	return true


static func _spec(skill: Dictionary, level: int) -> Dictionary:
	return {
		"kind": skill["kind"], "range": Scaling.value(skill.get("range"), level),
		"percent": Scaling.value(skill["damagePercent"], level), "hits": int(Scaling.value(skill["hits"], level)),
		"targets": int(Scaling.value(skill["targets"], level)), "projectile": skill.get("projectile", ""),
		"element": skill.get("element", "neutral"), "tint": skill["tint"], "vfx": skill["vfx"],
		"aoe": skill.get("aoe", {}), "status": skill.get("status", {}), "level": level,
	}


## The tween belongs to the player, so a pending hit disappears with them on quit or map unload.
static func _after(player: Player, delay: float, action: Callable) -> void:
	var tween: Tween = player.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		if not player.is_staggered():
			action.call())


static func _strike(player: Player, spec: Dictionary) -> void:
	var tint: Color = Color(str(spec["tint"]))
	match str(spec["kind"]):
		"melee":
			var reach: float = float(spec["range"])
			var area: Rect2 = Rect2(player.global_position + Vector2(-10.0 if player.facing > 0 else 10.0 - reach, -58), Vector2(reach, 64))
			Game.world.vfx(str(spec["vfx"]), player.center() + Vector2(player.facing * reach * 0.5, -4), tint, player.facing, reach / 80.0)
			hit_area(player, area, spec)
		"aoe":
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			Game.world.vfx(str(spec["vfx"]), player.center(), tint, 1, size.x / 110.0)
			hit_area(player, Rect2(player.center() - size * 0.5, size), spec)
		"projectile":
			Game.world.shoot_from_player(player, spec)


static func hit_area(player: Player, area: Rect2, spec: Dictionary) -> void:
	var found: Array[Monster] = []
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and area.intersects(monster.hurt_rect()):
			found.append(monster)
	var origin: Vector2 = player.global_position
	found.sort_custom(func(a: Monster, b: Monster) -> bool:
		return absf(a.global_position.x - origin.x) < absf(b.global_position.x - origin.x))
	for monster: Monster in found.slice(0, int(spec["targets"])):
		hit_monster(player, monster, spec)


static func hit_monster(player: Player, monster: Monster, spec: Dictionary) -> void:
	var direction: int = 1 if monster.global_position.x >= player.global_position.x else -1
	for i: int in int(spec["hits"]):
		if not monster.is_hittable():
			return
		var result: Dictionary = Formulas.roll_hit(player.combat_stats(), Game.hero.level, monster.def,
			float(spec["percent"]), str(spec["element"]), Game.rng)
		monster.take_hit(result, direction, i)
	var status: Dictionary = spec.get("status", {})
	if not status.is_empty() and monster.is_hittable():
		var level: int = int(spec["level"])
		if Game.rng.randf() * 100.0 < Scaling.value(status["chance"], level):
			monster.inflict(str(status["id"]), float(status["duration"]), Scaling.value(status.get("power"), level))
