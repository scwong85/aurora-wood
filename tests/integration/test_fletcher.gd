extends PlaystyleTest
## The Fletcher line: floating arrows, the three formations, Release, and wings made of the same arrows.


func _style() -> FeatherStyle:
	return player.style as FeatherStyle


func _form(formation: int) -> void:
	_style().formation = formation
	_style().last = formation


func _wings() -> void:
	player.gauge.gain(99)
	_cast("ascend")
	assert_true(_style().winged)


func test_each_job_has_more_arrows_and_starts_with_all() -> void:
	for row: Array in [["fletcher", 45, 6], ["arrowwing", 75, 8], ["seraph", 100, 12]]:
		await _hero(row[0], row[1])
		assert_eq(player.gauge.most(), row[2])
		assert_eq(player.gauge.value, row[2])
		var quiver: Quiver = _style()._quiver
		assert_eq(quiver.slots(), row[2], "one place for each arrow")
		assert_eq(quiver.count, row[2])
		world.free()


func test_formation_goes_round_and_a_direction_picks_one() -> void:
	await _hero("fletcher", 45)
	var seen: Array = [_style().formation]
	for i: int in 2:
		_cast("formation")
		seen.append(_style().formation)
	seen.sort()
	assert_eq(seen, [Quiver.HALO, Quiver.FAN, Quiver.SPEAR])
	_form(Quiver.FAN)
	Input.action_press("move_up")
	_cast("formation")
	Input.action_release("move_up")
	assert_eq(_style().formation, Quiver.HALO)
	Input.action_press("move_down")
	_cast("formation")
	Input.action_release("move_down")
	assert_eq(_style().formation, Quiver.SPEAR)
	assert_eq(_style().note(), "SPEAR")


func test_arrows_come_back_with_time_and_sooner_with_hits() -> void:
	await _hero("fletcher", 45)
	player.gauge.value = 0
	await wait_physics_frames(120)
	assert_eq(player.gauge.value, 1)
	player.gauge.value = 0
	_style()._growth = 0.0
	_dummy(100.0)
	for i: int in 3:
		_cast("twinflight")
		await wait_physics_frames(40)
	assert_gte(player.gauge.value, 2)


func test_the_halo_takes_one_hit_and_then_needs_a_while() -> void:
	await _hero("fletcher", 45)
	_form(Quiver.HALO)
	var monster: Monster = _dummy(300.0)
	Game.hero.stats["dex"] = 4
	Events.stats_changed.emit()
	var hp: int = Game.hero.hp
	assert_true(player.hurt(monster.def, 300.0, monster.global_position.x))
	assert_eq(Game.hero.hp, hp)
	assert_false(player.is_staggered(), "does not even flinch")
	assert_eq(player.gauge.value, 5)
	player.invulnerable = 0.0
	await wait_physics_frames(2)
	assert_true(player.hurt(monster.def, 300.0, monster.global_position.x))
	assert_lt(Game.hero.hp, hp)


func test_the_fan_shoots_along_and_the_spear_reaches_more() -> void:
	await _hero("fletcher", 45)
	_form(Quiver.FAN)
	var above: Monster = _dummy(90.0)
	above.position.y -= 130.0  # out of reach of the bow
	_cast("twinflight")
	await wait_physics_frames(50)
	assert_gt(_loss(above), 0, "a floating arrow finds it")
	above.free()
	for row: Array in [[Quiver.HALO, 5], [Quiver.SPEAR, 8]]:
		_form(row[0])
		var line: Array = range(9).map(func(i: int) -> Monster: return _dummy(80.0 + i * 24.0))
		_cast("twinflight")
		await wait_physics_frames(60)
		assert_eq(line.filter(func(m: Monster) -> bool: return _loss(m) > 0).size(), row[1])
		for monster: Monster in line:
			monster.free()


func test_release_belongs_to_the_formation() -> void:
	await _hero("fletcher", 45)
	_form(Quiver.HALO)
	var behind: Monster = _dummy(-90.0)
	var front: Monster = _dummy(90.0)
	_cast("release")
	await wait_physics_frames(50)
	assert_gt(_loss(behind), 0, "Halo: all around")
	assert_gt(_loss(front), 0)
	assert_lte(player.gauge.value, 1, "spent")
	behind.hp = 100000000
	front.hp = 100000000
	_form(Quiver.FAN)
	player.gauge.gain(99)
	_cast("release")
	await wait_physics_frames(70)
	assert_gt(_loss(behind), 0, "Fan: each arrow finds its own")
	assert_gt(_loss(front), 0)
	behind.hp = 100000000
	front.hp = 100000000
	_form(Quiver.SPEAR)
	player.gauge.gain(99)
	_cast("release")
	await wait_physics_frames(50)
	assert_eq(_loss(behind), 0, "Spear: straight ahead")
	assert_gt(_loss(front), 0)


func test_release_needs_an_arrow() -> void:
	await _hero("fletcher", 45)
	player.gauge.value = 0
	player.attack_lock = 0.0
	Game.hero.mp = 9999
	assert_false(SkillCaster.cast(player, "release"))
	assert_false(SkillCaster.cast(player, "ascend"), "wings need them all")


func test_wings_last_until_the_last_feather() -> void:
	await _hero("fletcher", 45)
	_wings()
	assert_eq(_style().note(), "Wings: FAN")
	var monster: Monster = _dummy(120.0)
	var shots: int = 0
	while _style().winged and shots < 30:
		_cast("twinflight")
		shots += 1
		await wait_physics_frames(30)
	assert_between(shots, 7, 12, "two shots for a feather, and one falls now and then")
	assert_gt(_loss(monster), 0)
	await wait_physics_frames(130)
	assert_gt(player.gauge.value, 0, "and the arrows come back")


func test_wings_jump_again_and_glide() -> void:
	await _hero("fletcher", 45)
	_wings()
	await wait_physics_frames(6)
	assert_false(player.is_on_floor())
	player.velocity.y = 200.0
	Input.action_press("jump")
	await wait_physics_frames(2)
	assert_lt(player.velocity.y, -200.0, "up again")
	Input.action_release("jump")
	await wait_physics_frames(2)
	player.velocity.y = 50.0
	Input.action_press("jump")
	await wait_physics_frames(2)
	assert_gt(player.velocity.y, 0.0, "only once")
	await wait_physics_frames(10)
	assert_between(player.velocity.y, 0.0, FeatherStyle.GLIDE_FALL + 35.0)  # gravity comes on top
	Input.action_release("jump")


func test_without_wings_there_is_no_second_jump() -> void:
	await _hero("fletcher", 45)
	player.place(player.global_position - Vector2(0, 200))
	await wait_physics_frames(12)
	Input.action_press("jump")
	await wait_physics_frames(2)
	Input.action_release("jump")
	assert_gt(player.velocity.y, 0.0)


func test_featherstep_leaves_an_arrow_that_waits() -> void:
	await _hero("fletcher", 45)
	var start: Vector2 = player.global_position
	_cast("featherstep")
	await wait_physics_frames(40)
	assert_gt(player.global_position.x, start.x + 100.0)
	assert_eq(_style()._traps.size(), 1)
	var monster: Monster = _dummy(start.x - player.global_position.x)
	await wait_physics_frames(20)
	assert_gt(_loss(monster), 0)
	assert_eq(_style()._traps.size(), 0)


func test_four_wings_hold_two_formations() -> void:
	await _hero("arrowwing", 75)
	_form(Quiver.SPEAR)
	_cast("formation")
	assert_false(_style().holds(Quiver.SPEAR), "not without wings")
	_wings()
	assert_true(_style().holds(Quiver.SPEAR))
	assert_true(_style().holds(Quiver.HALO))
	assert_eq(_style().note(), "Wings: HALO + SPEAR")
	var behind: Monster = _dummy(-90.0)
	var far: Monster = _dummy(330.0)
	_cast("release")
	await wait_physics_frames(60)
	assert_gt(_loss(behind), 0, "the ring")
	assert_gt(_loss(far), 0, "and the great arrow")
	assert_false(_style().winged, "all feathers are gone")


func test_prism_shot_breaks_in_three_with_arrows_around() -> void:
	await _hero("arrowwing", 75)
	_form(Quiver.HALO)
	var high: Monster = _dummy(300.0)
	high.position.y -= 48.0
	var ahead: Monster = _dummy(120.0)
	_cast("prism_shot")
	await wait_physics_frames(50)
	assert_gt(_loss(ahead), 0)
	assert_gt(_loss(high), 0)


func test_guardian_quill_is_a_shield() -> void:
	await _hero("arrowwing", 75)
	_form(Quiver.FAN)
	player.status.apply("poison", 5.0, 3)
	_cast("guardian_quill")
	assert_eq(player.gauge.value, 6)
	assert_false(player.status.has("poison"))
	var hp: int = Game.hero.hp
	assert_eq(player._spend_lent_shield(50), 0)
	assert_eq(Game.hero.hp, hp)
	assert_true(DB.skills["guardian_quill"].has("party"), "friends get a part of it")


func test_arrowfall_keeps_the_arrows_and_follows_the_formation() -> void:
	await _hero("arrowwing", 75)
	Game.hero.skills["arrowfall"] = 20
	for row: Array in [[Quiver.HALO, true, true], [Quiver.FAN, false, true], [Quiver.SPEAR, false, false]]:
		_form(row[0])
		player.gauge.gain(99)
		var behind: Monster = _dummy(-150.0)
		var near: Monster = _dummy(80.0)
		var far: Monster = _dummy(210.0)
		_cast("arrowfall")
		await wait_physics_frames(110)
		assert_eq(player.gauge.value, 8)
		assert_eq(_loss(behind) > 0, row[1], "behind %d" % row[0])
		assert_gt(_loss(near), 0, "near %d" % row[0])
		assert_eq(_loss(far) > 0, row[2], "far %d" % row[0])
		for monster: Monster in [behind, near, far]:
			monster.free()


func test_constellation_keeps_cutting() -> void:
	await _hero("seraph", 100)
	Game.hero.skills["constellation"] = 5
	var monster: Monster = _dummy(200.0)
	_cast("constellation")
	await wait_physics_frames(60)
	var first: int = _loss(monster)
	assert_gt(first, 0)
	await wait_physics_frames(60)
	assert_gt(_loss(monster), first)


func test_the_ultimate_gives_wings_and_all_arrows() -> void:
	await _hero("seraph", 100)
	Game.hero.skills["ten_thousand_feathers"] = 1
	player.gauge.value = 0
	var monster: Monster = _dummy(100.0)
	_cast("ten_thousand_feathers")
	await wait_physics_frames(40)
	assert_true(_style().winged)
	assert_eq(player.gauge.value, 12)
	await wait_physics_frames(120)
	assert_gt(_loss(monster), 0)


func test_everplume_keeps_a_good_shot_in_the_air() -> void:
	await _hero("seraph", 100)
	Game.hero.skills["everplume"] = 5
	_dummy(120.0)
	var left: Array[int] = []
	for hit: bool in [true, false]:
		_wings()
		_style()._wear = 0.0
		for i: int in 10:
			_cast("aurora_volley")
			if not hit:
				player.facing = -1
			await wait_physics_frames(30)
		left.append(player.gauge.value)
		_style()._fold()
	assert_gt(left[0], left[1] + 2)


func test_the_set_keeps_feathers() -> void:
	await _hero("seraph", 100)
	TestBench.wear_class_set(Game.hero)
	Events.stats_changed.emit()
	assert_eq(float(Game.stats()["feather_luck"]), 40.0)


func test_wings_are_gone_after_travel_and_with_another_job() -> void:
	await _hero("seraph", 100)
	_wings()
	TestBench.rebuild(Game.hero, "wildheart", 100, true, true)
	await wait_physics_frames(3)
	assert_false(player.style is FeatherStyle)
	assert_eq(player.get_children().filter(func(n: Node) -> bool: return n is Quiver and not n.is_queued_for_deletion()).size(), 0)


func test_friends_see_the_same_arrows() -> void:
	await _hero("arrowwing", 75)
	_form(Quiver.SPEAR)
	_cast("formation")
	_wings()
	player.gauge.value = 5
	var friend: Ally = Ally.new()
	world.add_child(friend)
	friend._job = "arrowwing"
	friend.hear_move(Ally.report(player))
	assert_not_null(friend._quiver)
	assert_true(friend._quiver.winged)
	assert_eq(friend._quiver.count, 5)
	assert_eq(friend._quiver.formation, Quiver.HALO)
	assert_eq(friend._quiver.second, Quiver.SPEAR)
	assert_false(friend.dead)
	friend._job = "wildwarden"
	friend.hear_move(Ally.report(player))
	assert_null(friend._quiver)


func test_a_test_hero_has_a_key_for_all_that_matters() -> void:
	for job: String in ["fletcher", "arrowwing", "seraph"]:
		await _hero(job, 100)
		for id: String in ["formation", "release", "ascend"]:
			assert_true(id in Game.hero.skill_keys, "%s %s" % [job, id])
		world.free()
