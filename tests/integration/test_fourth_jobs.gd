extends PlaystyleTest
## What the fourth jobs add to each playstyle.


func _with(id: String, level: int = 5) -> void:
	Game.hero.skills[id] = level
	Events.stats_changed.emit()


func test_edge_grows_on_every_hit_and_past_five() -> void:
	await _hero("blade_sovereign", 100)
	_with("boundless_edge")
	assert_eq(player.gauge.most(), 8)
	_dummy(60.0)
	player.gauge.value = 0
	_cast("heaven_cleave")
	await wait_physics_frames(45)
	assert_eq(player.gauge.value, 1, "one Edge for a swing, however many hits")
	_with("royal_passage")
	player.place(MapData.feet(20, 20))
	_cast("royal_passage")
	await wait_physics_frames(60)
	assert_eq(player.gauge.value, 3)


func test_ultimates_fill_the_gauge_and_show_a_banner() -> void:
	await _hero("blade_sovereign", 100)
	_with("thousand_swords", 1)
	watch_signals(Events)
	_dummy(60.0)
	_cast("thousand_swords")
	await wait_physics_frames(40)
	assert_signal_emitted_with_parameters(Events, "ultimate_cast", ["thousand_swords"])
	assert_eq(player.gauge.value, player.gauge.most())
	assert_gt(float(player.cooldowns["thousand_swords"]), 50.0)


func test_banner_goes_away_by_itself() -> void:
	await _hero("blade_sovereign", 100)
	for full: bool in [true, false]:
		Settings.set_value("full_effects", full)
		var band: CutIn = CutIn.create(DB.skills["thousand_swords"])
		add_child(band)
		await wait_physics_frames(10)
		assert_eq((band.get_node("Title") as Label).text, "Thousand Swords")
		for i: int in 200:
			if not is_instance_valid(band):
				break
			await wait_physics_frames(1)
		assert_false(is_instance_valid(band))
	Settings.set_value("full_effects", true)


func test_every_dive_bounces_under_an_endless_sky() -> void:
	await _hero("wyrmlord", 100)
	_with("endless_sky")
	_dummy(20.0)
	_cast("heavenfall")
	var up: float = 0.0
	for i: int in 160:
		await wait_physics_frames(1)
		if not player.style.busy() and i > 16:
			up = minf(up, player.velocity.y)
	assert_lt(up, -400.0, "thrown back up")


func test_skyrend_keeps_the_hero_in_the_air() -> void:
	await _hero("wyrmlord", 100)
	_dummy(80.0)
	var least: float = INF
	for i: int in 4:
		_cast("skyrend")
		await wait_physics_frames(ceili(float(Game.stats()["attack_delay"]) * 63.0) + 1)
		if i > 0:
			least = minf(least, world.map.floor_below(player.global_position) - player.global_position.y)
	assert_gt(least, 10.0)


func test_mountain_king_keeps_more_pillars() -> void:
	await _hero("titan", 100)
	Game.hero.skills.erase("mountain_king")
	var style: EarthStyle = player.style
	assert_eq(style.most_pillars(), 5)
	_with("mountain_king")
	assert_eq(style.most_pillars(), 8)
	player.place(MapData.feet(20, 20))
	_cast("avalanche")
	await wait_physics_frames(40)
	assert_gte(style.standing().size(), 3)
	var far: Monster = _dummy(200.0)
	_with("worlds_end", 1)
	_cast("worlds_end")
	await wait_physics_frames(100)
	assert_eq(style.standing().size(), 0, "World's End takes them all")
	assert_gt(_loss(far), 0)


func test_white_fire_burns_the_caster_less() -> void:
	var lost: Array[int] = []
	for level: int in [0, 5]:
		await _hero("sunheart", 100)
		Game.hero.skills.erase("white_fire")
		if level > 0:
			_with("white_fire", level)
		Game.hero.full_heal()
		player.gauge.value = player.gauge.most()
		var before: int = Game.hero.hp
		_cast("solar_flare")
		lost.append(before - Game.hero.hp)
		await after_each()
	assert_lt(lost[1], lost[0] / 2.0)
	assert_gt(lost[1], 0)


func test_crown_lightning_freezes_and_shatters_by_itself() -> void:
	await _hero("stormcrown", 100)
	_with("splinters")
	var monster: Monster = _dummy(120.0)
	_cast("crown_lightning")
	await wait_physics_frames(40)
	assert_eq(FrostStyle.stacks(monster), 2, "one Chill for each hit")
	_cast("crown_lightning")
	await wait_physics_frames(40)
	player.cooldowns["skybreak"] = 6.0
	_cast("crown_lightning")
	await wait_physics_frames(40)
	assert_eq(player.gauge.value, 1, "froze and shattered")
	assert_lt(float(player.cooldowns.get("skybreak", 0.0)), 6.0 - 1.5 - 0.6, "Skybreak is closer")


func test_absolute_zero_freezes_everything_at_once() -> void:
	await _hero("stormcrown", 100)
	var monsters: Array[Monster] = [_dummy(120.0), _dummy(-120.0)]
	_cast("absolute_zero")
	await wait_physics_frames(40)
	for monster: Monster in monsters:
		assert_true(monster.status.has("frozen"))


func test_a_broken_shield_bursts() -> void:
	await _hero("dawnkeeper", 100)
	_with("unbreaking_light")
	var style: LightStyle = player.style
	var monster: Monster = _dummy(80.0)
	_with("aegis_of_dawn", 10)
	player.status.apply("poison", 9.0, 1.0)
	_cast("aegis_of_dawn")
	assert_gt(style.shield, 0.0, "Aegis raises a shield")
	assert_false(player.status.has("poison"))
	style.shield = 10.0
	player.invulnerable = 0.0
	style.soften(500, monster)
	await wait_physics_frames(20)
	assert_gt(_loss(monster), 0)
	assert_gt(player.invulnerable, 0.3)
	_with("first_morning", 1)
	Game.hero.hp = 1
	_cast("first_morning")
	await wait_physics_frames(40)
	assert_almost_eq(style.shield, style.most(), style.most() * 0.05)
	assert_eq(Game.hero.hp, int(Game.stats()["max_hp"]))


func test_the_white_wolf_joins_the_pack() -> void:
	await _hero("wildheart", 100)
	_with("white_wolf", 1)
	player.pack.sync()
	var wolves: Array = player.pack.pets.values().filter(func(pet: Pet) -> bool: return pet.kind == "wolf")
	assert_eq(wolves.size(), 2)
	await wait_physics_frames(120)
	assert_gt(absf(wolves[0].position.x - wolves[1].position.x), 20.0, "not on top of each other")


func test_unblinking_keeps_the_aim_and_carries_more() -> void:
	await _hero("starpiercer", 100)
	_with("unblinking")
	var style: AimStyle = player.style
	style._load_up()
	assert_eq(player.gauge.value, 8)
	style.aim = 1.0
	_cast("star_bolt")
	assert_almost_eq(style.aim, 0.9, 0.02)
	var monster: Monster = _dummy(200.0)
	style.aim = 0.0
	_with("one_shot", 1)
	var spec: Dictionary = SkillCaster.spec_for(DB.skills["one_shot"], 1)
	style.prepare(spec)
	assert_eq(float(spec["aim"]), 1.0, "always aimed")
	assert_gt(style.damage_mult(monster, spec), 1.3)


func test_changing_places_cuts_what_lies_between() -> void:
	await _hero("nightweaver", 100)
	_with("crossing_blades")
	_cast("shadow_twin")
	player.place(MapData.feet(26, 20))
	await wait_physics_frames(3)
	var between: Monster = _dummy(-90.0)
	_cast("shadow_twin")
	await wait_physics_frames(30)
	assert_gt(_loss(between), 0)


func test_black_moon_pulls_monsters_in() -> void:
	await _hero("nightweaver", 100)
	var monster: Monster = _dummy(330.0)
	monster.set_physics_process(true)
	monster.def["speed"] = 0
	var from: float = monster.global_position.x
	_cast("black_moon")
	await wait_physics_frames(120)
	assert_lt(monster.global_position.x, from - 25.0)


func test_danse_macabre_visits_everyone_from_behind() -> void:
	await _hero("wraithdancer", 100)
	var partners: Array[Monster] = [_dummy(90.0), _dummy(200.0), _dummy(-120.0)]
	_with("danse_macabre")
	_cast("danse_macabre")
	await wait_physics_frames(20)
	assert_true(player.style.busy())
	assert_false(player.hurt(partners[0].def, 500.0, 0.0, false, partners[0]), "nobody can touch a dancer")
	await wait_physics_frames(90)
	assert_false(player.style.busy())
	for monster: Monster in partners:
		assert_gt(_loss(monster), 0)
	assert_gt(player.gauge.value, 0)


func test_danse_macabre_alone_does_nothing_bad() -> void:
	await _hero("wraithdancer", 100)
	_with("danse_macabre")
	_cast("danse_macabre")
	await wait_physics_frames(40)
	assert_false(player.style.busy())


func test_afterimage_strengthens_the_strike_after_a_blink() -> void:
	await _hero("wraithdancer", 100)
	_with("afterimage")
	_dummy(120.0)
	_cast("slip_through")
	var spec: Dictionary = SkillCaster.spec_for(DB.skills["phantom_edge"], 1)
	var plain: float = float(spec["percent"])
	player.style.prepare(spec)
	assert_almost_eq(float(spec["percent"]), plain * 1.5, 0.1)
	spec = SkillCaster.spec_for(DB.skills["phantom_edge"], 1)
	player.style.prepare(spec)
	assert_almost_eq(float(spec["percent"]), plain, 0.1, "only one strike")
