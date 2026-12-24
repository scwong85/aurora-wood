class_name SkillCaster
extends RefCounted
## Runs basic attacks and data-driven skills for the player.

const FINAL_ATTACK_PERCENT: float = 120.0
const CHAIN_LEAP: float = 190.0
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
			Sound.play({"projectile": "shoot", "aoe": "burst", "field": "burst"}.get(skill["kind"], "swing") if skill.get("projectile", "") != "bolt" else "cast")
			var spec: Dictionary = _spec(skill, level)
			if skill["kind"] == "field":
				spec["life"] = Scaling.value(skill["duration"], level)
				spec["every"] = float(skill["every"])
				spec["heal_pct"] = Scaling.value(skill.get("heal_pct"), level)
			if skill.has("dash"):
				spec["from"] = player.global_position.x
			_after(player, delay * HIT_POINT, func() -> void: _strike(player, spec))
		"buff":
			if skill.has("companion"):
				Game.world.call_companion(player, id, _spec(skill, level), float(skill["every"]))
			Game.hero.buffs[id] = {
				"time": Scaling.value(skill["duration"], level), "stats": CharacterData.scaled_stats(skill, level),
			}
			Sound.play("buff")
			Events.stats_changed.emit()
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.1)
		"heal":
			Sound.play("heal")
			var share: float = Scaling.value(skill.get("heal_pct"), level) / 100.0
			player.restore(int(Scaling.value(skill.get("heal"), level) + share * float(Game.stats()["max_hp"])), 0)
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.0)
		"movement":
			Sound.play("dash")
			Game.world.vfx(str(skill["vfx"]), player.center(), tint, player.facing, 1.0)
	if skill.has("dash"):
		player.dash(Scaling.value(skill["dash"], level), float(skill.get("iframes", 0.0)),
			Scaling.value(skill.get("lift"), level))
	return true


static func _spec(skill: Dictionary, level: int) -> Dictionary:
	return {
		"kind": skill.get("kind", "projectile"), "range": Scaling.value(skill.get("range"), level),
		"percent": Scaling.value(skill["damagePercent"], level), "hits": int(Scaling.value(skill.get("hits", 1), level)),
		"targets": int(Scaling.value(skill.get("targets", 1), level)), "projectile": skill.get("projectile", ""),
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
			if spec.has("from"):
				# A dash attack also hits everything it passed through.
				area = area.expand(Vector2(float(spec["from"]), area.position.y))
			Game.world.vfx(str(spec["vfx"]), player.center() + Vector2(player.facing * reach * 0.5, -4), tint, player.facing, reach / 80.0)
			hit_area(player, area, spec)
		"aoe":
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			var middle: Vector2 = player.center() + Vector2(player.facing * float(spec["aoe"].get("ahead", 0)), 0)
			Game.world.vfx(str(spec["vfx"]), middle, tint, 1, size.x / 110.0)
			hit_area(player, Rect2(middle - size * 0.5, size), spec)
		"chain":
			_chain(player, spec, tint)
		"field":
			var extent: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			var ground: Vector2 = player.global_position + Vector2(player.facing * float(spec["aoe"].get("ahead", 0)), 6.0)
			spec["follow_up"] = false
			Game.world.leave_field(player, Rect2(ground - Vector2(extent.x * 0.5, extent.y), extent), spec)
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


## Strikes the closest monster ahead, then leaps to whichever unhit monster is nearest to the last.
static func _chain(player: Player, spec: Dictionary, tint: Color) -> void:
	var hit: Array[Monster] = []
	var from: Vector2 = player.center()
	var reach: float = float(spec["range"])
	for leap: int in int(spec["targets"]):
		var next: Monster = null
		for monster: Monster in Game.world.monsters():
			var offset: Vector2 = monster.center() - from
			var ahead: bool = leap > 0 or (offset.x * player.facing > -10.0 and absf(offset.y) < 90.0)
			if ahead and monster.is_hittable() and not (monster in hit) and offset.length() < reach \
					and (next == null or offset.length() < (next.center() - from).length()):
				next = monster
		if next == null:
			break
		hit.append(next)
		Game.world.arc(from, next.center(), tint)
		Game.world.vfx(str(spec["vfx"]), next.center(), tint, 1, 0.9)
		from = next.center()
		reach = CHAIN_LEAP
		hit_monster(player, next, spec)
	if hit.is_empty():
		Game.world.arc(from, from + Vector2(player.facing * reach * 0.5, 0), tint)


static func hit_monster(player: Player, monster: Monster, spec: Dictionary) -> void:
	var direction: int = 1 if monster.global_position.x >= player.global_position.x else -1
	for i: int in int(spec["hits"]):
		if not monster.is_hittable():
			return
		var result: Dictionary = Formulas.roll_hit(player.combat_stats(), Game.hero.level, monster.def,
			float(spec["percent"]), str(spec["element"]), Game.rng)
		monster.take_hit(result, direction, i)
	# Follow-up strike from Final Attack style passives and buffs.
	if spec.get("follow_up", true) and monster.is_hittable() and Game.rng.randf() * 100.0 < float(Game.stats()["final_attack"]):
		Game.world.vfx("slash", monster.center(), Color("fff2c0"), direction, 0.8)
		monster.take_hit(Formulas.roll_hit(player.combat_stats(), Game.hero.level, monster.def, FINAL_ATTACK_PERCENT,
			"neutral", Game.rng), direction, int(spec["hits"]))
	var status: Dictionary = spec.get("status", {})
	if not status.is_empty() and monster.is_hittable():
		var level: int = int(spec["level"])
		if Game.rng.randf() * 100.0 < Scaling.value(status["chance"], level):
			# "percent" ties damage over time to the hero's attack, so it stays useful at any level.
			var average: float = (float(Game.stats()["dmg_min"]) + float(Game.stats()["dmg_max"])) * 0.5
			var power: float = Scaling.value(status.get("power"), level) + average * Scaling.value(status.get("percent"), level) / 100.0
			monster.inflict(str(status["id"]), float(status["duration"]), power)
