extends GutTest
## Achievements, the monster book, daily tasks and best times.

var hero: CharacterData = null


func before_each() -> void:
	Records.path = "user://test_records.json"
	Daily.fixed_day = 20000
	hero = CharacterData.create("Testa", "relaxed")
	hero.level = 50
	Game.begin(hero, -1)


func after_all() -> void:
	Daily.fixed_day = -1
	Records.path = "user://records.json"
	Game.hero = null
	DirAccess.remove_absolute("user://test_records.json")


func test_every_deed_can_be_measured_and_paid() -> void:
	var titles: Dictionary = {}
	for id: String in DB.deeds:
		var def: Dictionary = DB.deeds[id]
		assert_gt(int(def["need"]), 0, id)
		assert_ne(Deeds.reward_text(def["reward"]), "", id)
		for item: Dictionary in def["reward"]["items"]:
			assert_true(DB.items.has(item["id"]), id)
		if def.has("title"):
			assert_false(titles.has(def["title"]), "two deeds give " + def["title"])
			titles[def["title"]] = id
		var what: String = def["measure"]
		if what.begins_with("beat:"):
			assert_true(MonsterBook.pages().has(what.trim_prefix("beat:")), id)
		elif what.begins_with("quest:"):
			assert_true(DB.quests.has(what.trim_prefix("quest:")), id)
		else:
			assert_true(what in ["level", "tier", "quests", "places", "species", "stars", "bosses", "runs", "depth", "streak", "kills", "champion", "days",
				"craft", "salvage", "scroll", "boss_together", "help", "trade", "gesture"], id)


## Totals in the data must follow the game when it grows, and nothing may ask for more than there is.
func test_totals_match_the_world() -> void:
	var bosses: int = MonsterBook.pages().filter(func(id: String) -> bool: return DB.monsters[id].has("boss")).size()
	assert_eq(int(DB.deeds["species_all"]["need"]), MonsterBook.pages().size())
	assert_eq(int(DB.deeds["stars_all"]["need"]), MonsterBook.pages().size() * 3)
	assert_eq(int(DB.deeds["bosses_all"]["need"]), bosses)
	assert_lte(int(DB.deeds["quests_95"]["need"]), DB.quests.values().filter(func(q: Dictionary) -> bool: return not q.has("class_tier")).size())
	assert_lte(int(DB.deeds["places_60"]["need"]), DB.maps.keys().filter(func(id: String) -> bool: return not DungeonMaps.is_dungeon(id)).size())
	for id: String in MonsterBook.pages():
		assert_true(not MonsterBook.homes(id).is_empty() or DB.dungeons["bosses"].has(id), id + " can be found")
		assert_true(DB.drops.has(id), id)


func test_stars() -> void:
	assert_eq(MonsterBook.damage_mult(hero, "mossling"), 1.0)
	for i: int in 9:
		Game.record_quest("kill", "mossling")
	assert_eq(MonsterBook.stars(hero, "mossling"), 0)
	Game.record_quest("kill", "mossling")
	assert_eq(MonsterBook.stars(hero, "mossling"), 1)
	assert_almost_eq(MonsterBook.damage_mult(hero, "mossling"), 1.02, 0.0001)
	Game.record_quest("kill", "nidra")
	assert_eq(MonsterBook.stars(hero, "nidra"), 1, "bosses need fewer")
	Game.record_quest("kill", "mossling_elder")
	assert_eq(MonsterBook.met(hero), 2, "helpers have no page")
	hero.flags["boss_tidemother"] = 12.0
	assert_eq(MonsterBook.stars(hero, "tidemother"), 1, "bosses from before the book count")


func test_an_achievement_pays_once_and_gives_a_title() -> void:
	hero.quests = {}
	assert_false(Deeds.claim(hero, "wood_25"))
	hero.flags["runs"] = 25
	Deeds.check(hero)
	assert_true("wood_25" in hero.flags["told"])
	var coins: int = hero.coins
	assert_true(Deeds.claim(hero, "wood_25"))
	assert_false(Deeds.claim(hero, "wood_25"))
	assert_eq(hero.coins, coins + 300000)
	assert_eq(hero.inventory.count("dream_thread"), 4)
	Deeds.wear(hero, "wood_25")
	assert_eq(Deeds.title(hero), "the Pathfinder")
	var clean: Dictionary = Party.tidy({"name": "Pip", "title": "wood_25"})
	assert_eq(clean["title"], "wood_25")
	assert_eq(Party.tidy({"name": "Pip", "title": "rude words"})["title"], "")
	assert_eq(Party.tidy({"name": "Pip", "title": ["x"]})["title"], "")
	Deeds.wear(hero, "wood_25")
	assert_eq(Deeds.title(hero), "")


func test_a_full_bag_gets_nothing_and_loses_nothing() -> void:
	hero.flags["runs"] = 25
	while hero.inventory.free_slots("misc") > 0:
		hero.inventory.add({"id": "dream_heart", "qty": 999})
	var coins: int = hero.coins
	assert_false(Deeds.claim(hero, "wood_25"))
	assert_eq(hero.coins, coins)
	assert_false(Deeds.is_paid(hero, "wood_25"))


func test_daily_tasks_make_sense_at_every_level() -> void:
	for level: int in range(Daily.FROM_LEVEL, 101):
		for day: int in range(100, 112):
			var tasks: Array = Daily.roll(level, day)
			assert_eq(tasks.size(), 3)
			assert_eq(tasks, Daily.roll(level, day), "the same for friends")
			for task: Dictionary in tasks:
				assert_ne(Daily.text(task), "")
			var prey: Dictionary = DB.monsters[tasks[0]["target"]]
			assert_between(int(prey["level"]), level - 9, level + 1)
		var pay: Dictionary = {"level": level, "day": 1, "streak": 6, "chest": false}
		for reward: Dictionary in [Daily.pay(pay), Daily.chest(pay)]:
			for item: Dictionary in reward["items"]:
				assert_true(DB.items.has(item["id"]))


func _finish_day() -> void:
	for task: Dictionary in Daily.state(hero)["tasks"]:
		task["have"] = task["need"]
	for i: int in 3:
		assert_true(Daily.claim(hero, i))
		assert_false(Daily.claim(hero, i), "only once")
	assert_true(Daily.claim_chest(hero))
	assert_false(Daily.claim_chest(hero))


func test_days_and_streaks() -> void:
	var first: Array = Daily.state(hero)["tasks"]
	assert_false(Daily.claim(hero, 0))
	var target: String = first[0]["target"]
	Game.record_quest("kill", target)
	assert_eq(int(first[0]["have"]), 1)
	_finish_day()
	assert_eq(int(Daily.state(hero)["streak"]), 1)
	Daily.fixed_day = 20001
	assert_false(Daily.state(hero)["chest"])
	_finish_day()
	assert_eq(int(Daily.state(hero)["streak"]), 2)
	Daily.fixed_day = 19990
	assert_true(Daily.state(hero)["chest"], "setting the clock back brings nothing")
	Daily.fixed_day = 20003
	assert_eq(int(Daily.state(hero)["streak"]), 0, "a day was missed")
	assert_eq(int(hero.flags["tally"]["days"]), 2)


func test_walking_counts_each_place_once() -> void:
	hero.flags["daily"] = {"day": 20000, "level": 50, "tasks": [Daily._task("walk", 2), Daily._task("many", 2), Daily._task("salvage", 1)], "chest": false, "streak": 0, "last": -2}
	for place: String in ["hearthwick", "hearthwick", "orchard_path"]:
		assert_false(Daily.is_done(Daily.state(hero)["tasks"][0]))
		Game.record_quest("visit", place)
	assert_true(Daily.is_done(Daily.state(hero)["tasks"][0]))
	Game.record_quest("kill", "mossling")
	assert_eq(int(Daily.state(hero)["tasks"][1]["have"]), 0, "far below the hero")
	Game.record_quest("kill", "glacier_owl")
	assert_eq(int(Daily.state(hero)["tasks"][1]["have"]), 1)
	Game.record_quest("do", "salvage")
	assert_eq(Daily.waiting(hero), 2)


## Everything survives a save, where whole numbers come back as floats.
func test_goals_survive_a_save() -> void:
	Game.record_quest("kill", "glacier_owl")
	Game.record_quest("visit", "orchard_path")
	var again: CharacterData = CharacterData.from_dict(JSON.parse_string(JSON.stringify(hero.to_dict())))
	hero = again
	Game.begin(hero, -1)
	Game.record_quest("kill", "glacier_owl")
	assert_eq(MonsterBook.beaten(hero, "glacier_owl"), 2)
	assert_eq(Deeds.measure(hero, "places"), 1)
	_finish_day()


func test_best_times() -> void:
	hero.level = 100
	Game.slot = 3
	var run: DungeonRun = DungeonRun.create("endless", 100, 4, 7)
	run.time = 300.0
	run.finish(hero)
	assert_true(run.record)
	assert_eq(int(hero.flags["deepest"]), 4)
	run.time = 320.0
	run.finish(hero)
	assert_false(run.record)
	run.time = 250.0
	run.finish(hero)
	assert_eq(Records.best(hero, "endless", 4), 250.0)
	assert_eq(Records.best(hero, "endless", 4, 2), 0.0, "parties are apart")
	assert_eq(Records.board().size(), 1)
	run.depth = 5
	run.finish(hero)
	assert_eq(int(Records.board()[0]["depth"]), 5, "deeper is better")
	hero.flags[TestBench.FLAG] = true
	run.depth = 9
	run.finish(hero)
	assert_eq(Records.board().size(), 2, "test heroes are not on the board")
	Game.slot = -1
	var file: FileAccess = FileAccess.open(Records.path, FileAccess.WRITE)
	file.store_string("[1, {\"name\": 3}, {}]")
	file.close()
	assert_eq(Records.board(), [])


func test_the_wood_of_the_day() -> void:
	hero.level = 100
	var one: DungeonRun = Records.daily_run(hero)
	var two: DungeonRun = Records.daily_run(hero)
	assert_eq(JSON.stringify(one.areas), JSON.stringify(two.areas), "the same for everybody")
	Daily.fixed_day += 1
	assert_ne(JSON.stringify(Records.daily_run(hero).areas), JSON.stringify(one.areas))
	Daily.fixed_day -= 1
	one.time = 200.0
	one.finish(hero)
	assert_eq(Records.daily_time(hero), 200.0)
	assert_eq(int(hero.flags.get("deepest", 0)), 0, "it does not open depths")
	two.time = 260.0
	two.finish(hero)
	assert_eq(Records.daily_time(hero), 200.0)
	hero.level = 20
	assert_null(Records.daily_run(hero))


func test_listening_is_cheap() -> void:
	for id: String in MonsterBook.pages():
		Game.record_quest("kill", id)
	var from: int = Time.get_ticks_usec()
	for i: int in 50:
		Game.record_quest("kill", "sock_eel")
	assert_lt((Time.get_ticks_usec() - from) / 50.0, 4000.0)
	gut.p("one kill: %d us" % ((Time.get_ticks_usec() - from) / 50.0))
