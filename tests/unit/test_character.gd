extends GutTest

var hero: CharacterData
var rng: RandomNumberGenerator


func before_each() -> void:
	hero = CharacterData.create("Testa", "relaxed")
	rng = RandomNumberGenerator.new()
	rng.seed = 3


func _level_to(level: int) -> void:
	while hero.level < level:
		hero.gain_exp(hero.exp_needed() - hero.exp_points)


func test_new_hero() -> void:
	assert_eq(hero.ap, 9)
	assert_eq(hero.stats, {"str": 4, "dex": 4, "int": 4, "luk": 4})
	assert_true(hero.equipment.has("weapon"))
	assert_eq(hero.hp, int(hero.derived()["max_hp"]))


func test_level_up_gives_points_and_carries_exp() -> void:
	assert_eq(hero.gain_exp(16), 1)
	assert_eq(hero.exp_points, 1)
	assert_eq(hero.ap, 14)
	assert_eq(hero.gain_exp(1000000000), 98)
	assert_eq(hero.level, 100)
	assert_eq(hero.exp_points, 0)
	assert_eq(hero.gain_exp(5000), 0)


func test_allocate_and_reset() -> void:
	assert_true(hero.allocate("str", 9))
	assert_false(hero.allocate("str"))
	assert_false(hero.allocate("vit"))
	hero.reset_ap()
	assert_eq(hero.ap, 9)
	hero.auto_assign()
	assert_eq(hero.ap, 0)
	assert_eq(hero.stats["str"], 12)
	assert_eq(hero.stats["dex"], 5)


func test_both_job_advancements() -> void:
	assert_false(hero.advance_job("vanguard"))
	_level_to(10)
	assert_true(hero.advance_job("ranger"))
	assert_eq(hero.sp["1"], 1)
	assert_eq(hero.stats["dex"], 4, "AP is refunded on advancement")
	assert_eq(hero.ap, 9 + 45)
	_level_to(30)
	assert_eq(hero.sp["1"], 61)
	assert_false(hero.advance_job("blademaster"), "branch of another class")
	assert_true(hero.advance_job("hunter"))
	assert_eq(hero.class_chain(), ["hunter", "ranger", "novice"] as Array[String])
	assert_eq(hero.sp["2"], 1)
	assert_eq(hero.sp["1"], 61, "first-job points stay in their own pool")
	assert_true(hero.learn("piercing_arrow"))
	assert_true(hero.learn("double_shot"), "first-job skills can still be learned")
	_level_to(60)
	assert_eq(hero.sp["2"], 90)


func test_waiting_past_level_30_pays_second_job_points_once() -> void:
	_level_to(10)
	hero.advance_job("ranger")
	_level_to(35)
	assert_eq(hero.sp["1"], 61, "nothing extra for the first job")
	hero.advance_job("marksman")
	assert_eq(hero.sp["2"], 1 + 15)


func test_mastery_needs_its_weapon() -> void:
	_level_to(30)
	hero.class_id = "lancer"
	hero.skills["spear_mastery"] = 10
	hero.equipment["weapon"] = ItemFactory.create("fen_sword")
	var without: float = hero.derived()["mastery"]
	hero.equipment["weapon"] = ItemFactory.create("fen_spear")
	assert_eq(float(hero.derived()["mastery"]), without + 20.0)


func test_late_advancement_keeps_skill_points() -> void:
	_level_to(13)
	hero.advance_job("shade")
	assert_eq(hero.sp["1"], 1 + 9)


func test_skill_pools_do_not_mix() -> void:
	_level_to(10)
	assert_eq(hero.sp["0"], 9)
	hero.advance_job("vanguard")
	assert_true(hero.learn("slash_burst"))
	assert_false(hero.learn("slash_burst"), "tier 1 pool is empty even with novice points left")
	assert_true(hero.learn("sprint"))
	assert_false(hero.learn("arcane_bolt"), "other class")
	assert_eq(hero.skill_keys[0], "slash_burst")


func test_skill_prerequisites() -> void:
	_level_to(10)
	hero.advance_job("vanguard")
	hero.sp["1"] = 10
	assert_false(hero.can_learn("power_strike"))
	for i: int in 3:
		hero.learn("slash_burst")
	assert_true(hero.can_learn("power_strike"))
	hero.reset_skills()
	assert_eq(hero.sp["1"], 10)


func test_equip_rules_and_swap() -> void:
	hero.inventory.add_id("iron_sword")
	assert_ne(hero.equip_from(0), "", "level and class are too low")
	_level_to(10)
	hero.advance_job("vanguard")
	assert_eq(hero.equip_from(0), "")
	assert_eq(hero.equipment["weapon"]["id"], "iron_sword")
	assert_eq(hero.inventory.count("wooden_sword"), 1)


func test_two_handed_weapon_removes_shield() -> void:
	_level_to(20)
	hero.advance_job("vanguard")
	hero.allocate("str", 80)
	hero.equipment["shield"] = ItemFactory.create("wooden_shield")
	hero.inventory.add_id("steel_greatsword")
	assert_eq(hero.equip_from(0), "")
	assert_false(hero.equipment.has("shield"))
	assert_eq(hero.inventory.count("wooden_shield"), 1)
	assert_ne(hero.equip_from(hero.inventory.slots("equip").find_custom(
		func(slot: Dictionary) -> bool: return slot.get("id", "") == "wooden_shield")), "")


func test_two_handed_swap_with_full_bag_loses_nothing() -> void:
	_level_to(20)
	hero.advance_job("vanguard")
	hero.allocate("str", 80)
	hero.equipment["shield"] = ItemFactory.create("wooden_shield")
	hero.inventory.add_id("steel_greatsword")
	hero.inventory.add_id("linen_shirt", 23)
	assert_eq(hero.equip_from(0), "Equip tab is full")
	assert_true(hero.equipment.has("shield"))


func test_rings_fill_both_slots() -> void:
	_level_to(10)
	hero.inventory.add_id("copper_ring", 2)
	hero.equip_from(0)
	hero.equip_from(1)
	assert_true(hero.equipment.has("ring1") and hero.equipment.has("ring2"))


func test_buffs_and_passives_change_derived_stats() -> void:
	var before: float = hero.derived()["walk"]
	hero.buffs["sprint"] = {"time": 5.0, "stats": {"speed": 20}}
	assert_gt(float(hero.derived()["walk"]), before)
	hero.buffs["sprint"]["stats"]["speed"] = 900
	assert_eq(float(hero.derived()["walk"]), 200.0, "speed cap")


func test_death_penalties_by_mode() -> void:
	hero.gain_exp(15)
	hero.exp_points = 50
	assert_eq(hero.apply_death(DifficultyRules.load_mode("relaxed"), rng)["exp"], 0)
	assert_eq(hero.exp_points, 50)
	var expected: int = floori(hero.exp_needed() * 0.05)
	assert_eq(hero.apply_death(DifficultyRules.load_mode("classic"), rng)["exp"], expected)
	hero.exp_points = 1
	hero.apply_death(DifficultyRules.load_mode("classic"), rng)
	assert_eq(hero.exp_points, 0, "never de-levels")
	hero.inventory.add_id("straw_hat")
	assert_eq(hero.apply_death(DifficultyRules.load_mode("hardcore"), rng)["item"], "Straw Hat")
	hero.inventory.add_id("respawn_charm")
	hero.exp_points = 40
	assert_true(hero.apply_death(DifficultyRules.load_mode("hardcore"), rng)["charm"])
	assert_eq(hero.exp_points, 40)


func test_quest_flow() -> void:
	assert_false(QuestLog.is_available(hero, "moss_on_the_lane"))
	assert_true(QuestLog.accept(hero, "first_steps"))
	assert_false(QuestLog.accept(hero, "first_steps"))
	assert_false(QuestLog.is_complete(hero, "first_steps"))
	assert_true(QuestLog.record(hero, "visit", "orchard_path"))
	assert_false(QuestLog.record(hero, "visit", "orchard_path"), "already counted")
	assert_eq(QuestLog.turn_in(hero, "first_steps"), "")
	assert_eq(hero.coins, 60)
	assert_true(QuestLog.is_available(hero, "moss_on_the_lane"))


func test_collect_quest_takes_items_and_checks_room() -> void:
	hero.quests["windmill_gear"] = {"state": "active", "progress": [0]}
	hero.inventory.add_id("windmill_gear", 4)
	assert_true(QuestLog.is_complete(hero, "windmill_gear"))
	for i: int in 24:
		hero.inventory.slots("use")[i] = {"id": "antidote", "qty": 100}
	assert_ne(QuestLog.turn_in(hero, "windmill_gear"), "")
	assert_eq(hero.inventory.count("windmill_gear"), 4)
	hero.inventory.slots("use")[0] = {}
	assert_eq(QuestLog.turn_in(hero, "windmill_gear"), "")
	assert_eq(hero.inventory.count("windmill_gear"), 1)


func test_bench_builds_every_class_at_any_level() -> void:
	var hero: CharacterData = CharacterData.create("Testa", "relaxed")
	hero.coins = 77
	for level: int in [60, 45, 30, 12, 1]:
		for class_id: String in DB.classes:
			var wanted: int = maxi(level, TestBench.minimum_level(class_id))
			TestBench.rebuild(hero, class_id, level, true, true)
			var tag: String = "%s %d" % [class_id, level]
			assert_eq(hero.level, wanted, tag)
			assert_eq(hero.class_id, class_id, tag)
			assert_eq(hero.ap, 0, tag)
			var stats: int = 0
			for stat: String in CharacterData.STATS:
				stats += int(hero.stats[stat])
			assert_eq(stats, 25 + 5 * (wanted - 1), tag + " has the points a real hero has")
			assert_true(hero.equipment.has("weapon"), tag + " is armed")
			for slot: String in hero.equipment:
				assert_eq(hero.equip_problem(str(hero.equipment[slot]["id"])), "", tag)
			for id: String in hero.skills:
				assert_true(DB.skills[id]["class"] in hero.class_chain(), tag)
			assert_eq(hero.hp, int(hero.derived()["max_hp"]), tag)
	assert_eq(hero.coins, 77)


func test_bench_can_leave_points_and_gear_alone() -> void:
	var hero: CharacterData = CharacterData.create("Testa", "relaxed")
	TestBench.rebuild(hero, "cleric", 100, false, false)
	assert_eq(hero.ap, 9 + 99 * 5)
	assert_eq(int(hero.sp["2"]), 91)
	assert_true(hero.skills.is_empty())
	assert_eq(str(hero.equipment["weapon"]["id"]), "wooden_sword")
	assert_eq(TestBench.add_levels(hero, 5), 0, "at the cap")
