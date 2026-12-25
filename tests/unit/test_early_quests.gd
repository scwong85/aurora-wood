extends GutTest
## Levels 1 to 30 should fly by on quests. A pretend player walks the real maps, takes the real quests and hands them in,
## and the clock runs on a plausible pace.

const PACE: float = 2.4  # seconds for one monster, finding the next one included: 25 a minute, as in test_content.gd
const SMALL: float = 1.0  # the little ones a monster falls into
const BOSS: float = 80.0
const WALK: float = 20.0  # to cross one map
const RIDE: float = 10.0  # wagon or town scroll, with the menu
const TALK: float = 7.0  # to read and answer one offer or thank-you
const DEED: float = 12.0  # to open a window and do what was asked
const FAR: float = 45.0  # nobody walks further for the next goal with finished quests in the bag
const REACH: int = 4  # monsters more levels above the hero than this are left alone
const FIRST_JOBS: Array[String] = ["vanguard", "spellweaver", "ranger", "shade"]

const DEEDS: Array[String] = ["stat", "skill", "scroll", "store", "salvage", "craft", "wagon"]
const LAST: int = 30


## Plays from level 1 until `goal` and tells how it went.
class Walk:
	var hero: CharacterData = CharacterData.create("Swift", "relaxed")
	var at: String = World.START_MAP
	var town: String = World.START_MAP
	var towns: Dictionary = {World.START_MAP: true}
	var time: float = 0.0
	var from_quests: int = 0
	var from_kills: int = 0
	var grind: float = 0.0  # seconds without anything to do for anybody
	var idle_levels: Array = []
	var marks: Dictionary = {1: 0.0}
	var at_hand: Dictionary = {}
	var fought: float = 0.0  # seconds of fighting here: half of it is walking, so less is left of this map
	var luck: Dictionary = {}
	var problems: PackedStringArray = []
	var job: String = "vanguard"

	func play(goal: int) -> void:
		var steps: int = 0
		while hero.level < goal and steps < 3000:
			steps += 1
			_meet_villagers()
			if _deeds() or _fight_here():
				continue
			var next: String = _next_place()
			if next == "":
				_grind()
			elif next != at:
				_go(next)
			elif not _villagers_here():
				problems.append("nothing to do on %s at level %d" % [at, hero.level])
				return
		if hero.level < goal:
			problems.append("stuck at level %d" % hero.level)

	func open_quests() -> Array:
		return DB.quests.keys().filter(func(id: String) -> bool:
			return QuestLog.state(hero, id) == "active" or (QuestLog.is_available(hero, id) and _near(_homes(str(DB.quests[id]["giver"]))) != ""))

	func _exp(amount: int) -> void:
		var before: int = hero.level
		hero.gain_exp(amount)
		for level: int in range(before + 1, hero.level + 1):
			marks[level] = time
			at_hand[level] = open_quests().size()

	func _homes(npc: String) -> Array:
		return DB.maps.keys().filter(func(id: String) -> bool:
			return (DB.maps[id]["npcs"] as Array).any(func(entry: Dictionary) -> bool: return entry["id"] == npc))

	func _villagers_here() -> bool:
		return (DB.maps[at]["npcs"] as Array).any(func(entry: Dictionary) -> bool: return QuestLog.marker(hero, str(entry["id"]))["text"] in ["!", "?"])

	func _meet_villagers() -> void:
		var again: bool = true
		while again:
			again = false
			for entry: Dictionary in DB.maps[at]["npcs"]:
				if QuestLog.record(hero, "talk", str(entry["id"])):
					time += TALK
					again = true
				for id: String in DB.quests:
					var quest: Dictionary = DB.quests[id]
					if quest["turn_in"] == entry["id"] and QuestLog.is_complete(hero, id):
						_hand_in(id)
						again = true
					elif quest["giver"] == entry["id"] and QuestLog.is_available(hero, id):
						QuestLog.accept(hero, id)
						QuestLog.record(hero, "visit", at)
						time += TALK
						again = true

	func _hand_in(id: String) -> void:
		time += TALK
		var problem: String = QuestLog.turn_in(hero, id)
		if problem.contains("room"):
			hero.inventory.slots("equip").fill({})  # sold
			problem = QuestLog.turn_in(hero, id)
		if problem != "":
			problems.append("%s: %s" % [id, problem])
			hero.quests[id]["state"] = "done"
			return
		var pay: int = int(DB.quests[id]["rewards"]["exp"])
		from_quests += pay
		_exp(pay)
		if id == "first_trial":
			hero.advance_job(job)

	func _open_goals() -> Array:
		var goals: Array = []
		for id: String in QuestLog.active(hero):
			for i: int in (DB.quests[id]["objectives"] as Array).size():
				var goal: Dictionary = DB.quests[id]["objectives"][i]
				var left: int = int(goal.get("count", 1)) - QuestLog.progress_of(hero, id, i)
				if left > 0:
					goals.append(goal)
		return goals

	func _deeds() -> bool:
		for goal: Dictionary in _open_goals():
			if goal["type"] == "use" or (goal["type"] == "do" and (goal["target"] in ["scroll", "stat"] or (goal["target"] == "skill" and hero.sp.get(str(hero.tier()), 0) > 0))
					or (goal["type"] == "do" and goal["target"] in ["store", "salvage", "craft"] and DB.maps[at]["town"])):
				time += DEED
				QuestLog.record(hero, goal["type"], goal["target"])
				return true
			if goal["type"] == "do" and goal["target"] == "wagon" and DB.maps[at]["town"] and towns.size() > 1:
				var other: String = towns.keys().filter(func(id: String) -> bool: return id != at)[0]
				_go(other)
				QuestLog.record(hero, "do", "wagon")
				return true
		return false

	## What a map's monsters are good for right now.
	func _useful(map_id: String) -> String:
		for goal: Dictionary in _open_goals():
			for spawn: Dictionary in DB.maps[map_id]["spawns"]:
				var id: String = str(spawn["monster"])
				if int(DB.monsters[id]["level"]) > hero.level + REACH:
					continue
				var small: String = str((DB.monsters[id].get("split", {}) as Dictionary).get("monster", ""))
				if goal["type"] == "kill" and goal["target"] in [id, small]:
					return id
				if goal["type"] == "collect" and _chance(id, str(goal["target"])) >= 0.1:
					return id
		return ""

	func _chance(monster: String, item: String) -> float:
		for entry: Dictionary in DB.drops[monster]["items"]:
			if entry["id"] == item:
				return float(entry["chance"])
		return 0.0

	func _fight_here() -> bool:
		var id: String = _useful(at)
		if id == "":
			return false
		_kill(id)
		fought += PACE
		return true

	func _kill(id: String, seconds: float = PACE) -> void:
		var def: Dictionary = DB.monsters[id]
		time += BOSS if def.has("boss") else seconds
		var pay: int = maxi(1, roundi(float(def["exp"]) * Formulas.level_exp_mult(hero.level, int(def["level"]))))
		from_kills += pay
		for entry: Dictionary in DB.drops[id]["items"]:
			luck[entry["id"]] = float(luck.get(entry["id"], 0.0)) + float(entry["chance"])
			if luck[entry["id"]] >= 1.0:
				luck[entry["id"]] -= 1.0
				hero.inventory.add_id(str(entry["id"]))
		QuestLog.record(hero, "kill", id)
		_exp(pay)
		if def.has("split"):
			for i: int in int(def["split"]["count"]):
				_kill(str(def["split"]["monster"]), SMALL)

	## Field work first, the closest first, then the town where most people wait.
	func _next_place() -> String:
		var field: Array = []
		var wait: Dictionary = {}
		for id: String in DB.maps:
			if World.level_for(id) <= hero.level and not DB.maps[id].has("course") and _useful(id) != "":
				field.append(id)
		for goal: Dictionary in _open_goals():
			if goal["type"] == "visit":
				field.append(goal["target"])
			elif goal["type"] == "talk":
				_wait(wait, str(goal["target"]))
			elif goal["type"] == "do" and goal["target"] in ["store", "salvage", "craft", "wagon"]:
				_wait(wait, "wagoner_pell")
		var best: String = _near(field)
		for id: String in DB.quests:
			if QuestLog.is_complete(hero, id):
				_wait(wait, str(DB.quests[id]["turn_in"]))
			elif QuestLog.is_available(hero, id):
				_wait(wait, str(DB.quests[id]["giver"]))
		var field_work: String = best
		best = ""
		for id: String in wait:
			if best == "" or float(wait[id]) * 30.0 - _way(id)[0] > float(wait[best]) * 30.0 - _way(best)[0]:
				best = id
		if field_work != "" and (best == "" or _way(field_work)[0] <= maxf(FAR, _way(best)[0])):
			return field_work
		return best

	func _wait(wait: Dictionary, npc: String) -> void:
		var home: String = _near(_homes(npc))
		if home != "":
			wait[home] = int(wait.get(home, 0)) + 1

	func _near(places: Array) -> String:
		var best: String = ""
		var closest: float = INF
		for id: String in places:
			if World.level_for(id) <= hero.level and _way(id)[0] < closest:
				closest = _way(id)[0]
				best = id
		return best

	## [seconds, maps crossed on foot]: straight there, or home by scroll and wagon first.
	func _way(to: String) -> Array:
		var best: Array = _on_foot(at, to)
		for start: String in towns:
			var way: Array = _on_foot(start, to)
			var ride: float = (0.0 if DB.maps[at]["town"] else RIDE) + (0.0 if start == town else RIDE)
			if way[0] + ride < best[0]:
				best = [way[0] + ride, way[1]]
		return best

	func _on_foot(from: String, to: String) -> Array:
		var paths: Dictionary = {from: [from]}
		var open: Array = [from]
		while not open.is_empty() and not paths.has(to):
			var here: String = open.pop_front()
			for portal: Dictionary in DB.maps[here]["portals"]:
				var next: String = str(portal["map"])
				if not paths.has(next) and int(portal.get("requires", {}).get("level", 1)) <= hero.level:
					paths[next] = paths[here] + [next]
					open.append(next)
		return [(paths[to].size() - 1) * WALK, paths[to]] if paths.has(to) else [INF, []]

	func _go(to: String) -> void:
		var way: Array = _way(to)
		time += way[0]
		if way[1][0] == at:
			time -= minf(WALK, fought * 0.5)
		fought = 0.0
		for id: String in way[1]:
			at = id
			if DB.maps[id]["town"]:
				town = id
				towns[id] = true
			QuestLog.record(hero, "visit", id)

	func _grind() -> void:
		var best: String = ""
		var place: String = at
		for id: String in DB.maps:
			for spawn: Dictionary in DB.maps[id]["spawns"] if World.level_for(id) <= hero.level else []:
				var def: Dictionary = DB.monsters[spawn["monster"]]
				if not def.has("boss") and int(def["level"]) <= hero.level + 1 and (best == "" or int(def["exp"]) > int(DB.monsters[best]["exp"])):
					best = str(spawn["monster"])
					place = id
		if hero.level not in idle_levels:
			idle_levels.append(hero.level)
		var before: float = time
		if place != at:
			_go(place)
		var level: int = hero.level
		while hero.level == level:
			_kill(best)
		grind += time - before


func _report(title: String, walk: Walk) -> void:
	gut.p("%s: level 10 after %.0f min, 20 after %.0f, 30 after %.0f. %.0f%% of the EXP from quests, %.0f min of plain grinding at levels %s" % [title,
		walk.marks.get(10, 0.0) / 60.0, walk.marks.get(20, 0.0) / 60.0, walk.marks.get(30, 0.0) / 60.0,
		100.0 * walk.from_quests / maxf(1.0, walk.from_quests + walk.from_kills), walk.grind / 60.0, walk.idle_levels])


func test_levels_1_to_30_fly_by_on_quests() -> void:
	for job: String in FIRST_JOBS:
		var walk: Walk = Walk.new()
		walk.job = job
		walk.play(LAST)
		_report(job, walk)
		assert_eq(walk.problems, PackedStringArray())
		assert_lt(walk.time, 50.0 * 60.0, "level 30 comes quickly")
		assert_gt(walk.from_quests, walk.from_kills, "quests carry the way")
		assert_lt(walk.grind, walk.time * 0.1, "hardly ever nothing to do")
		for level: int in range(2, LAST):
			assert_gte(int(walk.at_hand[level]), 2, "quests at hand at level %d" % level)
		for id: String in ["first_trial", "terror_of_the_glade", "the_rootbound"]:
			assert_eq(QuestLog.state(walk.hero, id), "done", id + " is part of the way")


func _early() -> Array:
	return DB.quests.keys().filter(func(id: String) -> bool: return int(DB.quests[id]["level"]) <= LAST)


func _maps_with(kind: String, field: String, target: String, level: int) -> Array:
	return DB.maps.keys().filter(func(id: String) -> bool:
		return World.level_for(id) <= level and (DB.maps[id][kind] as Array).any(func(entry: Dictionary) -> bool: return entry[field] == target))


func test_every_goal_can_be_reached_at_its_level() -> void:
	for id: String in _early():
		var quest: Dictionary = DB.quests[id]
		var level: int = int(quest["level"])
		for npc: String in [quest["giver"], quest["turn_in"]]:
			assert_false(_maps_with("npcs", "id", npc, level).is_empty(), "%s can be met for %s" % [npc, id])
		for goal: Dictionary in quest["objectives"]:
			var target: String = str(goal["target"])
			match str(goal["type"]):
				"kill": assert_true(_can_fight(target, level), "%s: %s" % [id, target])
				"collect":
					var best: float = 0.0
					for monster: String in DB.drops:
						for entry: Dictionary in DB.drops[monster]["items"]:
							if entry["id"] == target and _can_fight(monster, level):
								best = maxf(best, float(entry["chance"]))
					assert_gt(best, 0.0, "%s: %s" % [id, target])
					assert_lt(float(goal["count"]) / maxf(best, 0.001), 40.0, id + " does not take long")
				"visit": assert_lte(World.level_for(target), level, id)
				"talk": assert_false(_maps_with("npcs", "id", target, level).is_empty(), id)
				"use": assert_true(DB.item(target).has("use") and int(DB.item(target)["price"]) > 0, id)
				"do":
					assert_has(DEEDS, target, id)
					assert_true(goal.has("text"), id + " says what to do")


func _can_fight(monster: String, level: int) -> bool:
	for id: String in DB.monsters:
		var small: String = str((DB.monsters[id].get("split", {}) as Dictionary).get("monster", ""))
		if monster in [id, small] and int(DB.monsters[id]["level"]) <= level + REACH and not _maps_with("spawns", "monster", id, level).is_empty():
			return true
	return false


func test_chains_cannot_get_stuck() -> void:
	for id: String in _early():
		var quest: Dictionary = DB.quests[id]
		for before: String in quest["after"]:
			assert_lte(int(DB.quests[before]["level"]), int(quest["level"]), id + " opens in order")
			assert_false(DB.quests[before].has("class_tier"), id + " does not wait for something only one job can do")
	# A hero of any level who never talked to anybody can still finish all of it.
	for level: int in [LAST, 60]:
		var hero: CharacterData = _hero("shade", level)
		var open: Array = _early().filter(func(id: String) -> bool: return not DB.quests[id].has("class_tier"))
		for round: int in 20:
			for id: String in open:
				if QuestLog.accept(hero, id):
					hero.quests[id]["state"] = "done"
		assert_eq(open.filter(func(id: String) -> bool: return QuestLog.state(hero, id) != "done"), [])


func _hero(job: String, level: int) -> CharacterData:
	var hero: CharacterData = CharacterData.create("Late", "relaxed")
	while hero.level < level:
		hero.gain_exp(hero.exp_needed() - hero.exp_points)
		if hero.level == 10:
			hero.advance_job(job)
	hero.auto_assign()
	return hero


func test_gear_fits_the_job() -> void:
	for id: String in DB.quests:
		var rewards: Dictionary = DB.quests[id]["rewards"]
		if not rewards.has("gear"):
			continue
		assert_eq_deep((rewards["gear"] as Dictionary).keys(), FIRST_JOBS as Array)
		for job: String in FIRST_JOBS:
			var gift: String = str((rewards["gear"] as Dictionary)[job])
			assert_true(DB.items.has(gift), id)
			var hero: CharacterData = _hero(job, maxi(int(DB.quests[id]["level"]), int(DB.item(gift)["level"])))
			assert_lte(int(DB.item(gift)["level"]), int(DB.quests[id]["level"]) + 3, id + " can soon be worn")
			assert_eq(hero.equip_problem(gift), "", "%s for a %s" % [gift, job])
			assert_eq(QuestLog.reward_items(hero, id).back()["id"], gift)
	assert_eq(QuestLog.reward_items(CharacterData.create("New", "relaxed"), "something_sharper"), [], "a novice has no trade yet")


## Coming back late for the small ones should not beat the quests of the hero's own level.
func test_pay_grows_with_the_level() -> void:
	var toads: int = int(DB.quests["croaking_chorus"]["rewards"]["exp"])
	for id: String in _early():
		if int(DB.quests[id]["level"]) < LAST and id != "the_rootbound":
			assert_lte(int(DB.quests[id]["rewards"]["exp"]), toads, id)


func test_nobody_offers_too_much_at_once() -> void:
	for level: int in [1, 5, 10, 15, 20, 25, LAST, 60, 100]:
		var hero: CharacterData = _hero("ranger", level)
		var calling: int = 0
		for npc: String in DB.npcs:
			var offers: Array = DB.quests.keys().filter(func(id: String) -> bool: return DB.quests[id]["giver"] == npc and QuestLog.is_available(hero, id))
			assert_lte(offers.size(), 4, "%s at level %d: %s" % [npc, level, offers])
			calling += int(QuestLog.marker(hero, npc)["text"] == "!" and not QuestLog.marker(hero, npc)["stale"])
		assert_gt(calling, 0 if level < 100 else -1, "somebody calls at level %d" % level)
	var old_hand: CharacterData = _hero("ranger", 60)
	assert_eq(QuestLog.marker(old_hand, "bram"), {"text": "!", "stale": true}, "old quests stay, but do not shout")


func test_new_goals_count() -> void:
	var hero: CharacterData = _hero("vanguard", 12)
	hero.quests["taste_test"] = {"state": "active", "progress": [0, 5]}
	hero.quests["read_before_use"] = {"state": "active", "progress": [0]}
	assert_eq(QuestLog.objective_text(DB.quests["taste_test"]["objectives"][0]), "Use Hearty Stew")
	assert_true(QuestLog.record(hero, "use", "hearty_stew"))
	assert_true(QuestLog.is_complete(hero, "taste_test"))
	assert_false(QuestLog.record(hero, "do", "craft"))
	assert_true(QuestLog.record(hero, "do", "scroll"))
	assert_true(QuestLog.is_complete(hero, "read_before_use"))
