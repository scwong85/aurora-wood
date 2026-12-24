extends GutTest

var rng: RandomNumberGenerator


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 11


func test_stacking_and_all_or_nothing_add() -> void:
	var bag: Inventory = Inventory.new()
	assert_true(bag.add_id("red_potion", 150))
	assert_eq(bag.count("red_potion"), 150)
	assert_eq(bag.free_slots("use"), 22)
	assert_true(bag.add_id("wooden_sword", 24))
	assert_false(bag.add_id("wooden_sword"), "equip tab is full")
	assert_eq(bag.count("wooden_sword"), 24)
	assert_true(bag.remove("red_potion", 120))
	assert_false(bag.remove("red_potion", 31))
	assert_eq(bag.count("red_potion"), 30)


func test_full_stacks_leave_no_room() -> void:
	var bag: Inventory = Inventory.new()
	assert_true(bag.add_id("moss_clump", 2350))
	assert_true(bag.can_add("moss_clump", 50))
	assert_false(bag.can_add("moss_clump", 51))
	assert_false(bag.can_add("coal_lump"))


func test_expand_is_capped() -> void:
	var bag: Inventory = Inventory.new()
	bag.expand("misc", 500)
	assert_eq(bag.slots("misc").size(), Inventory.MAX_SLOTS)


func test_drop_rates_match_table() -> void:
	var table: Dictionary = {"coins": [5, 10], "coin_chance": 1.0, "items": [{"id": "moss_clump", "chance": 0.3}]}
	var drops: int = 0
	for i: int in 5000:
		var result: Dictionary = Loot.roll(table, rng)
		assert_between(int(result["coins"]), 5, 10)
		drops += (result["items"] as Array).size()
	assert_almost_eq(drops / 5000.0, 0.3, 0.03)


func test_boss_pools_always_pay_out() -> void:
	for i: int in 50:
		var ids: Array = []
		for entry: Dictionary in Loot.roll(DB.drops["grandmother_oak"], rng)["items"]:
			ids.append(entry["id"])
		var unique: Array = ["root_cleaver", "oakheart_staff", "heartwood_bow", "thorn_claw"]
		assert_true(ids.any(func(id: String) -> bool: return id in unique))


func _odds(scroll_id: String, mode: String, charm: bool) -> Dictionary:
	var counts: Dictionary = {}
	var scroll: Dictionary = DB.item(scroll_id)
	var rules: DifficultyRules = DifficultyRules.load_mode(mode)
	for i: int in 6000:
		var item: Dictionary = ItemFactory.create("iron_sword")
		var result: ScrollSystem.Result = ScrollSystem.apply(scroll, item, rules, charm, rng)
		counts[result] = int(counts.get(result, 0)) + 1
		assert_eq(int(item["slots"]), 6, "every attempt uses a slot")
	return counts


func test_scroll_odds_relaxed_never_destroys() -> void:
	var counts: Dictionary = _odds("weapon_scroll_60", "relaxed", false)
	assert_almost_eq(counts[ScrollSystem.Result.SUCCESS] / 6000.0, 0.6, 0.02)
	assert_false(counts.has(ScrollSystem.Result.DESTROYED))


func test_scroll_odds_classic_can_destroy() -> void:
	var counts: Dictionary = _odds("weapon_scroll_60", "classic", false)
	assert_almost_eq(counts[ScrollSystem.Result.DESTROYED] / 6000.0, 0.4 * 0.25, 0.015)
	assert_false(_odds("weapon_scroll_100", "classic", false).has(ScrollSystem.Result.DESTROYED))


func test_charm_protects() -> void:
	var counts: Dictionary = _odds("weapon_scroll_10", "hardcore", true)
	assert_false(counts.has(ScrollSystem.Result.DESTROYED))
	assert_true(counts.has(ScrollSystem.Result.PROTECTED))


func test_scroll_targets_and_clean_slate() -> void:
	var rules: DifficultyRules = DifficultyRules.load_mode("relaxed")
	var sword: Dictionary = ItemFactory.create("iron_sword")
	var slate: Dictionary = DB.item("clean_slate_scroll")
	assert_eq(ScrollSystem.apply(DB.item("shoe_scroll_60"), sword, rules, false, rng), ScrollSystem.Result.INVALID)
	assert_false(ScrollSystem.can_apply(slate, sword), "nothing to restore yet")
	sword["slots"] = 0
	assert_false(ScrollSystem.can_apply(DB.item("weapon_scroll_60"), sword))
	while int(sword["slots"]) == 0:
		assert_ne(ScrollSystem.apply(slate, sword, rules, false, rng), ScrollSystem.Result.INVALID)
	assert_eq(int(sword["slots"]), 1)


func test_scroll_bonus_reaches_stats() -> void:
	var sword: Dictionary = ItemFactory.create("iron_sword")
	ScrollSystem.apply(DB.item("weapon_scroll_100"), sword, DifficultyRules.load_mode("relaxed"), false, rng)
	assert_eq(int(ItemFactory.total_stats(sword)["wa"]), 33)
	assert_eq(ItemFactory.display_name(sword), "Iron Sword (+1)")
	assert_eq(int(DB.item("iron_sword")["stats"]["wa"]), 32, "shared definition is untouched")
