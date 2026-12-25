extends PlaystyleTest
## Windhover, a sample job for test heroes: dash through enemies for Wind, change stance, and send slashes back.


func _wind() -> WindStyle:
	return player.style as WindStyle


func _open() -> void:
	_cast("turn_the_wind")
	player.attack_lock = 0.0


func test_only_test_heroes_may_choose_it() -> void:
	var hero: CharacterData = CharacterData.create("Testa", "relaxed")
	TestBench.rebuild(hero, "shade", 30, false, false)
	assert_eq(hero.jobs_ahead(), ["nightblade", "duelist"])
	hero.flags[TestBench.FLAG] = true
	assert_true("windhover" in hero.jobs_ahead())
	TestBench.rebuild(hero, "windhover", 60, true, true)
	assert_eq(hero.class_id, "windhover")
	assert_eq(hero.jobs_ahead(), [])
	assert_between(DB.skills_for("windhover").size(), 8, 12)


func test_a_dash_goes_through_everybody_and_gives_wind_for_each() -> void:
	await _hero("windhover")
	var crowd: Array = [_dummy(50.0), _dummy(100.0), _dummy(140.0)]
	_cast("windcut")
	await wait_physics_frames(40)
	for monster: Monster in crowd:
		assert_gt(player.global_position.x, monster.global_position.x, "past it")
		assert_gt(_loss(monster), 0)
	assert_eq(player.gauge.value, 3)


func test_holding_the_key_goes_back_and_forth() -> void:
	await _hero("windhover")
	var monster: Monster = _dummy(60.0)
	Game.hero.skill_keys[0] = "windcut"
	Game.hero.mp = 9999
	var sides: Dictionary = {}
	Input.action_press("skill_1")
	for i: int in 100:
		await wait_physics_frames(1)
		if absf(player.global_position.x - monster.global_position.x) > 30.0:
			sides[player.global_position.x > monster.global_position.x] = true
		sides[player.facing] = true
	Input.action_release("skill_1")
	assert_eq(sides.size(), 4, "both sides, both ways")
	assert_gt(player.gauge.value, 1)
	assert_lt(absf(player.global_position.x - monster.global_position.x), 200.0, "stays with it")


func test_a_dash_stops_at_a_ledge() -> void:
	await _hero("windhover")
	var ledge: Array = Game.world.map.def["platforms"][0]  # x, y and width in tiles
	player.place(Vector2((float(ledge[0]) + float(ledge[2])) * 32.0 - 30.0, float(ledge[1]) * 32.0))
	await wait_physics_frames(6)
	assert_true(player.is_on_floor())
	var high: float = player.global_position.y
	_cast("windcut")
	await wait_physics_frames(40)
	assert_almost_eq(player.global_position.y, high, 2.0)


func test_hover_sends_slashes_and_spends_wind() -> void:
	await _hero("windhover")
	_open()
	assert_true(_wind().open)
	assert_string_contains(_wind().note(), "Hover")
	player.gauge.gain(1)
	var near: Monster = _dummy(120.0)
	var far: Monster = _dummy(320.0)
	var start_x: float = player.global_position.x
	_cast("windcut")
	await wait_physics_frames(60)
	assert_almost_eq(player.global_position.x, start_x, 3.0, "stays where it is")
	assert_gt(_loss(near), 0)
	assert_gt(_loss(far), 0, "flies through the whole line")
	assert_eq(player.gauge.value, 0)
	var strong: int = _loss(far)
	_cast("windcut")
	await wait_physics_frames(60)
	assert_eq(_loss(far), strong, "without Wind it does not reach that far")


func test_plain_attacks_fly_in_hover() -> void:
	await _hero("windhover")
	var monster: Monster = _dummy(170.0)
	SkillCaster.basic_attack(player)
	await wait_physics_frames(40)
	assert_eq(_loss(monster), 0)
	_open()
	SkillCaster.basic_attack(player)
	await wait_physics_frames(40)
	assert_gt(_loss(monster), 0)


func test_turning_with_full_wind_cuts_all_around() -> void:
	await _hero("windhover")
	var monster: Monster = _dummy(-90.0)
	_cast("turn_the_wind")
	await wait_physics_frames(20)
	assert_eq(_loss(monster), 0, "only a change of stance")
	player.gauge.gain(9)
	_cast("turn_the_wind")
	assert_lt(player.attack_lock, 0.2, "over in a moment")
	await wait_physics_frames(20)
	assert_gt(_loss(monster), 0)
	assert_eq(player.gauge.value, player.gauge.most() - WindStyle.TURN_COST, "the rest is for slashes")


func test_slashes_bring_the_next_dash_closer() -> void:
	await _hero("windhover")
	_open()
	for at: float in [80.0, 130.0, 180.0]:
		_dummy(at)
	player.gauge.gain(1)
	_cast("windcut")
	player.cooldowns["slipstream"] = 3.0
	await wait_physics_frames(30)
	assert_lt(float(player.cooldowns["slipstream"]), 3.0 - 0.5 - 3 * WindStyle.QUICKER + 0.1)
	player.gauge.spend()
	_cast("slipstream")
	assert_eq(player.gauge.value, 1)
	assert_gt(player.invulnerable, 0.3)


func test_crossing_gale_hits_three_times_close_by() -> void:
	await _hero("windhover")
	player.gauge.gain(5)
	var close: Monster = _dummy(40.0)
	_cast("crossing_gale")
	assert_eq(player.gauge.value, 0, "spends it all")
	await wait_physics_frames(60)
	var three: int = _loss(close)
	close.free()
	var one: Monster = _dummy(300.0)
	player.gauge.gain(5)
	_cast("crossing_gale")
	await wait_physics_frames(70)
	assert_gt(_loss(one), 0)
	assert_gt(three, _loss(one) * 2)


func test_the_dagger_becomes_the_vane() -> void:
	await _hero("windhover")
	var blade: GearSprite = player.doll._sprites["weapon"]
	await wait_physics_frames(2)
	assert_string_ends_with(blade.texture.resource_path, "vane_1.png")
	_open()
	await wait_physics_frames(2)
	assert_string_ends_with(blade.texture.resource_path, "vane_2.png")
	player.refresh_look()
	assert_string_ends_with(blade.texture.resource_path, "vane_2.png")
	TestBench.rebuild(Game.hero, "duelist", 60, true, true)
	Events.inventory_changed.emit()
	await wait_physics_frames(3)
	assert_false(blade.texture.resource_path.contains("vane"))
	assert_eq(WindStyle.blade_for("windhover", {"weapon_type": "claw"}, false), "")


func test_hovering_falls_slowly_while_cutting() -> void:
	await _hero("windhover")
	_open()
	player.place(MapData.feet(28, 20) - Vector2(0, 160))
	_cast("windcut")
	await wait_physics_frames(14)
	assert_lt(player.velocity.y, 130.0)
