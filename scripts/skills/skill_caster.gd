class_name SkillCaster
extends RefCounted
## Runs basic attacks and data-driven skills for the player.

const FINAL_ATTACK_PERCENT: float = 120.0
const CHAIN_LEAP: float = 190.0
const PARTY_REACH: float = 420.0  # friends this close are healed too
const HIT_POINT: float = 0.42  # fraction of the swing at which damage lands


static func basic_attack(player: Player) -> void:
	var weapon: Dictionary = Game.hero.weapon_type()
	var delay: float = float(Game.stats()["attack_delay"])
	if not player.style.allows({}):
		return
	var look: Dictionary = {}
	var steps: Array = DB.effects.get("weapon:" + str(weapon["id"]), {}).get("combo", [])
	if not steps.is_empty():
		look = steps[player.combo_step(steps.size())]
	player.swing(str(look.get("gesture", weapon["anim"])), delay)
	Sound.play(str(look.get("sound", "swing" if weapon["kind"] == "melee" else ("cast" if weapon.get("magic", false) else "shoot"))))
	var spec: Dictionary = {
		"kind": weapon["kind"], "range": weapon["range"], "percent": 100.0, "hits": 1, "targets": 1,
		"projectile": weapon.get("projectile", ""), "element": "neutral", "tint": "ffffff",
		"vfx": "slash" if weapon["anim"] == "swing" else "hit", "fx": look, "aoe": {}, "skill": {}, "level": 1, "spent": 0,
		"key": "weapon:" + str(weapon["id"]), "step": maxi(0, steps.find(look)),
	}
	player.style.prepare(spec)
	_after(player, delay * HIT_POINT, func() -> void: _strike(player, spec))


## `fresh` is false while the key is held, so failure messages are not repeated every frame.
static func can_cast(player: Player, id: String, fresh: bool = true) -> bool:
	var level: int = Game.hero.skill_level(id)
	if level <= 0 or player.cooldowns.has(id):
		return false
	var skill: Dictionary = DB.skills[id]
	if (not fresh and skill["type"] != "active") or not player.style.allows(skill):
		return false
	if player.status.has("seal"):
		if fresh:
			Game.toast("Your skills are sealed")
		return false
	if Game.hero.mp < int(Scaling.value(skill.get("mpCost"), level)):
		if fresh:
			Game.toast("Not enough MP", Color("8fb8ff"))
		return false
	return true


static func cast(player: Player, id: String, fresh: bool = true) -> bool:
	if not can_cast(player, id, fresh):
		return false
	var level: int = Game.hero.skill_level(id)
	var skill: Dictionary = DB.skills[id]
	Game.hero.mp -= int(Scaling.value(skill.get("mpCost"), level))
	var cooldown: float = Scaling.value(skill.get("cooldown"), level)
	if cooldown > 0.0:
		player.cooldowns[id] = cooldown
	var delay: float = float(Game.stats()["attack_delay"]) * 1.05
	var tint: Color = Color(str(skill["tint"]))
	var look: Dictionary = DB.effects.get(id, {})
	var full: int = player.gauge.most()
	var used: int = player.style.spend() if skill.has("spends") else 0
	if used > 0 and used == full and look.has("charged"):
		Game.world.fx(look["charged"], player.global_position, tint, player.facing, player)
		_share(player, id, 0, "charged")
	player.swing(str(look.get("gesture", skill["anim"])), delay if skill["type"] == "active" else Scaling.value(skill["window"], level) * 2.5 if skill["type"] == "guard" else (0.55 if look.has("gesture") else 0.35))
	if look.has("cast"):
		Game.world.fx(look["cast"], player.global_position, tint, player.facing, player)
		_share(player, id, 0, "cast")
	if look.has("ghosts"):
		Game.world.ghosts(player, tint, int(look["ghosts"]))
	if look.has("darken"):
		Game.world.darken(float(look["darken"]))
	if skill.get("ultimate", false):
		Events.ultimate_cast.emit(id)
	match str(skill["type"]):
		"active":
			Sound.play(str(look["sound"]) if look.has("sound") else {"projectile": "shoot", "aoe": "burst", "field": "burst"}.get(skill["kind"], "swing") if skill.get("projectile", "") != "bolt" else "cast")
			var spec: Dictionary = spec_for(skill, level)
			if skill.has("spends"):
				spec["percent"] = float(spec["percent"]) * (1.0 + used * float(skill["spends"]["percent"]) / 100.0)
				if cooldown > 0.0:
					player.cooldowns[id] = maxf(0.5, cooldown - used * float(skill["spends"].get("cooldown", 0.0)))
			if skill.has("frenzy"):
				player.pack.frenzy = float(skill["frenzy"])
			if skill["kind"] == "field":
				spec["life"] = Scaling.value(skill["duration"], level)
				spec["every"] = float(skill["every"])
				spec["heal_pct"] = Scaling.value(skill.get("heal_pct"), level)
			if skill.has("dash"):
				spec["from"] = player.global_position.x
			spec["spent"] = used
			player.style.prepare(spec)
			_after(player, delay * HIT_POINT, func() -> void: _strike(player, spec))
		"guard":
			Sound.play(str(look.get("sound", "guard")))
			player.guard.raise(id, Scaling.value(skill["window"], level), skill.get("hold", false), spec_for(skill, level))
		"order":
			Sound.play(str(look.get("sound", "wolf")))
			player.pack.change_order()
		"buff":
			Game.hero.buffs[id] = {
				"time": Scaling.value(skill["duration"], level), "stats": CharacterData.scaled_stats(skill, level),
			}
			Sound.play(str(look.get("sound", "buff")))
			Events.stats_changed.emit()
			_bless(player, skill, level)
			if not look.has("cast"):
				Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.1)
		"heal":
			Sound.play(str(look.get("sound", "heal")))
			var share: float = Scaling.value(skill.get("heal_pct"), level) / 100.0
			var healing: int = int(Scaling.value(skill.get("heal"), level) + share * float(Game.stats()["max_hp"]))
			player.restore(healing, 0)
			if Game.world.shared != null:
				Game.world.shared.heal(healing / float(Game.stats()["max_hp"]), Rect2(player.center(), Vector2.ZERO).grow(PARTY_REACH))
			if skill.has("shield_pct"):
				player.style.overheal(int(Scaling.value(skill["shield_pct"], level) / 100.0 * float(Game.stats()["max_hp"])))
				player.status.clear()
			_bless(player, skill, level)
			if not look.has("cast"):
				Game.world.vfx(str(skill["vfx"]), player.center(), tint, 1, 1.0)
		"movement":
			Sound.play(str(look.get("sound", "dash")))
			if not look.has("cast"):
				Game.world.vfx(str(skill["vfx"]), player.center(), tint, player.facing, 1.0)
			if player.style.move(skill, level):
				# The hero has already arrived, so the next strike may follow at once.
				player.attack_lock = minf(player.attack_lock, 0.05)
				return true
			if skill.has("blink"):
				player.attack_lock = minf(player.attack_lock, 0.2)
		_:
			Sound.play(str(look.get("sound", "buff")))
			player.style.act(skill, level)
	if skill.has("dash"):
		player.dash(Scaling.value(skill["dash"], level), float(skill.get("iframes", 0.0)),
			Scaling.value(skill.get("lift"), level))
	return true


## Friends near the hero get their part of a skill that says so.
static func _bless(player: Player, skill: Dictionary, level: int) -> void:
	if skill.has("party") and Game.world.shared != null:
		Game.world.shared.boon(str(skill["id"]), level, Rect2(player.center(), Vector2.ZERO).grow(PARTY_REACH))


## Shows the same effect in the games of friends.
static func _share(player: Player, key: String, step: int, part: String) -> void:
	if Game.world.shared != null:
		Game.world.shared.look(key, step, part, player.global_position, player.facing)


static func spec_for(skill: Dictionary, level: int) -> Dictionary:
	return {
		"kind": skill.get("kind", "projectile"), "range": Scaling.value(skill.get("range"), level),
		"percent": Scaling.value(skill.get("damagePercent"), level), "hits": int(Scaling.value(skill.get("hits", 1), level)),
		"targets": int(Scaling.value(skill.get("targets", 1), level)), "projectile": skill.get("projectile", ""),
		"element": skill.get("element", "neutral"), "tint": skill["tint"], "vfx": skill["vfx"],
		"aoe": skill.get("aoe", {}), "status": skill.get("status", {}), "level": level, "mark": skill.get("mark", {}),
		"fx": DB.effects.get(str(skill["id"]), {}), "skill": skill, "spent": 0, "key": str(skill["id"]),
	}


## The answer to a parried hit: everything close by is struck, and a shot flies back where it came from.
static func counter(player: Player, base: Dictionary, heavy: bool, attacker: Node2D) -> void:
	var spec: Dictionary = base.duplicate()
	var look: Dictionary = spec["fx"]
	var tint: Color = Color(str(spec["tint"]))
	spec["kind"] = "aoe"
	if heavy:
		spec["hits"] = int(spec["hits"]) * (1 if player.guard.holding else 2)
		spec["status"] = {"id": "stun", "chance": 100, "duration": 1.6}
		Game.world.freeze(0.05)
	Game.world.fx(look["answer"], player.global_position, tint, player.facing, player)
	Game.world.shake(6.0 if heavy else 3.0)
	if attacker is Projectile:
		var back: Dictionary = spec.duplicate()
		back["range"] = 420.0
		back["targets"] = 3
		back["fx"] = look["thrown"]
		Game.world.throw_back(player, attacker as Projectile, back)
	var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
	hit_area(player, Rect2(player.center() - size * 0.5, size), spec)


## The tween belongs to the player, so a pending hit disappears with them on quit or map unload.
static func _after(player: Player, delay: float, action: Callable) -> void:
	var tween: Tween = player.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(delay)
	# Raising the guard gives up a swing that has not landed yet.
	var swings: int = player.swings
	tween.tween_callback(func() -> void:
		if not player.is_staggered() and player.swings == swings:
			action.call())


static func _strike(player: Player, spec: Dictionary) -> void:
	var tint: Color = Color(str(spec["tint"]))
	var look: Dictionary = spec.get("fx", {})
	player.style.striking(spec)
	if (spec["skill"] as Dictionary).get("fills", false):
		player.style.fill()
	if look.has("strike"):
		Game.world.fx(look["strike"], player.global_position, tint, player.facing, player)
		if spec.has("key"):
			_share(player, spec["key"], int(spec.get("step", 0)), "strike")
	if look.has("shake"):
		Game.world.shake(float(look["shake"]))
	if look.has("finish"):
		_finish_later(player, look, tint, str(spec.get("key", "")))
	match str(spec["kind"]):
		"melee":
			var reach: float = float(spec["range"])
			var area: Rect2 = Rect2(player.global_position + Vector2(-10.0 if player.facing > 0 else 10.0 - reach, -58), Vector2(reach, 64))
			if spec.has("from"):
				# A dash attack also hits everything it passed through.
				area = area.expand(Vector2(float(spec["from"]), area.position.y))
			if not look.has("strike"):
				Game.world.vfx(str(spec["vfx"]), player.center() + Vector2(player.facing * reach * 0.5, -4), tint, player.facing, reach / 80.0)
			hit_area(player, player.style.reach(area, spec), spec)
		"aoe":
			var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			var middle: Vector2 = player.center() + Vector2(player.facing * float(spec["aoe"].get("ahead", 0)), 0)
			if not look.has("strike"):
				Game.world.vfx(str(spec["vfx"]), middle, tint, 1, size.x / 110.0)
			hit_area(player, player.style.reach(Rect2(middle - size * 0.5, size), spec), spec)
		"chain":
			_chain(player, spec, tint)
		"field":
			var extent: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
			var ground: Vector2 = player.global_position + Vector2(player.facing * float(spec["aoe"].get("ahead", 0)), 6.0)
			spec["follow_up"] = false
			var zone: SkillField = Game.world.leave_field(player, Rect2(ground - Vector2(extent.x * 0.5, extent.y), extent), spec)
			if player.style is LightStyle:
				(player.style as LightStyle).zone = zone
		"projectile":
			Game.world.shoot_from_player(player, spec)
		"pounce":
			player.pack.pounce(spec)
		"howl":
			player.pack.howl(spec)
		_:
			player.style.strike(spec)


## The last beat of a showpiece, `finish_at` seconds after the strike.
static func _finish_later(player: Player, look: Dictionary, tint: Color, key: String = "") -> void:
	var spot: Vector2 = Game.world.ground_below(player.global_position)
	var facing: int = player.facing
	var tween: Tween = player.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(float(look["finish_at"]))
	tween.tween_callback(func() -> void:
		Game.world.fx(look["finish"], spot, tint, facing)
		if Game.world.shared != null and key != "":
			Game.world.shared.look(key, 0, "finish", spot, facing)
		Sound.play(str(look.get("finish_sound", "burst")))
		Game.world.shake(float(look.get("finish_shake", 0.0)))
		Game.world.freeze(float(look.get("freeze", 0.0))))


static func hit_area(player: Player, area: Rect2, spec: Dictionary) -> void:
	player.style.struck(area, spec)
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
		Game.world.arc(from, next.center(), tint, float((spec.get("fx", {}) as Dictionary).get("arc", 1.0)))
		if not (spec.get("fx", {}) as Dictionary).has("impact"):
			Game.world.vfx(str(spec["vfx"]), next.center(), tint, 1, 0.9)
		from = next.center()
		reach = CHAIN_LEAP
		hit_monster(player, next, spec)
	if hit.is_empty():
		Game.world.arc(from, from + Vector2(player.facing * reach * 0.5, 0), tint)


## Total damage is the same whether the hits land at once or `spread` seconds apart.
static func hit_monster(player: Player, monster: Monster, spec: Dictionary) -> void:
	var look: Dictionary = spec.get("fx", {})
	var gap: float = float(look.get("spread", 0.0))
	var direction: int = 1 if monster.global_position.x >= player.global_position.x else -1
	if gap <= 0.0 and not look.has("linger"):
		for i: int in int(spec["hits"]):
			_land(player, monster, spec, direction, i)
		_after_hits(player, monster, spec, direction)
		return
	# The tween belongs to the monster, so nothing is left to do once it is gone.
	var tween: Tween = monster.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(maxf(float(look.get("linger", 0.0)), 0.001))
	for i: int in int(spec["hits"]):
		tween.tween_callback(_land.bind(player, monster, spec, direction, i))
		tween.tween_interval(maxf(gap, 0.001))
	tween.tween_callback(_after_hits.bind(player, monster, spec, direction))


static func _land(player: Player, monster: Monster, spec: Dictionary, direction: int, index: int) -> void:
	if not monster.is_hittable():
		return
	var stats: Dictionary = player.combat_stats()
	player.style.sharpen(stats, spec)
	var result: Dictionary = Formulas.roll_hit(stats, Game.hero.level, monster.def,
		float(spec["percent"]) * player.pack.damage_mult(monster) * player.style.damage_mult(monster, spec), str(spec["element"]), Game.rng)
	var look: Dictionary = spec.get("fx", {})
	if look.has("impact"):
		result["fx"] = look["impact"]
		result["tint"] = spec["tint"]
		result["sound"] = look.get("impact_sound", "hit")
	result["damage"] = roundi(int(result["damage"]) * MonsterBook.damage_mult(Game.hero, monster.id))
	monster.take_hit(result, direction, index)
	if not result["miss"]:
		player.style.landed(monster, spec)
		if not spec.get("built", false):
			spec["built"] = true
			player.gauge.gain(int((spec.get("skill", {}) as Dictionary).get("builds", 0)))


## Follow-up strikes from passives and buffs, then status effects.
static func _after_hits(player: Player, monster: Monster, spec: Dictionary, direction: int) -> void:
	if spec.get("follow_up", true) and monster.is_hittable() and Game.rng.randf() * 100.0 < float(Game.stats()["final_attack"]):
		var result: Dictionary = Formulas.roll_hit(player.combat_stats(), Game.hero.level, monster.def, FINAL_ATTACK_PERCENT,
			"neutral", Game.rng)
		result["fx"] = DB.effects["follow_up"]["impact"]
		result["tint"] = "ff9a7a"
		result["damage"] = roundi(int(result["damage"]) * MonsterBook.damage_mult(Game.hero, monster.id))
		monster.take_hit(result, direction, int(spec["hits"]))
	var mark: Dictionary = spec.get("mark", {})
	if not mark.is_empty() and monster.is_hittable():
		player.pack.set_mark(monster, float(mark["duration"]), Scaling.value(mark["bonus"], int(spec["level"])))
	var status: Dictionary = spec.get("status", {})
	if not status.is_empty() and monster.is_hittable():
		var level: int = int(spec["level"])
		if Game.rng.randf() * 100.0 < Scaling.value(status["chance"], level):
			# "percent" ties damage over time to the hero's attack, so it stays useful at any level.
			var average: float = (float(Game.stats()["dmg_min"]) + float(Game.stats()["dmg_max"])) * 0.5
			var power: float = Scaling.value(status.get("power"), level) + average * Scaling.value(status.get("percent"), level) / 100.0
			monster.inflict(str(status["id"]), float(status["duration"]), power)
