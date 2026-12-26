extends PlaystyleTest
## The Windhover line: dash through enemies for Wind, change stance, and send slashes back.


func _wind() -> WindStyle:
	return player.style as WindStyle


func _open() -> void:
	_cast("turn_the_wind")
	player.attack_lock = 0.0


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
	assert_string_contains(_wind().note(), "HOVER")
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


func _around() -> Array:
	return player.doll._around.get_children().filter(func(layer: Fx) -> bool: return not layer.ending).map(func(layer: Fx) -> String: return str(layer.recipe["shape"]))


func test_each_stance_has_its_own_aura_and_colour() -> void:
	await _hero("windhover")
	await wait_physics_frames(2)
	assert_true("wind" in _around() and not "vane" in _around())
	var folded: Color = player.style.tone()
	_open()
	await wait_physics_frames(2)
	assert_true("vane" in _around() and not "wind" in _around())
	assert_ne(player.style.tone(), folded)
	TestBench.rebuild(Game.hero, "duelist", 60, true, true)
	Events.stats_changed.emit()
	await wait_physics_frames(3)
	assert_eq(_around(), [], "other jobs have none")


func test_friends_see_the_stance() -> void:
	await _hero("skyreaver", 100)
	_open()
	var friend: Ally = Ally.new()
	add_child_autofree(friend)
	friend.dress({"name": "Fern", "level": 100, "title": "", "class": "skyreaver", "look": {}, "gear": {"weapon": "dawnwood_dagger"}, "costume": {}})
	assert_string_ends_with(friend.doll._sprites["weapon"].texture.resource_path, "vane_1.png")
	friend.hear_move(Ally.report(player))
	assert_string_ends_with(friend.doll._sprites["weapon"].texture.resource_path, "vane_2.png")
	assert_eq(friend.doll._stance, "stance:hover")


# --- Galewing ---------------------------------------------------------------------------------

func test_every_cut_of_a_galewing_lands_twice() -> void:
	await _hero("galewing")
	var monster: Monster = _dummy(60.0)
	_cast("galecut")
	await wait_physics_frames(24)
	var first: int = _loss(monster)
	assert_gt(first, 0)
	assert_eq(player.gauge.value, 1)
	await wait_physics_frames(26)
	assert_gt(_loss(monster), first, "after a dash")
	assert_eq(player.gauge.value, 1, "the echo gives no Wind")
	monster.free()
	_open()
	player.gauge.gain(1)
	var far: Monster = _dummy(200.0)
	_cast("galecut")
	var falls: Dictionary = {}
	for i: int in 70:
		await wait_physics_frames(1)
		falls[_loss(far)] = true
	assert_gt(falls.size(), 5, "four hits and the echo")


func test_a_turn_strengthens_the_next_skill() -> void:
	await _hero("galewing")
	var power: float = 1.0 + float(Game.stats()["turn_power"]) / 100.0
	assert_gt(power, 1.3)
	_open()
	var spec: Dictionary = SkillCaster.spec_for(DB.skills["crossing_gale"], 1)
	var plain: float = float(spec["percent"])
	player.style.prepare(spec)
	assert_almost_eq(float(spec["percent"]), plain * power, 0.1)
	spec = SkillCaster.spec_for(DB.skills["crossing_gale"], 1)
	player.style.prepare(spec)
	assert_almost_eq(float(spec["percent"]), plain, 0.1, "only one")


func test_updraft_lifts_the_hero_and_gives_wind() -> void:
	await _hero("galewing")
	var monster: Monster = _dummy(50.0)
	var ground: float = player.global_position.y
	_cast("updraft")
	var top: float = ground
	for i: int in 45:
		await wait_physics_frames(1)
		top = minf(top, player.global_position.y)
	assert_lt(top, ground - 70.0)
	assert_gt(_loss(monster), 0)
	assert_eq(player.gauge.value, 2)


func test_storm_front_is_another_skill_in_each_stance() -> void:
	await _hero("galewing")
	var near: Monster = _dummy(60.0)
	_cast("storm_front")
	await wait_physics_frames(18)
	assert_true(player.style.busy())
	assert_false(player.hurt(near.def, 500.0, 0.0, false, near), "nobody can touch it")
	var ways: Dictionary = {}
	for i: int in 50:
		await wait_physics_frames(1)
		ways[player.facing] = true
	assert_false(player.style.busy())
	assert_eq(ways.size(), 2, "there and back")
	var stoop: int = _loss(near)
	assert_gt(stoop, 0)
	near.free()
	player.place(MapData.feet(20, 20))
	await wait_physics_frames(5)
	_open()
	var far: Monster = _dummy(420.0)
	var high: Monster = _dummy(200.0)
	high.global_position.y -= 90.0
	var x: float = player.global_position.x
	_cast("storm_front")
	await wait_physics_frames(110)
	assert_almost_eq(player.global_position.x, x, 3.0)
	assert_gt(_loss(high), 0, "as tall as a house")
	assert_between(float(_loss(far)) / stoop, 0.5, 2.0, "both are worth the same")


# --- Skyreaver --------------------------------------------------------------------------------

func test_the_windmate_looks_where_the_hero_looks() -> void:
	await _hero("skyreaver", 100)
	Game.hero.skills["windmate"] = 5
	player.facing = -1
	_cast("windmate")
	await wait_process_frames(3)
	var auras: BuffAuras = player.find_children("*", "BuffAuras", false, false)[0]
	var falcon: Fx = auras._shown["windmate"][0]
	for way: int in [-1, 1, -1]:
		player.facing = way
		await wait_process_frames(2)
		assert_eq(signf(falcon.scale.x), float(way), "it faces the same way")
		assert_eq(signf(falcon.position.x), float(-way), "and sits on the shoulder behind")


func test_the_windmate_takes_the_other_stance() -> void:
	await _hero("skyreaver", 100)
	Game.hero.skills["windmate"] = 5
	_cast("windmate")
	assert_true(Game.hero.buffs.has("windmate"))
	var behind: Monster = _dummy(-200.0)
	var near: Monster = _dummy(50.0)
	_cast("windcut")
	await wait_physics_frames(50)
	assert_gt(_loss(near), 0)
	near.free()
	behind.free()
	player.place(MapData.feet(20, 20))
	await wait_physics_frames(4)
	_open()
	player.gauge.spend()
	var beside: Monster = _dummy(100.0)
	var specs: int = player.gauge.value
	_cast("windcut")
	await wait_physics_frames(50)
	assert_gt(_loss(beside), 0)
	assert_eq(player.gauge.value, specs + 1, "its dive brings one Wind")


func test_open_sky_holds_both_stances() -> void:
	await _hero("skyreaver", 100)
	Game.hero.skills["open_sky"] = 5
	Events.stats_changed.emit()
	_dummy(80.0)
	_cast("open_sky")
	await wait_physics_frames(100)
	assert_gt(_wind().both, 4.0)
	assert_eq(player.doll._stance, "stance:both")
	assert_eq(player.gauge.value, player.gauge.most())
	var far: Monster = _dummy(330.0)
	var before: int = _loss(far)
	var x: float = player.global_position.x
	_cast("skycut")
	await wait_physics_frames(50)
	assert_gt(player.global_position.x, x + 60.0, "dashes")
	assert_gt(_loss(far), before, "and flies")
	assert_eq(player.gauge.value, player.gauge.most(), "for free")
	_wind().both = 0.01
	await wait_physics_frames(3)
	assert_eq(player.doll._stance, "stance:stoop")


func test_ever_aloft_gives_wind_back() -> void:
	await _hero("skyreaver", 100)
	Game.hero.skills["ever_aloft"] = 5
	Events.stats_changed.emit()
	assert_eq(player.gauge.most(), 7)
	_dummy(60.0)
	_dummy(-60.0)
	player.gauge.gain(9)
	_cast("turn_the_wind")
	await wait_physics_frames(15)
	assert_eq(player.gauge.value, 7)


func test_the_weathervane_set_keeps_wind() -> void:
	await _hero("skyreaver", 100)
	TestBench.wear_class_set(Game.hero)
	Game.mark_dirty()
	assert_eq(int(Game.stats()["wind_luck"]), 40)
	_open()
	var kept: int = 0
	for i: int in 200:
		player.gauge.gain(9)
		player.style.prepare(SkillCaster.spec_for(DB.skills["skycut"], 1))
		kept += int(player.gauge.value == player.gauge.most())
	assert_between(kept, 50, 110)
