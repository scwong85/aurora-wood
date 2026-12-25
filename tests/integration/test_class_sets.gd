extends WorldTest
## The ten level 100 class sets, and what their fourth piece changes.


func _wear(job: String) -> void:
	await start("sunpetal_meadow")
	TestBench.rebuild(Game.hero, job, 100, true, true)
	TestBench.wear_class_set(Game.hero)
	Game.mark_dirty()
	Events.skills_changed.emit()
	await wait_physics_frames(3)


func test_every_line_has_one_set_only_it_can_wear() -> void:
	var lines: Dictionary = {}
	for id: String in DB.sets:
		if not DB.sets[id].has("job"):
			continue
		lines[DB.sets[id]["job"]] = id
		assert_eq((DB.sets[id]["pieces"] as Array).size(), 5)
		var perks: Array = DB.sets[id]["bonus"]["4"].keys()
		assert_eq(perks.size(), 1)
		assert_true(perks[0] in CharacterData.PERKS, id)
	for job: String in DB.classes:
		if int(DB.classes[job]["tier"]) == 2 and not DB.classes[job].get("sample", false):
			assert_true(lines.has(job), job)
		if int(DB.classes[job]["tier"]) != 4:
			continue
		var hero: CharacterData = CharacterData.create("Setta", "relaxed")
		TestBench.rebuild(hero, job, 100, true, true)
		var bare: Dictionary = hero.derived()
		TestBench.wear_class_set(hero)
		assert_eq(int(hero.set_counts()[hero.class_set()]), 5, job)
		assert_gt(hero.derived()["dmg_max"], bare["dmg_max"], job)
		var other: String = "whitefire_hat" if hero.class_set() != "whitefire" else "oathkeeper_hat"
		assert_ne(hero.equip_problem(other), "")


func test_finishers_leave_edge() -> void:
	await _wear("blade_sovereign")
	player.gauge.gain(5)
	assert_eq(player.style.spend(), 5)
	assert_eq(player.gauge.value, 2)


func test_shattered_enemies_stay_cold() -> void:
	await _wear("stormcrown")
	var monster: Monster = await _target("owlbear")
	monster.def = monster.def.merged({"hp": 99999999}, true)
	monster.hp = 99999999
	var style: FrostStyle = player.style
	style.chill(monster, 5)
	assert_true(monster.status.has("frozen"))
	style._shatter(monster, SkillCaster.spec_for(DB.skills["skybreak"], 1))
	assert_eq(FrostStyle.stacks(monster), 3)


func test_aim_shield_and_pets() -> void:
	await _wear("starpiercer")
	assert_almost_eq((player.style as AimStyle)._quick(), 1.6, 0.01)
	Game.begin(CharacterData.create("Two", "relaxed"), -1)
	TestBench.rebuild(Game.hero, "wildheart", 100, true, true)
	player.pack.sync()
	var wolf: Pet = player.pack.pet("wolf")
	Game.mark_dirty()
	var slow: float = wolf.every()
	TestBench.wear_class_set(Game.hero)
	Game.mark_dirty()
	assert_almost_eq(slow / wolf.every(), 1.4, 0.01)


func test_a_kill_from_behind_hides_the_hero() -> void:
	await _wear("wraithdancer")
	var monster: Monster = await _target("mossling")
	monster.facing = 1
	SkillCaster.hit_monster(player, monster, SkillCaster.spec_for(DB.skills["danse_macabre"], 10))
	await wait_physics_frames(20)
	assert_false(monster.is_hittable())
	assert_true(player.style.hidden())


func test_strong_monsters_drop_the_heros_own_set() -> void:
	await _wear("titan")
	for i: int in 40:
		var piece: String = world._class_piece("aurelion")
		if piece != "":
			assert_true(piece.begins_with("mountainheart_"), piece)
	assert_eq(world._class_piece("mossling"), "")
