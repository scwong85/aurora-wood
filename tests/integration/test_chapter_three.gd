extends WorldTest
## Fields, companions, the mount and gear sets.


func test_field_keeps_striking_and_heals_the_hero() -> void:
	await start("orchard_path", "spellweaver", 60)
	clear_monsters()
	assert_true(Game.hero.advance_job("cleric"))
	assert_true(Game.hero.advance_job("lightbringer"))
	Game.hero.stats["dex"] = 400
	Game.hero.skills["hallowed_ground"] = 20
	Game.hero.mp = 900
	Events.stats_changed.emit()
	var monster: Monster = await _target("clay_golem", 60.0)
	monster.def = monster.def.duplicate()
	monster.hp = 100000000
	Game.hero.hp = 100
	assert_true(SkillCaster.cast(player, "hallowed_ground"))
	await wait_physics_frames(70)
	var early: int = monster.hp
	assert_lt(early, 100000000)
	assert_gt(Game.hero.hp, 100)
	await wait_physics_frames(130)
	assert_lt(monster.hp, early, "it struck again")
	await wait_physics_frames(700)
	assert_eq(world._fx.get_children().filter(func(n: Node) -> bool: return n is SkillField).size(), 0, "it ends")


func test_companion_fights_follows_and_leaves() -> void:
	await start("orchard_path", "vanguard", 60)
	clear_monsters()
	Game.hero.advance_job("lancer")
	Game.hero.advance_job("dragoon")
	Game.hero.stats["dex"] = 400
	Game.hero.skills["call_wyvern"] = 1
	Game.hero.mp = 900
	Events.stats_changed.emit()
	assert_true(SkillCaster.cast(player, "call_wyvern"))
	var wyvern: Companion = world._companion
	assert_not_null(wyvern)
	var monster: Monster = await _target("clay_golem", 200.0)
	monster.hp = 100000000
	await wait_physics_frames(200)
	assert_lt(monster.hp, 100000000, "the wyvern shot it")
	world._load("hearthwick", "")
	await wait_physics_frames(60)
	assert_true(is_instance_valid(wyvern), "it comes along to the next map")
	assert_lt(wyvern.position.distance_to(player.global_position), 160.0)
	Game.hero.buffs.erase("call_wyvern")
	await wait_physics_frames(3)
	assert_false(is_instance_valid(wyvern))


func test_mount_is_faster_and_never_fights() -> void:
	await start("orchard_path", "vanguard", 60)
	clear_monsters()
	assert_false(player.mounted)
	await tap("mount")
	assert_false(player.mounted, "needs the whistle")
	Game.hero.inventory.add_id(Player.MOUNT_ITEM)
	var from: float = player.global_position.x
	await hold("move_right", 1.0)
	var walked: float = player.global_position.x - from
	await tap("mount")
	assert_true(player.mounted)
	from = player.global_position.x
	await hold("move_right", 1.0)
	assert_gt(player.global_position.x - from, walked * 1.4)
	await tap("attack")
	assert_false(player.mounted, "attacking dismounts")
	await wait_physics_frames(60)
	assert_true(Game.use_item(Player.MOUNT_ITEM))
	assert_true(player.mounted, "the item works like the key")
	assert_eq(Game.hero.inventory.count(Player.MOUNT_ITEM), 1, "and is not used up")
	player.invulnerable = 0.0
	while not player.hurt({"accuracy": 9999}, 50.0, 0.0):
		player.invulnerable = 0.0
	assert_false(player.mounted, "a hit dismounts")
	await wait_physics_frames(60)
	player.toggle_mount()
	world._load("hearthwick", "")
	await wait_physics_frames(5)
	assert_true(player.mounted, "still riding in the next map")


func test_set_bonus_steps() -> void:
	await start("hearthwick", "vanguard", 60)
	var hero: CharacterData = Game.hero
	hero.equipment["shoes"] = ItemFactory.create("sunweave_boots")
	var one: Dictionary = hero.derived()
	assert_eq(hero.set_counts(), {"sunweave": 1})
	hero.equipment["gloves"] = ItemFactory.create("sunweave_gloves")
	var bare: Dictionary = DB.sets["sunweave"]["bonus"]
	DB.sets["sunweave"]["bonus"] = {}
	var without: Dictionary = hero.derived()
	DB.sets["sunweave"]["bonus"] = bare
	assert_eq(int(hero.derived()["max_hp"]) - int(without["max_hp"]), 250)
	assert_gt(int(hero.derived()["max_hp"]), int(one["max_hp"]))
	assert_string_contains(ItemFactory.describe_set("sunweave"), "Sunweave Set  2/9")
	assert_string_contains(ItemFactory.describe_set("sunweave"), "2 pieces (on)")
