extends GutTest
## Lints the shipped JSON: every reference resolves, every map is completable,
## and the difficulty curve stays inside sane bounds.


func test_mvp_content_budget() -> void:
	assert_gte(DB.maps.size(), 12)
	assert_gte(DB.quests.size(), 10)
	var gear: int = DB.items.values().filter(func(d: Dictionary) -> bool: return d["tab"] == "equip").size()
	var scrolls: int = DB.items.values().filter(func(d: Dictionary) -> bool: return d.has("scroll")).size()
	assert_gte(gear, 40)
	assert_eq(scrolls, 10)
	for class_id: String in ["vanguard", "spellweaver", "ranger", "shade"]:
		assert_between(DB.skills_for(class_id).size(), 5, 6, class_id)


func test_item_references() -> void:
	for id: String in DB.monsters:
		assert_true(DB.drops.has(id), id + " has drops")
	for table: String in DB.drops:
		assert_true(DB.monsters.has(table), table)
		for entry: Dictionary in DB.drops[table]["items"]:
			assert_true(DB.items.has(entry["id"]), "%s drops %s" % [table, entry["id"]])
		for pool: Array in DB.drops[table].get("pools", []):
			for id: String in pool:
				assert_true(DB.items.has(id), id)
	for shop: String in DB.shops:
		for id: String in DB.shops[shop]:
			assert_gt(int(DB.item(id).get("price", 0)), 0, "%s sells %s" % [shop, id])
	for id: String in DB.items:
		var item: Dictionary = DB.items[id]
		if item.has("weapon_type"):
			assert_true(DB.weapon_types.has(item["weapon_type"]), id)
		for class_id: String in item.get("classes", []):
			assert_true(DB.classes.has(class_id), id)


func test_skill_definitions() -> void:
	for id: String in DB.skills:
		var skill: Dictionary = DB.skills[id]
		assert_true(DB.classes.has(skill["class"]), id)
		if skill.has("requires"):
			assert_true(DB.skills.has(skill["requires"]["skill"]), id)
		if skill.has("status"):
			assert_true(DB.statuses.has(skill["status"]["id"]), id)
		for level: int in [1, int(skill["maxLevel"])]:
			if skill["type"] == "active":
				assert_gt(Scaling.value(skill["damagePercent"], level), 0.0, id)
		for key: String in ["mpCost", "damagePercent"]:
			if skill.get(key) is Array:
				assert_eq((skill[key] as Array).size(), int(skill["maxLevel"]), "%s %s" % [id, key])


func test_quests_and_npcs() -> void:
	var placed: Array = []
	for map: Dictionary in DB.maps.values():
		for npc: Dictionary in map["npcs"]:
			placed.append(npc["id"])
	for id: String in DB.npcs:
		assert_true(id in placed, id + " stands on a map")
		if DB.npcs[id].has("shop"):
			assert_true(DB.shops.has(DB.npcs[id]["shop"]), id)
	for id: String in DB.quests:
		var quest: Dictionary = DB.quests[id]
		assert_true(quest["giver"] in placed and quest["turn_in"] in placed, id)
		for before: String in quest["after"]:
			assert_true(DB.quests.has(before), id)
		for reward: Dictionary in quest["rewards"]["items"]:
			assert_true(DB.items.has(reward["id"]), id)
		for goal: Dictionary in quest["objectives"]:
			var tables: Dictionary = {"kill": DB.monsters, "collect": DB.items, "visit": DB.maps, "talk": DB.npcs}
			assert_true(tables[goal["type"]].has(goal["target"]), id)
			if goal["type"] == "kill":
				assert_true(_spawns_somewhere(goal["target"]), "%s can be met for %s" % [goal["target"], id])
			elif goal["type"] == "collect":
				var sources: Array = DB.drops.keys().filter(func(monster: String) -> bool:
					return _spawns_somewhere(monster) and (DB.drops[monster]["items"] as Array).any(
						func(entry: Dictionary) -> bool: return entry["id"] == goal["target"]))
				assert_gt(sources.size(), 0, "%s can be found for %s" % [goal["target"], id])


func _spawns_somewhere(monster: String) -> bool:
	for map: Dictionary in DB.maps.values():
		for spawn: Dictionary in map["spawns"]:
			if spawn["monster"] == monster:
				return true
	return false


## Flood fill over standable cells using conservative jump limits.
func _reachable(map: MapData, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var next: Array[Vector2i] = []
		for dx: int in range(-3, 4):
			for dy: int in range(-2, map.height):
				var reach: int = [2, 3, 3][dy + 2] if dy <= 0 else 3
				if absi(dx) <= reach:
					next.append(cell + Vector2i(dx, dy))
		for rope: Array in map.def["ropes"]:
			var x: int = int(rope[0])
			if absi(cell.x - x) <= 1 and cell.y >= int(rope[1]) and cell.y <= int(rope[2]) + 1:
				for y: int in range(int(rope[1]), int(rope[2]) + 1):
					for dx: int in range(-1, 2):
						next.append(Vector2i(x + dx, y))
		for target: Vector2i in next:
			if not seen.has(target) and map.is_surface(target):
				seen[target] = true
				queue.append(target)
	return seen


func test_every_map_is_completable() -> void:
	for id: String in DB.maps:
		if DB.maps[id].has("course"):
			continue  # test_course.gd runs the whole way
		var map: MapData = MapData.new(DB.maps[id])
		var start: Vector2i = Vector2i(int(map.def["start"][0]), int(map.def["start"][1]))
		assert_true(map.is_surface(start), id + " start stands on ground")
		var seen: Dictionary = _reachable(map, start)
		for kind: String in ["portals", "spawns", "npcs", "props"]:
			for thing: Dictionary in map.def[kind]:
				var cell: Vector2i = Vector2i(int(thing["x"]), int(thing["y"]))
				assert_true(seen.has(cell), "%s: %s %s at %s is reachable" % [id, kind, thing.get("id", thing.get("monster", "")), cell])
		for spawn: Dictionary in map.def["spawns"]:
			assert_true(DB.monsters.has(spawn["monster"]), id)
	for id: String in DB.maps:
		for portal: Dictionary in DB.maps[id]["portals"]:
			var back: Array = DB.maps[portal["map"]]["portals"].filter(
				func(p: Dictionary) -> bool: return p["id"] == portal["portal"])
			assert_eq(back.size(), 1, "%s -> %s" % [id, portal["map"]])
			assert_eq(back[0]["map"], id, "portals are two-way")


## A plausibly geared hero per level should need a few hits per kill and survive several.
func test_balance_curve() -> void:
	var weapons: Dictionary = {
		"vanguard": {10: "iron_sword", 15: "orchard_axe", 20: "steel_greatsword", 25: "crystal_blade"},
		"spellweaver": {10: "willow_wand", 15: "reed_staff", 20: "ember_staff", 25: "crystal_wand"},
		"ranger": {10: "hunting_bow", 15: "reed_bow", 20: "oak_crossbow", 25: "crystal_bow"},
		"shade": {10: "iron_claw", 15: "bronze_dagger", 20: "dusk_claw", 25: "crystal_dagger"},
	}
	for class_id: String in weapons:
		for monster_id: String in ["honey_wasp", "coal_mite", "clay_golem", "lantern_wisp", "reed_wraith"]:
			_check_fight(class_id, class_id, weapons[class_id], monster_id)


func test_second_job_balance_curve() -> void:
	for branch: String in _branches():
		var kind: String = str(DB.classes[branch]["starter"]).trim_prefix("fen_")
		var weapons: Dictionary = {30: "fen_" + kind, 40: "frost_" + kind, 50: "aurora_" + kind}
		for monster_id: String in ["bog_toad", "mire_snapper", "gloom_moth", "mire_shaman", "frost_hare", "glacier_owl", "drift_yeti", "rime_sentinel"]:
			_check_fight(DB.classes[branch]["from"], branch, weapons, monster_id)


func test_third_job_balance_curve() -> void:
	for branch: String in _jobs(3):
		var second: String = DB.classes[branch]["from"]
		var kind: String = str(DB.classes[branch]["starter"]).trim_prefix("sunweave_")
		var weapons: Dictionary = {60: "sunweave_" + kind, 70: "stormglass_" + kind, 80: "starforged_" + kind}
		for monster_id: String in ["dune_skitter", "dust_djinn", "cinder_imp", "cloud_ram", "kite_spirit", "storm_cogling", "rune_tablet", "hollow_armor", "star_gargoyle"]:
			_check_fight(DB.classes[second]["from"], branch, weapons, monster_id)


## Third jobs: one per second job, one signature skill, more to learn than points to spend.
func test_third_jobs() -> void:
	assert_eq(_jobs(3).size(), 10)
	var seconds: Dictionary = {}
	for job: String in _jobs(3):
		seconds[DB.classes[job]["from"]] = true
		var kind: String = str(DB.classes[job]["starter"]).trim_prefix("sunweave_")
		assert_eq(str(DB.classes[DB.classes[job]["from"]]["starter"]), "fen_" + kind, job)
		for tier: String in ["sunweave", "stormglass", "starforged", "sunback", "tempest", "astral"]:
			assert_eq(DB.item("%s_%s" % [tier, kind]).get("weapon_type", ""), kind, tier + " " + kind)
		var points: int = 0
		var signatures: int = 0
		assert_eq(DB.skills_for(job).size(), 6, job)
		for skill: Dictionary in DB.skills_for(job):
			points += int(skill["maxLevel"])
			signatures += int(int(skill["maxLevel"]) == 30)
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.png" % skill["icon"]), skill["id"])
		assert_gt(points, 91, job)
		assert_eq(signatures, 1, job)
	assert_eq(seconds.size(), 10, "every second job leads somewhere")


## Level 100 should take 20 to 40 hours of play. About two thirds of that is fighting, at some 25 kills a minute.
func test_time_to_level_100() -> void:
	var hero: CharacterData = CharacterData.create("Pace", "relaxed")
	var hours: float = 0.0
	var marks: Dictionary = {}
	for level: int in range(1, 100):
		hero.level = level
		var best: float = 0.0
		for id: String in DB.monsters:
			var monster: Dictionary = DB.monsters[id]
			if not monster.has("boss") and int(monster["level"]) <= level + 2 and int(monster["level"]) >= level - 8:
				best = maxf(best, float(monster["exp"]))
		var need: float = hero.exp_needed()
		for id: String in DB.quests:
			if int(DB.quests[id].get("level", 1)) == level:
				need -= float(DB.quests[id]["rewards"].get("exp", 0))
		hours += maxf(need, 0.0) / best / 25.0 / 60.0
		marks[level + 1] = hours
		if (level + 1) % 10 == 0:
			gut.p("level %d after %.1f hours of fighting" % [level + 1, hours])
	assert_lt(marks[30], 3.0, "the start stays quick")
	assert_between(hours, 10.0, 26.0)
	assert_lt(marks[60], hours * 0.5, "the climb gets longer towards the end")


func test_fourth_job_balance_curve() -> void:
	for branch: String in _jobs(4):
		var kind: String = str(DB.classes[branch]["starter"]).trim_prefix("dawnwood_")
		var weapons: Dictionary = {60: "sunweave_" + kind, 70: "stormglass_" + kind, 80: "starforged_" + kind, 90: "dawnwood_" + kind}
		for monster_id: String in ["glow_fawn", "bramble_knight", "chimebloom", "owlbear", "prism_dragonfly"]:
			_check_fight(TestBench.path_to(branch)[0], branch, weapons, monster_id)


## Fourth jobs: five skills each. A stronger main attack, a mastery, a second tool, a rule change and an ultimate.
func test_fourth_jobs() -> void:
	assert_eq(_jobs(4).size(), 10)
	var thirds: Dictionary = {}
	for job: String in _jobs(4):
		var from: String = DB.classes[job]["from"]
		thirds[from] = true
		var kind: String = str(DB.classes[job]["starter"]).trim_prefix("dawnwood_")
		assert_eq(str(DB.classes[from]["starter"]), "sunweave_" + kind, job)
		for tier: String in ["dawnwood", "dreamroot", "dawncrown"]:
			assert_eq(DB.item("%s_%s" % [tier, kind]).get("weapon_type", ""), kind, tier + " " + kind)
		assert_eq(DB.classes[job].get("style", ""), DB.classes[from].get("style", ""), job + " plays on from its third job")
		var points: int = 0
		var ultimates: Array = []
		var skills: Array[Dictionary] = DB.skills_for(job)
		assert_eq(skills.size(), 5, job)
		for skill: Dictionary in skills:
			points += int(skill["maxLevel"])
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.png" % skill["icon"]), "%s %s" % [skill["id"], skill["icon"]])
			if skill.get("ultimate", false):
				ultimates.append(skill["id"])
				assert_gte(float(skill["cooldown"]), 60.0)
				assert_eq(str(skill["requires"]["skill"]), _first_attack(job))
		assert_eq(points, 40, job + " cannot learn everything by level 100")
		assert_eq(ultimates.size(), 1, job)
		assert_gt(_worth(_first_attack(job), 1), _worth(_first_attack(from), 20), job + " starts above its third job")
	assert_eq(thirds.size(), 10, "every third job leads somewhere")


func _worth(id: String, level: int) -> float:
	return Scaling.value(DB.skills[id]["damagePercent"], level) * float(DB.skills[id]["hits"])


## Ids are shared by all skill files, so a repeated one would silently replace another skill.
func test_skill_ids_are_unique() -> void:
	var seen: Dictionary = {}
	for file: String in DirAccess.get_files_at("res://data/skills"):
		for id: String in DB.read_json("res://data/skills/" + file):
			assert_false(seen.has(id), "%s is in %s and %s" % [id, file, seen.get(id, "")])
			seen[id] = file


func test_gear_sets() -> void:
	var owners: Dictionary = {}
	for id: String in DB.sets:
		var slots: Dictionary = {}
		for piece: String in DB.sets[id]["pieces"]:
			assert_true(DB.items.has(piece), piece)
			assert_false(owners.has(piece), piece + " belongs to one set")
			owners[piece] = id
			slots[DB.items[piece]["slot"]] = true
		for step: String in DB.sets[id]["bonus"]:
			assert_lte(int(step), slots.size(), "%s: %s pieces can be worn" % [id, step])
			for stat: String in DB.sets[id]["bonus"][step]:
				assert_true(ItemFactory.STAT_NAMES.has(stat), stat)


func _jobs(tier: int) -> Array:
	return DB.classes.keys().filter(func(id: String) -> bool: return int(DB.classes[id]["tier"]) == tier)


func _branches() -> Array:
	return _jobs(2)


func _first_attack(class_id: String) -> String:
	for skill: Dictionary in DB.skills_for(class_id):
		if skill["type"] == "active":
			return skill["id"]
	return ""


func _check_fight(first: String, class_id: String, weapons: Dictionary, monster_id: String) -> void:
	var monster: Dictionary = DB.monsters[monster_id]
	var hero: CharacterData = CharacterData.create("Sim", "relaxed")
	var path: Array[String] = TestBench.path_to(class_id)
	while hero.level < int(monster["level"]):
		hero.gain_exp(hero.exp_needed())
		if hero.level == 10:
			hero.advance_job(first)
		elif hero.level == 30 and class_id != first:
			hero.advance_job(path[1])
		elif hero.level == 60 and path.size() > 2:
			hero.advance_job(path[2])
		elif hero.level == 90 and path.size() > 3:
			hero.advance_job(path[3])
	hero.auto_assign()
	for tier: int in weapons:
		if hero.level >= tier:
			hero.equipment["weapon"] = ItemFactory.create(weapons[tier])
	if hero.level >= 15:
		hero.equipment["top"] = ItemFactory.create("padded_coat")
		hero.equipment["hat"] = ItemFactory.create("miner_helmet")
	if class_id != first:
		_dress(hero, first)
	var skills: Array[String] = [_first_attack(class_id)]
	if class_id != first:
		skills = []
		for job: String in path:
			skills.append(_first_attack(job))
			for skill: Dictionary in DB.skills_for(job):
				if skill["type"] == "passive" and job != first and (path.size() > 2 or str(skill["id"]).contains("mastery")):
					skills.append(skill["id"])
	for id: String in skills:
		while hero.learn(id):
			pass
	var stats: Dictionary = hero.derived()
	var per_cast: float = 0.0
	var average: float = (float(stats["dmg_min"]) + float(stats["dmg_max"])) / 2.0
	for id: String in skills:
		var skill: Dictionary = DB.skills[id]
		if skill["type"] == "active" and hero.skill_level(id) > 0:
			var percent: float = Scaling.value(skill["damagePercent"], hero.skill_level(id))
			per_cast = maxf(per_cast, Formulas.final_damage(average, percent, monster["defense"]) * float(skill["hits"]))
	var casts: float = float(monster["hp"]) / per_cast
	var contact: float = Formulas.contact_damage(monster["attack"], stats["def"])
	var survive: float = float(stats["max_hp"]) / contact
	var kills: float = hero.exp_needed() / float(monster["exp"])
	gut.p("%-12s L%d %-13s casts %.1f  survives %.1f  kills/level %.0f" % [class_id, hero.level, monster_id, casts, survive, kills])
	assert_between(casts, 1.2, 6.5, class_id + " vs " + monster_id)
	assert_between(survive, 4.0, 40.0, class_id + " vs " + monster_id)
	assert_between(kills, 10.0, 540.0, monster_id)
	assert_gte(Formulas.hit_chance(stats["acc"], monster["avoid"], hero.level, monster["level"]), 0.8)


## Shop gear of the hero's own level.
func _dress(hero: CharacterData, first: String) -> void:
	var line: String = {"vanguard": "heavy", "spellweaver": "cloth", "ranger": "light", "shade": "light"}[first]
	var set_name: String = "dawnwood" if hero.level >= 90 else "starforged" if hero.level >= 80 else "stormglass" if hero.level >= 70 else "sunweave" if hero.level >= 60 else "aurora" if hero.level >= 50 else ("frost" if hero.level >= 40 else "fen")
	for slot: String in ["hat", "top"]:
		hero.equipment[slot] = ItemFactory.create("%s_%s_%s" % [set_name, line, slot])
	for piece: Array in [["bottom", "trousers"], ["shoes", "boots"], ["gloves", "gloves"]]:
		hero.equipment[piece[0]] = ItemFactory.create("%s_%s" % [set_name, piece[1]])


## Every branch can find a usable weapon at every gear step, and it matches its mastery.
func test_second_job_gear_and_skills() -> void:
	assert_eq(_branches().size(), 10)
	for branch: String in _branches():
		assert_between(DB.skills_for(branch).size(), 8, 12, branch)
		var kind: String = str(DB.classes[branch]["starter"]).trim_prefix("fen_")
		for tier: String in ["fen", "frost", "aurora", "tide", "sovereign"]:
			var weapon: Dictionary = DB.item("%s_%s" % [tier, kind])
			assert_eq(weapon.get("weapon_type", ""), kind, tier + " " + kind)
		var points: int = 0
		for skill: Dictionary in DB.skills_for(branch):
			points += int(skill["maxLevel"])
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.png" % skill["icon"]), skill["id"])
			if skill.has("weapon"):
				assert_true(kind in skill["weapon"], skill["id"])
		assert_gt(points, 91, branch + " cannot max everything")


func test_boss_scripts() -> void:
	for id: String in DB.monsters:
		var def: Dictionary = DB.monsters[id]
		if def["behavior"] != "boss":
			continue
		assert_eq((def["script"]["patterns"] as Array).size(), (def["phases"] as Array).size(), id)
		assert_eq((def["script"]["cries"] as Array).size(), (def["phases"] as Array).size() - 1, id)
		for shape: String in ["pillar", "fall", "wave"]:
			assert_eq(Hazard.SHAPES[def["script"][shape]], shape, id)


func test_every_track_exists_and_is_credited() -> void:
	var credits: String = FileAccess.get_file_as_string(Sound.MUSIC_DIR + "CREDITS.md")
	var tracks: Dictionary = {"title": true}
	for map: Dictionary in DB.maps.values():
		tracks[map["bgm"]] = true
	for track: String in tracks:
		assert_true(load(Sound.MUSIC_DIR + track + ".ogg") is AudioStreamOggVorbis, track)
		assert_string_contains(credits, "`%s.ogg`" % track)


func test_arrivals_are_out_of_sight_of_monsters() -> void:
	for map: Dictionary in DB.maps.values():
		for portal: Dictionary in map["portals"]:
			for spawn: Dictionary in map["spawns"]:
				var monster: Dictionary = DB.monsters[spawn["monster"]]
				if int(spawn["y"]) == int(portal["y"]) and int(monster["level"]) >= 28 and monster["behavior"] != "boss":
					assert_gt(absf(float(spawn["x"]) - float(portal["x"])) * 32.0, float(monster.get("aggro", 0)),
						"%s portal %s is too close to %s" % [map["name"], portal["id"], spawn["monster"]])


func test_skill_prerequisites_are_in_the_same_tree() -> void:
	for id: String in DB.skills:
		var seen: Array[String] = [id]
		while DB.skills[seen[-1]].has("requires"):
			var next: String = DB.skills[seen[-1]]["requires"]["skill"]
			assert_eq(DB.skills[next]["class"], DB.skills[id]["class"], id)
			if next in seen:
				fail_test(id + " needs itself")
				break
			seen.append(next)
