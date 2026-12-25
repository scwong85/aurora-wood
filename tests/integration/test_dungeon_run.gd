extends WorldTest
## Walking through a whole run of the Shifting Wood.

var ui: GameUi = null


func after_each() -> void:
	if is_instance_valid(ui):
		ui.free()
	await super()
	DungeonRun.close()


func _enter(step: String, level: int, run_seed: int = 3) -> void:
	await start("hearthwick", "vanguard", level)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	world.enter_dungeon(DungeonRun.create(step, level, 1, run_seed))
	await wait_physics_frames(60)


func _slay_all() -> void:
	for i: int in 200:
		player.invulnerable = 1.0
		for monster: Monster in world.monsters().duplicate():
			if monster.is_hittable():
				monster.take_hit({"miss": false, "crit": false, "damage": 99999999}, 1)
		await wait_physics_frames(4)
		if world.area.open:
			break
	await wait_physics_frames(40)


func test_a_whole_run_from_gate_to_chest() -> void:
	await _enter("near", 30)
	var run: DungeonRun = world.run
	var before: int = Game.hero.inventory.count("dream_dust")
	for i: int in run.areas.size():
		assert_eq(run.number, i)
		assert_eq(Game.hero.map_id, "deep:%d" % i)
		assert_gt(world.waiting(), 0)
		assert_false(world.area.open)
		await _slay_all()
		assert_true(world.area.open, "area %d opens" % i)
		if i < run.areas.size() - 1:
			var gate: Array = world.map.def["gate"]
			player.place(MapData.feet(gate[0], gate[1]))
			assert_true(world.interact(player))
			await wait_physics_frames(60)
	assert_true(run.cleared)
	assert_eq(int(Game.hero.flags["runs"]), 1)
	assert_false(Game.hero.flags.has("boss_old_tusker") or Game.hero.flags.has("boss_tidemother"), "bosses outside are not touched")
	var chest: DungeonChest = world.area.chest
	player.place(chest.global_position)
	await wait_physics_frames(3)
	assert_true(world.interact(player))
	assert_true(chest.opened)
	await wait_physics_frames(60)
	for drop: Drop in world.drops():
		drop.collect()
	assert_gt(Game.hero.inventory.count("dream_dust"), before)
	world.travel(Game.hero.town_id, "")
	await wait_physics_frames(40)
	assert_null(world.run)
	assert_false(DB.maps.has("deep:0"))


func test_falling_costs_a_revive_and_nothing_else() -> void:
	await _enter("near", 35)
	Game.hero.exp_points = 500
	Game.rules = DifficultyRules.load_mode("classic")
	for left: int in [2, 1, 0]:
		player.invulnerable = 0.0
		player._lose_hp(9999999, Color.RED)
		assert_true(player.dead)
		await wait_process_frames(110)
		assert_eq(ui._kind, "death")
		ui.close_all()
		world.stand_up()
		assert_eq(world.run.revives, left)
		assert_false(player.dead)
		await wait_physics_frames(5)
	assert_eq(Game.hero.exp_points, 500)
	Game.rules = DifficultyRules.load_mode("relaxed")


func test_a_saved_hero_wakes_up_in_town() -> void:
	await _enter("near", 30)
	assert_eq(CharacterData.from_dict(Game.hero.to_dict()).map_id, "hearthwick")


func test_windows_open_and_make_things() -> void:
	await _enter("near", 30)
	world.travel("hearthwick", "")
	await wait_physics_frames(40)
	ui._open_dialogue("gatekeeper_somni")
	ui.open_dungeon()
	await wait_process_frames(2)
	assert_true(ui._window is DungeonWindow)
	ui.open_crafting()
	Game.hero.coins = 999999
	for need: String in DB.recipes["honey_bun"]["needs"]:
		Game.hero.inventory.add_id(need, 20)
	var window: CraftWindow = ui._window
	window._open("potion")
	window._pick("honey_bun")
	window._make()
	assert_eq(Game.hero.inventory.count("honey_bun"), 3)
	Game.hero.inventory.add_id("crystal_mail")
	window._open("salvage")
	var index: int = Game.hero.inventory.slots("equip").find_custom(func(i: Dictionary) -> bool: return i.get("id", "") == "crystal_mail")
	window._take_apart(index)
	assert_eq(Game.hero.inventory.count("crystal_mail"), 1, "rare gear asks first")
	window._take_apart(index)
	assert_eq(Game.hero.inventory.count("crystal_mail"), 0)
	ui.close_all()


func test_test_heroes_stay_outside() -> void:
	await start("hearthwick", "vanguard", 40)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	Game.hero.flags[TestBench.FLAG] = true
	ui.open_dungeon()
	await wait_process_frames(2)
	assert_true(ui._window.find_children("*", "Button", true, false).all(func(button: Button) -> bool: return button.text != "Enter"))
	ui.close_all()
	world.enter_dungeon(DungeonRun.create("near", 40, 1, 3))
	world.enter_dungeon(Records.daily_run(Game.hero))
	await wait_physics_frames(60)
	assert_null(world.run)
	assert_eq(Game.hero.map_id, "hearthwick")


func test_a_party_leaves_test_heroes_behind() -> void:
	await start("hearthwick", "vanguard", 40)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	Party._on_joined(1, "", [2.0, 3.0], 1)
	for id: int in [2, 3]:
		Party.members[id] = Party.tidy({"name": "Pip", "level": 50, "ready": true, "test": id == 3})
	assert_eq(Party.coming(DungeonRun.steps()[0]), [2], "only the real hero")
	Game.hero.flags[TestBench.FLAG] = true
	Party.set_ready(true)
	assert_false(Party.members[1]["ready"])
	assert_true(Party.members[1]["test"], "friends are told")
	ui.open_party()
	await wait_process_frames(2)
	assert_true(ui._window.find_children("*", "Button", true, false).all(func(button: Button) -> bool: return button.text != "Choose a way"))
	Party.start("near", 1)
	Party._begin(2, "near", 1, 7, [2, 1])
	await wait_physics_frames(60)
	assert_null(world.run, "neither as the one who leads nor when a friend calls")
	Party.leave()
