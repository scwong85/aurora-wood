extends Node
## Plays one hero without a player, to measure how strong each job is. tools/balance/run.py starts it with fights as JSON:
## job, level, mode ("group", "still" or "boss"), foes, seed, and optionally seconds, gear, clumsy, party, depth, to, ban.
## group: six monsters that come back. still: a boss-sized target that hits back every three seconds. boss: the real fight.
## Every line is played through its own rules (parry, dive, charge, heat, shatter, light, pack, aim, shadow, backstab).

var ground: float = 640.0
var edges: Vector2 = Vector2(50.0, 2060.0)  # how far to step out of marked ground
const LEFT: float = 380.0
const RIGHT: float = 1760.0
const ENDLESS_HP: int = 2000000000
const POTIONS: Array = [[1, 50, 50], [20, 200, 180], [40, 600, 450], [60, 1800, 1200], [90, 3600, 2200]]
const TICK: float = 1.0 / 60.0

var fight: Dictionary = {}
var world: World = null
var player: Player = null
var hero: CharacterData = null
var foe: Monster = null
var dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _held: String = ""
var _guard_wait: float = 0.0
var _hesitate: float = 0.0
var _potion_wait: float = 0.0
var _distance: float = 60.0
var _used: Dictionary = {}
var _count: Dictionary = {}
var _returns: Array[float] = []


func _ready() -> void:
	Settings.path = "user://balance_settings.json"
	SaveManager.root = "user://balance_saves"
	for key: String in ["auto_hp", "auto_mp"]:
		Settings.values[key] = 0.0
	Settings.values["auto_pickup"] = false
	for text: String in OS.get_cmdline_user_args():
		fight = JSON.parse_string(text)
		await _fight()
	get_tree().quit()


# --- One fight --------------------------------------------------------------------------------------------

func _fight() -> void:
	var mode: String = fight["mode"]
	var number: int = int(fight["seed"])
	dice.seed = number
	seed(number)
	_dress_hero()
	hero.map_id = str(fight.get("map", "antler_crown"))
	Game.rng.seed = number
	Game.begin(hero, -1)
	world = World.new()
	add_child(world)
	player = Game.player
	await get_tree().physics_frame
	for monster: Monster in world.monsters().duplicate():
		monster.free()
	world._slots.clear()
	player.place(Vector2(1000, ground))
	hero.skill_keys.fill("")
	hero.item_keys.fill("")
	hero.full_heal()
	_used = {}
	_held = ""
	_guard_wait = 0.0
	_hesitate = 0.0
	_returns.clear()
	_distance = _best_distance()
	_count = {"kills": 0, "dealt": 0.0, "lost": 0.0, "hits": 0, "hp_potions": 0, "mp_potions": 0, "mp": 0.0, "deaths": 0, "exp": 0.0, "first": 0.0}
	if mode == "group":
		for i: int in 6:
			_spawn_one()
	else:
		_spawn_boss(mode)
	var frames: int = roundi(float(fight.get("seconds", 40)) * 60.0)
	var passed: int = 0
	while passed < frames and (mode != "boss" or foe != null):
		passed += 1
		await _step(mode, passed)
	_print_result(passed / 60.0)
	for action: String in ["move_left", "move_right", "jump", "skill_8"]:
		Input.action_release(action)
	world.free()
	world = null
	foe = null
	await get_tree().physics_frame


func _step(mode: String, frame: int) -> void:
	var hp: int = hero.hp
	var mp: int = hero.mp
	var list: Array = _targets()
	if not player.dead:
		if not (mode == "boss" and _dodge()):
			_walk(list)
			_act(list)
	if mode == "still" and frame % 180 == 90:
		_strike_hero()
	await get_tree().physics_frame
	var most_hp: float = float(Game.stats()["max_hp"])
	var most_mp: float = float(Game.stats()["max_mp"])
	if hero.hp < hp:
		_count["lost"] += (hp - hero.hp) / most_hp
		_count["hits"] += 1
	if hero.mp < mp:
		_count["mp"] += (mp - hero.mp) / most_mp
	_potion_wait -= TICK
	if player.dead:
		_count["deaths"] += 1
		player.dead = false
		player.invulnerable = 2.0
		hero.full_heal()
	elif _potion_wait <= 0.0:
		_drink(most_hp, most_mp)
	for i: int in range(_returns.size() - 1, -1, -1):
		_returns[i] -= TICK
		if _returns[i] <= 0.0:
			_returns.remove_at(i)
			_spawn_one()


## The potion shops sell at this level, at 45% health and 20% mana.
func _drink(most_hp: float, most_mp: float) -> void:
	var best: Array = POTIONS.filter(func(row: Array) -> bool: return hero.level >= int(row[0]))[-1]
	if hero.hp < most_hp * 0.45:
		player.restore(int(best[1]), 0, false)
		_count["hp_potions"] += 1
		_potion_wait = 0.8
	elif hero.mp < most_mp * 0.2:
		player.restore(0, int(best[2]), false)
		_count["mp_potions"] += 1
		_potion_wait = 0.8


func _dress_hero() -> void:
	hero = CharacterData.create("Bot", "relaxed")
	TestBench.rebuild(hero, fight["job"], int(fight["level"]), false, false)
	hero.auto_assign()
	_learn_main_attacks()
	TestBench.spend_skill_points(hero)
	TestBench.dress(hero)
	for id: String in str(fight.get("ban", "")).split(",", false):
		hero.skills.erase(id)
	var gear: String = str(fight.get("gear", "shop"))
	if gear.begins_with("class"):
		var left: int = int(gear.trim_prefix("class"))
		for id: String in DB.sets[hero.class_set()]["pieces"]:
			if left > 0:
				hero.equipment[str(DB.item(id)["slot"])] = ItemFactory.create(id)
				left -= 1
	elif gear == "crown":
		for id: String in DB.sets["dawncrown"]["pieces"]:
			if hero.equip_problem(id) == "":
				hero.equipment[str(DB.item(id)["slot"])] = ItemFactory.create(id)


## Points go to the main attack of each job first, as most players do. The rest is spread evenly.
func _learn_main_attacks() -> void:
	for job: String in hero.class_chain():
		var main: String = ""
		for skill: Dictionary in DB.skills_for(job):
			var id: String = skill["id"]
			if skill["type"] == "active" and Scaling.value(skill.get("cooldown"), 1) <= 0.0 and not skill.has("requires"):
				main = id
		while main != "" and hero.learn(main):
			pass


func _strength(id: String) -> Dictionary:
	if fight.has("depth"):
		var run: DungeonRun = DungeonRun.create("endless", hero.level, int(fight["depth"]), 1, int(fight.get("party", 1)))
		run.omens.clear()
		return run.scaled(id)
	var def: Dictionary = DB.monsters[id] if not fight.has("to") else DungeonRun.at_level(id, int(fight["to"]))
	def = def.duplicate(true)
	if def.has("boss"):
		def["hp"] = roundi(float(def["hp"]) * (1.0 + 0.7 * (int(fight.get("party", 1)) - 1)))
	return def


func _spawn(id: String, x: float) -> Monster:
	var monster: Monster = world.spawn_monster(id, Vector2(x, ground))
	monster.def = _strength(id)
	# Elements are left out, so that no line is lucky with the monsters picked here.
	monster.def["weak"] = []
	monster.def["resist"] = []
	monster.hp = int(monster.def["hp"])
	monster.span = Vector2(LEFT, RIGHT)
	return monster


func _spawn_one() -> void:
	var ids: PackedStringArray = str(fight["foes"]).split(",")
	var x: float = dice.randf_range(LEFT + 40.0, RIGHT - 60.0)
	if absf(x - player.global_position.x) < 200.0:
		x += 300.0 if x > player.global_position.x else -300.0
	var monster: Monster = _spawn(ids[dice.randi() % ids.size()], clampf(x, LEFT + 10.0, RIGHT - 20.0))
	monster.died.connect(func(_m: Monster) -> void:
		_count["kills"] += 1
		_count["dealt"] += float(monster.def["hp"])
		_count["exp"] += float(monster.def["exp"])
		_returns.append(2.5))


func _spawn_boss(mode: String) -> void:
	var id: String = str(fight["foes"])
	if mode == "boss":
		foe = _spawn(id, 1000.0)
		if hero.map_id == "antler_crown":
			foe.span = Vector2(40.0, 2070.0)
		var health: float = float(foe.def["hp"])
		_count["foe_hp"] = health
		foe.died.connect(func(_m: Monster) -> void:
			_count["dealt"] = health
			foe = null)
		player.place(Vector2(760, ground))
		return
	foe = _spawn("clay_golem", 1130.0)
	var def: Dictionary = _strength(id)
	def.merge({"behavior": "chase", "speed": 0, "aggro": 9999, "size": [90, 150], "weak": [], "resist": []}, true)
	for key: String in ["summon", "altitude", "move"]:
		def.erase(key)
	foe.moves = null
	foe.def = def
	foe.hp = ENDLESS_HP


## The still target strikes every three seconds. Half of it is dodged, or most of it is parried.
func _strike_hero() -> void:
	if hero.skill_level("parry") > 0 and dice.randf() < 0.65 - float(fight.get("clumsy", 0.0)) * 0.6 and _ready_to("parry"):
		player.attack_lock = 0.0
		player.guard.drop()
		_go("parry", 1 if foe.position.x > player.position.x else -1)
	if player.guard.is_up() or dice.randf() < 0.5:
		player.hurt(foe.def, float(foe.def["attack"]), foe.global_position.x)


func _print_result(seconds: float) -> void:
	var minutes: float = seconds / 60.0
	var dealt: float = _count["dealt"]
	for monster: Monster in _targets().filter(func(m: Monster) -> bool: return foe == null or m == foe):
		dealt += (float(monster.def["hp"]) if monster.hp < ENDLESS_HP / 2.0 else float(ENDLESS_HP)) - monster.hp
	var result: Dictionary = fight.duplicate()
	result.merge({"time": seconds, "won": fight["mode"] == "boss" and foe == null, "kpm": _count["kills"] / minutes, "exp": _count["exp"] / minutes,
		"dps": dealt / seconds, "lost": _count["lost"] / minutes, "hits": _count["hits"] / minutes, "hp_potions": _count["hp_potions"] / minutes,
		"foe_hp": _count.get("foe_hp", 0.0), "mp_potions": _count["mp_potions"] / minutes, "mp": _count["mp"] / minutes, "deaths": _count["deaths"],
		"max_hp": Game.stats()["max_hp"], "hit": _average_hit(), "used": _used}, true)
	print("RESULT " + JSON.stringify(result))


# --- What the hero sees -----------------------------------------------------------------------------------

func _level(id: String) -> int:
	return hero.skill_level(id)


func _value(id: String, key: String) -> float:
	return Scaling.value(DB.skills[id].get(key), _level(id))


func _hits(id: String) -> float:
	return Scaling.value(DB.skills[id].get("hits", 1), _level(id))


func _targets() -> Array:
	return world.monsters().filter(func(m: Monster) -> bool: return m.is_hittable())


func _average_hit() -> float:
	var stats: Dictionary = player.combat_stats()
	return (float(stats["dmg_min"]) + float(stats["dmg_max"])) * 0.5 * (1.0 + minf(float(stats["crit_rate"]), 100.0) / 100.0 * float(stats["crit_damage"]) / 100.0)


func _style() -> String:
	return str(hero.class_def().get("style", ""))


## Where the main attack still reaches well.
func _best_distance() -> float:
	var reach: float = 60.0
	for id: String in hero.skills:
		var skill: Dictionary = DB.skills[id]
		if skill["type"] == "active" and _value(id, "cooldown") <= 0.0:
			reach = maxf(reach, float(skill["aoe"]["w"]) * 0.4 + float(skill["aoe"].get("ahead", 0)) if skill["kind"] == "aoe" else _value(id, "range"))
	return 60.0 if _style() in ["ghost", "wind"] else minf(reach * 0.72, 300.0)


## Whom a skill would hit now.
func _reached(skill: Dictionary, way: int, list: Array) -> Array:
	var id: String = skill["id"]
	var from: Vector2 = player.center()
	var reach: float = _value(id, "range")
	var most: int = int(Scaling.value(skill.get("targets", 1), _level(id)))
	var found: Array = []
	var kind: String = str(skill.get("kind", ""))
	if skill.has("slash"):
		# Windhover: a dash as far as it looks for enemies, or a slash that flies.
		var open: bool = (player.style as WindStyle).open
		reach = WindStyle.REACH if not open else float(skill["slash"]["range"]) * (1.0 if player.gauge.value > 0 else 0.6)
		most = most if not open or player.gauge.value > 0 else 2
		kind = "projectile"
	if kind == "arrowfall" and (player.style as FeatherStyle).formation == Quiver.SPEAR:
		most = 3
	match "projectile" if kind in ["gale", "storm"] else "aoe" if kind in ["updraft", "arrowfall"] else "howl" if kind == "release" else kind:
		"melee":
			var rect: Rect2 = Rect2(player.global_position + Vector2(-10.0 if way > 0 else 10.0 - reach, -58), Vector2(reach, 64))
			if skill.has("dash"):
				rect = rect.expand(rect.position + Vector2(way * (_value(id, "dash") + reach), 0))
			rect = player.style.reach(rect, {})
			found = list.filter(func(m: Monster) -> bool: return rect.intersects(m.hurt_rect()))
		"aoe", "field", "dive", "vent":
			var size: Vector2 = Vector2(float(skill["aoe"]["w"]), float(skill["aoe"]["h"]))
			var middle: Vector2 = from + Vector2(way * float(skill["aoe"].get("ahead", 0)), 0)
			if skill["kind"] == "dive":
				middle.y = ground - size.y * 0.5
			var rect: Rect2 = Rect2(middle - size * 0.5, size)
			if kind == "aoe":
				rect = player.style.reach(rect, {})
			found = list.filter(func(m: Monster) -> bool: return rect.intersects(m.hurt_rect()))
		"projectile":
			found = list.filter(func(m: Monster) -> bool:
				var offset: Vector2 = m.center() - from
				return offset.x * way > 0.0 and absf(offset.x) < reach and absf(offset.y) < 30.0 + m.size().y * 0.5)
		"chain":
			found = _chain(from, way, reach, most, list)
		"detonate":
			found = list.filter(func(m: Monster) -> bool: return m.status.has("burn") and m.center().distance_to(from) < reach)
		"howl", "dance":
			found = list.filter(func(m: Monster) -> bool: return m.center().distance_to(from) < maxf(reach, 200.0))
		"pounce":
			var ahead: Array = list.filter(func(m: Monster) -> bool: return (m.center().x - from.x) * way > -20.0 and m.center().distance_to(from) < reach)
			if not ahead.is_empty():
				var prey: Monster = _nearest(ahead)
				found = list.filter(func(m: Monster) -> bool: return absf(m.center().x - prey.center().x) < float(skill["aoe"]["w"]) * 0.5 + m.size().x * 0.5)
		"pillars":
			found = list.filter(func(m: Monster) -> bool: return (m.center().x - from.x) * way > 0.0 and absf(m.center().x - from.x) < 84.0 + int(skill["pillars"]) * 88.0)
	found.sort_custom(func(a: Monster, b: Monster) -> bool: return absf(a.center().x - from.x) < absf(b.center().x - from.x))
	return found.slice(0, most)


func _chain(from: Vector2, way: int, reach: float, most: int, list: Array) -> Array:
	var found: Array = []
	var left: Array = list.filter(func(m: Monster) -> bool: return (m.center().x - from.x) * way > -10.0 and absf(m.center().y - from.y) < 90.0)
	while found.size() < most:
		var next: Monster = null
		for monster: Monster in left:
			if monster.center().distance_to(from) < reach and (next == null or monster.center().distance_to(from) < next.center().distance_to(from)):
				next = monster
		if next == null:
			break
		found.append(next)
		from = next.center()
		reach = SkillCaster.CHAIN_LEAP
		left = list.filter(func(m: Monster) -> bool: return not (m in found))
	return found


func _nearest(list: Array) -> Monster:
	var best: Monster = null
	for monster: Monster in list:
		if best == null or monster.center().distance_to(player.center()) < best.center().distance_to(player.center()):
			best = monster
	return best


## Damage a skill would do now, by its own rules.
func _worth(id: String, way: int, list: Array, hit: float) -> float:
	var skill: Dictionary = DB.skills[id]
	var kind: String = str(skill.get("kind", ""))
	var reached: Array = _reached(skill, way, list)
	if reached.is_empty():
		return 0.0
	var percent: float = _value(id, "damagePercent") * _hits(id) / 100.0
	var held: float = player.gauge.value
	var most: float = player.gauge.most()
	var power: float = 1.0
	if skill.has("spends"):
		if held < most * 0.75:
			return 0.0
		power += held * float(skill["spends"]["percent"]) / 100.0
	match kind:
		"dive":
			var rise: float = float(skill["hop"]) if player.is_on_floor() else maxf(0.0, -player.velocity.y)
			power += minf((ground - player.global_position.y + rise * rise / 3600.0) / SkyStyle.PIP, most) * SkyStyle.PER_PIP
		"field":
			power *= _value(id, "duration") / float(skill["every"]) * 0.7
		"dance":
			power *= 6.0 / reached.size()
		"storm":
			power *= 3.0
		"release":
			# Arrows are kept for the wings when those are almost ready, and wings are used up first.
			var feathers: FeatherStyle = player.style as FeatherStyle
			var soon: bool = _level("ascend") > 0 and float(player.cooldowns.get("ascend", 0.0)) < 5.0
			if held < most if not feathers.winged else held > 2.0:
				return 0.0
			if soon and not feathers.winged:
				return 0.0
			power *= held * (1.0 if feathers.formation == Quiver.SPEAR else 1.0 / reached.size())
		"arrowfall":
			power *= (1.0 + held * float(skill["per_arrow"]) / 100.0) * (1.45 if (player.style as FeatherStyle).formation == Quiver.SPEAR else 1.0)
		"gale":
			power *= 3.0 if absf(_nearest(reached).center().x - player.center().x) < 90.0 else 1.5
	power *= 1.0 + float(skill.get("returns", 0.0))
	if skill.has("slash") and (player.style as WindStyle).open:
		power *= float(skill["slash"]["percent"]) / 100.0 if player.gauge.value > 0 else 0.8
	power *= 1.0 + float(skill.get("echo", 0.0)) / 100.0
	var total: float = 0.0
	for monster: Monster in reached:
		var damage: float = hit * percent * power
		if _style() == "frost":
			if skill.get("element", "") == "lightning" and monster.status.has("frozen"):
				damage *= FrostStyle.SHATTER * (1.0 + float(Game.stats()["shatter_power"]) / 100.0)
			elif skill.has("chill") and not monster.status.has("frozen"):
				damage += hit * minf(int(skill["chill"]) * _hits(id) / 5.0, 1.0) * 5.0
		if kind == "detonate":
			damage *= 1.0 + 0.12 * float(monster.status.active["burn"]["time"])
		var status: Dictionary = skill.get("status", {})
		if status.has("percent") and not monster.status.has("burn"):
			damage += hit * Scaling.value(status["percent"], _level(id)) / 100.0 * float(status["duration"]) * minf(Scaling.value(status["chance"], _level(id)), 100.0) / 100.0
		if skill.has("mark") and player.pack.marked() == null and monster.hp > hit * 25.0:
			damage += hit * 6.0
		total += _charged(skill, damage, monster.hp) if skill.has("charge") else minf(damage, monster.hp)
	if skill.get("ultimate", false) and total < hit * percent * (0.4 if fight["mode"] != "group" else 1.2):
		return 0.0
	return total


## A charge is worth its time only as far as the target needs it.
func _charged(skill: Dictionary, damage: float, health: float) -> float:
	var swing: float = float(Game.stats()["attack_delay"])
	var best: float = minf(damage, health)
	for step: int in player.gauge.most():
		best = maxf(best, minf(damage * (1.0 + (step + 1) * float(skill["charge"]) / 100.0), health) * swing / (swing + EarthStyle.STAGES[step]))
	return best


# --- What the hero does -----------------------------------------------------------------------------------

func _ready_to(id: String) -> bool:
	return _level(id) > 0 and SkillCaster.can_cast(player, id, DB.skills[id]["type"] != "active")


func _go(id: String, way: int) -> bool:
	player.facing = way
	if not SkillCaster.cast(player, id, true):
		return false
	_used[id] = int(_used.get(id, 0)) + 1
	return true


func _act(list: Array) -> void:
	if player.style.busy():
		if _held != "" and (player.gauge.value >= player.gauge.most() or _enough(list)):
			_let_go()
		return
	_let_go()
	_guard_wait -= TICK
	if _level("parry") > 0 and fight["mode"] != "still" and not player.guard.is_up() and player.can_act() and _guard_wait <= 0.0 and _threatened():
		_guard_wait = 0.2
		if dice.randf() < 0.6 - float(fight.get("clumsy", 0.0)) * 0.6:
			for id: String in ["parry", "steel_mirror"]:
				if _ready_to(id) and _go(id, player.facing):
					return
	if player.attack_lock > 0.0 or not player.can_act():
		_hesitate = dice.randf() * float(fight.get("clumsy", 0.0))
		return
	_hesitate -= TICK
	if _hesitate > 0.0:
		return
	for id: String in hero.skills:
		if DB.skills[id]["type"] == "buff" and id != "dash_guard" and not hero.buffs.has(id) and _ready_to(id) and _go(id, player.facing):
			return
	if list.is_empty() or _prepare(list):
		return
	_attack(list)


## True if the charge so far fells whoever stands there.
func _enough(list: Array) -> bool:
	var skill: Dictionary = DB.skills[_held]
	var reached: Array = _reached(skill, player.facing, list)
	var damage: float = _average_hit() * 0.8 * _value(_held, "damagePercent") * _hits(_held) / 100.0 * (1.0 + player.gauge.value * float(skill["charge"]) / 100.0)
	return not reached.is_empty() and reached.all(func(m: Monster) -> bool: return m.hp < damage)


func _let_go() -> void:
	if _held != "":
		Input.action_release("skill_8")
		_held = ""


## Moves that set up the next strike, line by line.
func _prepare(list: Array) -> bool:
	var near: Monster = _nearest(list)
	var gap: float = absf(near.center().x - player.center().x)
	var way: int = 1 if near.center().x > player.center().x else -1
	if hero.hp < float(Game.stats()["max_hp"]) * 0.6:
		for id: String in ["aegis_of_dawn", "mend"]:
			if _ready_to(id) and _go(id, player.facing):
				return true
	match _style():
		"sky":
			if player.is_on_floor() and gap < 170.0:
				for id: String in ["call_wyvern", "vault"]:
					if _ready_to(id) and _go(id, way):
						return true
		"moon":
			var moon: MoonStyle = player.style as MoonStyle
			if gap < 330.0 and not moon.has_shadow() and _ready_to("shadow_twin") and _go("shadow_twin", player.facing):
				return true
			if _level("crossing_blades") > 0 and moon.has_shadow() and _ready_to("shadow_twin"):
				var between: Callable = func(m: Monster) -> bool: return (m.center().x - player.center().x) * (m.center().x - moon.shadow.position.x) < 0.0
				if list.any(between) and _go("shadow_twin", player.facing):
					return true
		"ghost":
			var ghost: GhostStyle = player.style as GhostStyle
			if gap < 230.0 and gap > 10.0 and not ghost.behind(near) and _ready_to("slip_through") and _go("slip_through", way):
				return true
			if gap < 150.0 and not ghost.hidden() and player.gauge.value >= player.gauge.most() - 1 and _ready_to("vanish") and _go("vanish", way):
				return true
		"wind":
			# Dash until the Wind is full, then turn and send it all back.
			if _ready_to("windmate") and _go("windmate", way):
				return true
			var open: bool = (player.style as WindStyle).open
			if (player.gauge.value == 0 if open else player.gauge.value == player.gauge.most()) and _ready_to("turn_the_wind") and _go("turn_the_wind", way):
				return true
		"feather":
			var feathers: FeatherStyle = player.style as FeatherStyle
			if hero.hp < float(Game.stats()["max_hp"]) * 0.7 and _ready_to("guardian_quill") and player.gauge.value > 3 and _go("guardian_quill", way):
				return true
			if not feathers.winged and player.gauge.value == player.gauge.most() and _ready_to("ascend") and _go("ascend", way):
				return true
			# The Spear for one enemy, the Fan for more. With four wings the two go together.
			var form: int = Quiver.FAN if list.filter(func(m: Monster) -> bool: return m.center().distance_to(player.center()) < 480.0).size() > 2 else Quiver.SPEAR
			if not feathers.holds(form) and player.gauge.value > 0 and _ready_to("formation") and _go("formation", way):
				return true
		"aim":
			if player.gauge.value == 0 and _ready_to("recoil_roll") and _go("recoil_roll", way if gap > 200.0 else -way):
				return true
		"heat":
			if hero.hp < float(Game.stats()["max_hp"]) * 0.65 and player.gauge.value >= player.gauge.most() - 1 and _ready_to("vent") and _go("vent", way):
				return true
			if gap < 60.0 and _ready_to("flash_step") and _go("flash_step", way):
				return true
		"light":
			if gap < 200.0 and not (player.style as LightStyle).on_ground():
				for id: String in ["hallowed_ground", "sanctuary"]:
					if _ready_to(id) and _go(id, way):
						return true
	return false


func _attack(list: Array) -> void:
	var near: Monster = _nearest(list)
	var way: int = 1 if near.center().x > player.center().x else -1
	var hit: float = _average_hit()
	var best: String = ""
	var most: float = 0.0
	var turn: int = way
	var main: float = 0.0
	for id: String in hero.skills:
		var skill: Dictionary = DB.skills[id]
		if skill["type"] != "active":
			continue
		if _value(id, "cooldown") <= 0.0:
			main = maxf(main, _value(id, "damagePercent") * _hits(id) / 100.0)
		if not _ready_to(id):
			continue
		for side: int in [way, -way]:
			var worth: float = _worth(id, side, list, hit) * (1.0 if side == way else 0.95)
			if worth > most:
				most = worth
				best = id
				turn = side
	if best == "":
		return
	# Better walk up than poke from afar with an old weak skill.
	if most < 0.75 * minf(main * hit, near.hp) and absf(near.center().x - player.center().x) > 60.0 and not DB.skills[best].has("spends") and _value(best, "cooldown") <= 3.0:
		return
	if DB.skills[best].has("charge"):
		player.facing = turn
		hero.skill_keys[7] = best
		Input.action_press("skill_8")
		_held = best
		_used[best] = int(_used.get(best, 0)) + 1
	else:
		_go(best, turn)


func _threatened() -> bool:
	for monster: Monster in _targets():
		var gap: Vector2 = (monster.global_position - player.global_position).abs()
		if monster.is_dangerous() and gap.x < monster.size().x * 0.4 + 26.0 + (90.0 if monster.state == Monster.State.CHARGE else 0.0) and gap.y < 90.0:
			return true
	for node: Node in world._fx.get_children():
		if node is EnemyShot and (node as EnemyShot).global_position.distance_to(player.center()) < 70.0:
			return true
		if node is Hazard and (node as Hazard).area.grow(10.0).intersects(player.hurt_rect()) and absf((node as Hazard)._time - (node as Hazard).delay) < 0.12:
			return true
	return false


func _walk(list: Array) -> void:
	var want: int = 0
	if not list.is_empty() and player.can_act():
		var near: Monster = _nearest(list)
		var gap: float = near.center().x - player.center().x
		if absf(gap) > _distance:
			want = 1 if gap > 0.0 else -1
		elif hero.class_def().get("mobile", false) and absf(gap) < 150.0 and player.attack_lock > 0.0:
			want = -1 if gap > 0.0 else 1
	_move(want)


func _move(want: int) -> void:
	for row: Array in [["move_right", 1], ["move_left", -1]]:
		if want == row[1]:
			Input.action_press(row[0])
		else:
			Input.action_release(row[0])


## Steps out of marked ground and jumps waves, like somebody who watches the floor but is not perfect. True while busy with it.
func _dodge() -> bool:
	Input.action_release("jump")
	if _style() == "sky" and not player.is_on_floor() or player.style.busy():
		return false
	var bad: Array[Vector2] = []
	var here: float = player.global_position.x
	for node: Node in world._fx.get_children():
		var hazard: Hazard = node as Hazard
		if hazard == null:
			continue
		var left: float = hazard.delay - hazard._time
		if hazard.shape == "wave":
			var front: float = hazard._x + hazard.area.size.x * 0.5
			if left <= 0.0 and absf(front - here) < 75.0 and (here - front) * hazard.direction > -20.0 and player.is_on_floor() and player.attack_lock <= 0.0:
				Input.action_press("jump")
		elif left < 0.75 and left > -0.7:
			bad.append(Vector2(hazard.area.position.x - 14.0, hazard.area.end.x + 14.0))
	var clear: Callable = func(x: float) -> bool: return x > edges.x and x < edges.y and not bad.any(func(b: Vector2) -> bool: return x > b.x and x < b.y)
	if clear.call(here):
		return false
	for step: int in range(1, 24):
		for side: int in [1, -1]:
			if clear.call(here + side * step * 10.0):
				_let_go()
				_move(side)
				return true
	return false
