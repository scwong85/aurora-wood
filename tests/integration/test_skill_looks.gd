extends WorldTest
## Effects may delay or spread out hits, but must never change what a skill does.


func after_each() -> void:
	Settings.set_value("full_effects", true)
	await super()


func _sword_saint() -> void:
	await start("orchard_path")
	TestBench.rebuild(Game.hero, "sword_saint", 75, true, true)
	Game.hero.stats["dex"] = 9999
	Events.stats_changed.emit()
	clear_monsters()


func _dummy(offset: float) -> Monster:
	var monster: Monster = world.spawn_monster("clay_golem", player.global_position + Vector2(offset, 0))
	monster.hp = 100000000
	monster.set_physics_process(false)
	return monster


## Every skill whose hits are delayed or spread out, for every fourth job and the jobs before it.
func test_spread_hits_all_land() -> void:
	await _sword_saint()
	var done: Dictionary = {}
	for job: String in DB.classes:
		if int(DB.classes[job]["tier"]) != 4:
			continue
		TestBench.rebuild(Game.hero, job, 100, true, true)
		for id: String in Game.hero.skills:
			if DB.skills[id].get("kind", "") == "dance":
				continue  # moves from one enemy to the next; see test_fourth_jobs
			if DB.skills[id]["type"] == "passive" or id == "featherstep":
				continue  # the arrow of Featherstep waits for an enemy; see test_fletcher
			var look: Dictionary = DB.effects.get(id, {})
			if done.has(id) or not (look.has("spread") or look.has("linger")) or not DB.skills[id].has("hits"):
				continue
			done[id] = true
			await _count_hits(id, float(look.get("spread", 0.0)) > 0.0)
	assert_gt(done.size(), 20)


func _count_hits(id: String, apart: bool) -> void:
	player.place(MapData.feet(20, 20))
	player.facing = 1
	player.attack_lock = 0.0
	await wait_physics_frames(2)
	var monster: Monster = _dummy(60.0)
	var numbers: int = 0
	Game.hero.mp = 9999
	Game.hero.stats["dex"] = 9999
	if DB.skills[id]["type"] == "stance" or DB.skills[id].get("kind", "") == "release":
		player.gauge.gain(99)  # the cut of a turn needs full Wind
	assert_true(SkillCaster.cast(player, id, true), id)
	for pet: Variant in player.pack.pets.values():
		(pet as Pet)._wait = 99.0  # only the skill's own hits count
	var last: int = monster.hp
	for i: int in 150:
		await wait_physics_frames(1)
		if monster.hp < last:
			numbers += 1
			last = monster.hp
	assert_gte(numbers, int(DB.skills[id]["hits"]) if apart else 1, id + " lands every hit")
	monster.free()


func test_ground_effects_use_the_ledge_the_hero_stands_on() -> void:
	await _sword_saint()
	var ledge: Vector2 = Vector2(MapData.feet(12, 20).x, 18.0 * 32.0)
	assert_almost_eq(world.ground_below(ledge).y, ledge.y, 1.0, "on a ledge")
	assert_almost_eq(world.ground_below(ledge - Vector2(0, 60)).y, ledge.y, 1.0, "in the air above it")


func test_monster_dying_mid_combo_is_safe() -> void:
	await _sword_saint()
	var monster: Monster = _dummy(50.0)
	monster.hp = 1
	assert_true(SkillCaster.cast(player, "perfect_draw", true))
	await wait_physics_frames(130)
	assert_true(not is_instance_valid(monster) or not monster.is_hittable())


func test_freeze_always_ends_and_reduced_setting_skips_it() -> void:
	await _sword_saint()
	world.freeze(0.05)
	assert_lt(Engine.time_scale, 1.0)
	await get_tree().create_timer(0.15, true, false, true).timeout
	assert_eq(Engine.time_scale, 1.0)
	Settings.set_value("full_effects", false)
	world.freeze(0.05)
	assert_eq(Engine.time_scale, 1.0)
	Settings.set_value("full_effects", true)
	world.freeze(5.0)
	world.free()
	assert_eq(Engine.time_scale, 1.0, "leaving the map ends a freeze")


func test_warnings_draw_above_effects() -> void:
	await _sword_saint()
	for layers: Dictionary in DB.effects.values():
		for part: String in ["cast", "strike", "finish", "field"]:
			for layer: Dictionary in layers.get(part, []):
				assert_lt(int(layer.get("z", 0)), 5)


func test_basic_attacks_form_a_combo() -> void:
	await _sword_saint()
	assert_eq([player.combo_step(3), player.combo_step(3), player.combo_step(3), player.combo_step(3)], [0, 1, 2, 0])


func test_loot_never_reloads_the_hero_and_art_is_ready() -> void:
	await _sword_saint()
	Events.inventory_changed.emit()  # puts on the test hero's gear
	var weapon: GearSprite = player.doll._sprites["weapon"]
	var paint: Material = weapon.material
	Events.inventory_changed.emit()
	assert_same(weapon.material, paint, "picking something up must not dress the hero again")
	for spawn: Dictionary in world.map.def["spawns"]:
		var look: String = str(DB.monsters[spawn["monster"]].get("sprite", spawn["monster"]))
		assert_true(ResourceLoader.has_cached(Monster.DIR + look + ".png"), look)
	assert_true(ResourceLoader.has_cached(Projectile.DIR + "star.png"))
