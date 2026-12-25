extends WorldTest
## Chapter five: swimming, the seahorse and the two bosses of the shore.


func test_swimming() -> void:
	await start("sunken_lane", "vanguard", 45)
	clear_monsters()
	player.place(MapData.feet(86, 38))
	await wait_physics_frames(5)
	var ground: float = player.position.y
	assert_true(player.swims() and player.is_on_floor())
	# Held, the key goes on swimming: far higher than any jump.
	await hold("jump", 3.0)
	assert_lt(player.position.y, ground - 500.0)
	var top: float = player.position.y
	await wait_physics_frames(60)
	assert_lte(player.velocity.y, Player.WATER_FALL + 1.0, "sinking is slow")
	assert_gt(player.position.y, top)
	# So do quick presses.
	top = player.position.y
	for i: int in 6:
		await tap("jump")
		await wait_physics_frames(16)
	assert_lt(player.position.y, top)
	await hold("jump", 9.0)
	assert_gte(player.position.y, 55.0, "nobody leaves through the surface")


func test_nobody_swims_on_land() -> void:
	await start("low_tide_flats", "vanguard", 45)
	clear_monsters()
	var ground: float = player.position.y
	await hold("jump", 2.0)
	await wait_physics_frames(50)
	assert_almost_eq(player.position.y, ground, 1.0)


func test_each_mount_knows_its_place() -> void:
	await start("low_tide_flats", "vanguard", 45)
	clear_monsters()
	var bag: Inventory = Game.hero.inventory
	bag.add_id("pearl_bridle", 1)
	assert_false(player.toggle_mount(), "the seahorse stays in the water")
	bag.add_id("strider_whistle", 1)
	assert_true(player.toggle_mount())
	assert_eq(player._strider.get_meta("kind"), "sand_strider")
	await after_each()
	await start("sunken_lane", "vanguard", 45)
	clear_monsters()
	bag = Game.hero.inventory
	bag.add_id("strider_whistle", 1)
	assert_false(player.toggle_mount())
	bag.add_id("pearl_bridle", 1)
	await tap("mount")
	assert_true(player.mounted)
	assert_eq(player._strider.get_meta("kind"), "tide_seahorse")
	var from: float = player.position.x
	await hold("move_left", 1.0)
	assert_lt(player.position.x, from - 100.0)


func test_madame_nacre() -> void:
	var kinds: Dictionary = await run_boss("nacre_court", MapData.feet(42, 24))
	assert_true(kinds.has_all(["spout", "bubble", "tide", "shot"]), str(kinds))


func test_lethea() -> void:
	var kinds: Dictionary = await run_boss("turning_tide", MapData.feet(42, 28))
	assert_true(kinds.has_all(["geyser", "bubble", "tide", "shot"]), str(kinds))


## The chapter opens at 98 and its story leads from the town to the whale and back.
func test_the_story_of_the_shore() -> void:
	assert_eq(World.level_for("turning_tide"), 98)
	var hero: CharacterData = CharacterData.create("Testa", "relaxed")
	hero.level = 100
	var left: Array = DB.quests.keys().filter(func(id: String) -> bool:
		return DB.quests[id]["giver"] in ["keeper_marlo", "halla", "old_finn", "postmistress_quince", "sunny"] or DB.quests[id]["turn_in"] == "keeper_marlo")
	assert_eq(left.size(), 11)
	for id: String in DB.quests:
		if not id in left:
			hero.quests[id] = {"state": "done", "progress": []}
	while not left.is_empty():
		var open: Array = left.filter(func(id: String) -> bool: return QuestLog.is_available(hero, id))
		assert_gt(open.size(), 0, "stuck before %s" % [left])
		if open.is_empty():
			return
		for id: String in open:
			hero.quests[id] = {"state": "done", "progress": []}
			left.erase(id)
