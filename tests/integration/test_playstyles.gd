extends PlaystyleTest
## What makes the first two job lines play differently: parrying and Edge, and the hunter's pack.


func _parry() -> void:
	player.cooldowns.clear()
	player.attack_lock = 0.0
	player.guard.safe = 0.0
	Game.hero.mp = 999
	assert_true(SkillCaster.cast(player, "parry"))


# --- Sword line -------------------------------------------------------------------------------

func test_parry_stops_the_hit_and_strikes_back() -> void:
	await _hero("blademaster", 45)
	var monster: Monster = _dummy(200.0)
	var full: int = Game.hero.hp
	_parry()
	assert_false(player.hurt(monster.def, 500.0, monster.global_position.x, false, monster))
	assert_eq(Game.hero.hp, full, "no harm")
	assert_eq(player.gauge.value, 1)
	assert_false(player.cooldowns.has("parry"), "a good parry can follow at once")
	assert_false(player.hurt(monster.def, 500.0, monster.global_position.x, false, monster), "safe for a moment")
	assert_eq(player.gauge.value, 1, "one attack fills Edge once")
	await wait_physics_frames(50)
	assert_true(player.hurt(monster.def, 500.0, monster.global_position.x, false, monster), "then the guard is down")


func test_touching_a_monster_can_be_parried_even_while_blinking() -> void:
	await _hero("blademaster", 45)
	var monster: Monster = _dummy(20.0)
	player.invulnerable = 1.0
	_parry()
	await wait_physics_frames(3)
	assert_eq(player.gauge.value, 1)
	assert_gt(_loss(monster), 0, "the counter hits")


func test_leaning_on_a_boss_does_not_make_parries_free() -> void:
	await _hero("sword_saint")
	var boss: Monster = _dummy(20.0)
	boss.def["boss"] = true
	_parry()
	await wait_physics_frames(3)
	assert_eq(player.gauge.value, 1)
	assert_true(player.cooldowns.has("parry"))
	boss.state = Monster.State.CHARGE
	_parry()
	await wait_physics_frames(3)
	assert_eq(player.gauge.value, 3, "its strike counts double")
	assert_false(player.cooldowns.has("parry"))


func test_a_late_or_early_parry_fails() -> void:
	await _hero("blademaster", 45)
	var monster: Monster = _dummy(300.0)
	_parry()
	await wait_physics_frames(35)
	assert_true(player.hurt(monster.def, 50.0, monster.global_position.x, false, monster))
	assert_true(player.cooldowns.has("parry"))


func test_heavy_attacks_give_double_edge_and_shots_fly_back() -> void:
	await _hero("sword_saint")
	var golem: Monster = _dummy(260.0)
	golem.state = Monster.State.CHARGE
	_parry()
	player.hurt(golem.def, 50.0, golem.global_position.x, false, golem)
	assert_eq(player.gauge.value, 2)
	golem.set_state(Monster.State.ROAM)
	await wait_physics_frames(40)
	golem.hp = 100000000
	_parry()
	world.shoot_from_monster(golem, golem.center().direction_to(player.center()), {"speed": 900, "range": 400, "tint": "ffffff"})
	await wait_physics_frames(20)
	assert_eq(player.gauge.value, 4)
	await wait_physics_frames(40)
	assert_gt(_loss(golem), 0, "its own shot came back")


func test_edge_has_a_limit_fades_and_feeds_skills() -> void:
	await _hero("sword_saint")
	player.gauge.gain(9)
	assert_eq(player.gauge.value, 5)
	assert_gt(float(player.combat_stats()["dmg_min"]), float(Game.stats()["dmg_min"]) * 1.1, "Blade Oath")
	Game.hero.skills["edge_cut"] = 10
	Game.hero.mp = 999
	assert_true(SkillCaster.cast(player, "edge_cut"))
	assert_eq(player.gauge.value, 0, "all spent")
	await wait_physics_frames(60)
	Game.hero.mp = 999
	player.gauge.gain(5)
	SkillCaster.cast(player, "perfect_draw")
	var quick: float = player.cooldowns["perfect_draw"]
	await wait_physics_frames(60)
	player.cooldowns.clear()
	Game.hero.mp = 999
	SkillCaster.cast(player, "perfect_draw")
	assert_almost_eq(float(player.cooldowns["perfect_draw"]) - quick, 3.0, 0.1)
	player.gauge.gain(1)
	for i: int in 13:
		player.gauge.tick(1.0)
	assert_eq(player.gauge.value, 0)


func test_edge_makes_a_cut_deeper() -> void:
	await _hero("sword_saint")
	var losses: Array[int] = []
	Game.hero.skills["blade_oath"] = 0
	Game.hero.skills["final_cut"] = 0
	Events.stats_changed.emit()
	for edge: int in [0, 5]:
		var monster: Monster = _dummy(50.0)
		var total: int = 0
		for i: int in 6:
			monster.hp = 100000000
			player.cooldowns.clear()
			player.attack_lock = 0.0
			player.gauge.value = edge
			Game.hero.mp = 999
			SkillCaster.cast(player, "edge_cut")
			await wait_physics_frames(40)
			total += _loss(monster)
		losses.append(total)
		monster.free()
	assert_gt(losses[1], losses[0] * 2)


func test_steel_mirror_parries_everything_while_it_lasts() -> void:
	await _hero("sword_saint")
	var monster: Monster = _dummy(20.0)
	Game.hero.mp = 999
	assert_true(SkillCaster.cast(player, "steel_mirror"))
	var full: int = Game.hero.hp
	await wait_physics_frames(100)
	assert_eq(player.gauge.value, 5)
	assert_gte(Game.hero.hp, full)
	assert_true(player.cooldowns.has("steel_mirror"))
	assert_gt(_loss(monster), 0)


func test_raising_the_guard_gives_up_the_swing() -> void:
	await _hero("blademaster", 45)
	var monster: Monster = _dummy(45.0)
	monster.modulate.a = 0.5  # harmless to touch
	Game.hero.skill_keys[0] = "parry"
	SkillCaster.basic_attack(player)
	Input.action_press("skill_1")
	await wait_physics_frames(2)
	assert_true(player.guard.is_up())
	await wait_physics_frames(60)
	assert_eq(_loss(monster), 0)


func test_the_sword_line_never_dashes() -> void:
	for job: String in ["vanguard", "blademaster", "sword_saint"]:
		for skill: Dictionary in DB.skills_for(job):
			assert_false(skill.has("dash"), str(skill["id"]))


# --- Hunter line --------------------------------------------------------------------------------

func test_pets_come_fight_and_follow() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	assert_eq(player.pack.pets.size(), 2)
	var wolf: Pet = player.pack.pet("wolf")
	var owl: Pet = player.pack.pet("owl")
	var monster: Monster = _dummy(260.0)
	await wait_physics_frames(150)
	assert_gt(_loss(monster), 0)
	assert_lt(wolf.position.distance_to(monster.position), 140.0, "the wolf went to it")
	monster.free()
	player.place(MapData.feet(45, 20))
	await wait_physics_frames(120)
	assert_lt(wolf.position.distance_to(player.position), 140.0)
	assert_lt(owl.position.distance_to(player.position), 160.0)
	world._load("hearthwick", "")
	await wait_physics_frames(90)
	assert_true(is_instance_valid(wolf), "they come along to the next map")
	assert_lt(wolf.position.distance_to(player.position), 140.0)
	TestBench.rebuild(Game.hero, "sword_saint", 60, true, true)
	await wait_physics_frames(30)
	assert_true(player.pack.pets.is_empty(), "another job has no pack")
	assert_false(is_instance_valid(wolf))


func test_the_wolf_climbs_to_where_the_hero_stands() -> void:
	await _hero("hunter", 45)
	await wait_physics_frames(20)
	var wolf: Pet = player.pack.pet("wolf")
	var high: Vector2 = Vector2.INF
	for spot: Vector2i in world.map.platform_cells():
		if absf(spot.y - 21.0) > 2.0 and world.map.surface_span(spot + Vector2i(0, 0)).y > 0.0:
			high = MapData.feet(spot.x, spot.y)
			break
	assert_ne(high, Vector2.INF)
	player.place(high)
	await wait_physics_frames(120)
	assert_almost_eq(wolf.position.y, player.position.y, 25.0)


func test_orders_change_how_the_pack_fights() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	var hunting: float = player.pack.strength()
	assert_true(SkillCaster.cast(player, "pack_order"))
	assert_eq(player.pack.order, Pack.GUARD)
	assert_lt(player.pack.strength(), hunting)
	var monster: Monster = _dummy(-320.0)
	await wait_physics_frames(120)
	assert_eq(_loss(monster), 0, "they stay close")
	Game.hero.hp = int(Game.stats()["max_hp"])
	var hits: Array[int] = []
	for order: String in [Pack.GUARD, Pack.HUNT]:
		player.pack.order = order
		player.invulnerable = 0.0
		var before: int = Game.hero.hp
		assert_true(player.hurt(monster.def, 1500.0, 0.0))
		hits.append(before - Game.hero.hp)
	assert_lt(hits[0], hits[1])


func test_a_marked_enemy_is_hunted_first_and_hurts_more() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	var near: Monster = _dummy(-100.0)
	var far: Monster = _dummy(270.0)
	player.pack.set_mark(far, 10.0, 25.0)
	assert_almost_eq(player.pack.damage_mult(far), 1.25, 0.001)
	assert_eq(player.pack.damage_mult(near), 1.0)
	await wait_physics_frames(150)
	assert_gt(_loss(far), _loss(near))
	far.free()
	await wait_physics_frames(5)
	assert_null(player.pack.marked())


func test_wolf_skills_land() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	for id: String in ["pounce", "howl"]:
		var monster: Monster = _dummy(200.0 if id == "pounce" else 40.0)
		for pet: Variant in player.pack.pets.values():
			(pet as Pet)._wait = 99.0
		player.attack_lock = 0.0
		Game.hero.mp = 999
		assert_true(SkillCaster.cast(player, id))
		await wait_physics_frames(70)
		assert_gt(_loss(monster), 0, id)
		monster.free()


func test_the_owl_brings_loot() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	var before: int = Game.hero.coins
	var drop: Drop = Drop.new()
	drop.qty = 7
	drop.launch(player.position, player.position + Vector2(240, 0))
	world._actors.add_child(drop)
	await wait_physics_frames(150)
	assert_eq(Game.hero.coins, before + 7)


func test_archers_with_a_pack_walk_while_shooting() -> void:
	await _hero("hunter", 45)
	var from: float = player.global_position.x
	Input.action_press("attack")
	Input.action_press("move_left")
	await wait_physics_frames(60)
	assert_lt(player.global_position.x, from - 50.0)
	assert_eq(player.doll.scale.x, 1.0, "still facing the enemy")


func test_wolf_trots_smoothly_behind_a_walking_hero() -> void:
	await _hero("wildwarden")
	await wait_physics_frames(20)
	var wolf: PetWolf = player.pack.pet("wolf")
	player.place(MapData.feet(5, 20))
	wolf.position = player.global_position - Vector2(50, 0)
	Input.action_press("move_right")
	await wait_physics_frames(45)
	var changes: int = 0
	var was: bool = wolf._sprite.frame >= 4
	var slowest: float = INF
	for i: int in 90:
		await wait_physics_frames(1)
		var runs: bool = wolf._sprite.frame >= 4
		changes += int(runs != was)
		was = runs
		slowest = minf(slowest, wolf._speed)
	assert_eq(changes, 0, "it never stops and starts")
	assert_gt(slowest, 80.0, "it keeps the hero's pace")
	Input.action_release("move_right")
	await wait_physics_frames(90)
	assert_lt(wolf._sprite.frame, 4, "it stands once the hero stands")
