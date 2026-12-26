extends PlaystyleTest
## What makes the other eight job lines play differently.


# --- Dragoon ----------------------------------------------------------------------------------

func _dive_from(height: float) -> int:
	player.place(MapData.feet(20, 20) - Vector2(0, height))
	var monster: Monster = world.spawn_monster("clay_golem", MapData.feet(20, 20) + Vector2(50, 0))
	monster.def = monster.def.duplicate()
	monster.def["avoid"] = 0
	monster.hp = 100000000
	monster.set_physics_process(false)
	var total: int = 0
	_cast("piercing_dive")
	await wait_physics_frames(50)
	total = _loss(monster)
	monster.free()
	return total


func test_a_dive_hits_harder_from_higher_up_and_bounces() -> void:
	await _hero("dragoon")
	player.cooldowns["vault"] = 3.0
	var monster: Monster = _dummy(50.0)
	_cast("piercing_dive")
	var bounced: bool = false
	for i: int in 70:
		await wait_physics_frames(1)
		if _loss(monster) > 0:
			bounced = player.velocity.y < -200.0
			break
	assert_true(bounced, "thrown back up by the hit")
	assert_false(player.cooldowns.has("vault"), "the leap is ready again")
	monster.free()
	var low: int = 0
	var high: int = 0
	for i: int in 6:
		low += await _dive_from(60.0)
		high += await _dive_from(300.0)
	assert_gt(high, roundi(low * 1.3))


func test_spear_attacks_hang_in_the_air_and_reach_down() -> void:
	await _hero("dragoon")
	player.place(MapData.feet(28, 20))
	var monster: Monster = _dummy(60.0)
	player.place(MapData.feet(28, 20) - Vector2(0, 150))
	await wait_physics_frames(3)
	assert_gt(player.gauge.value, 1, "the gauge shows the height")
	var top: float = player.global_position.y
	_cast("wyrm_thrust")
	await wait_physics_frames(14)
	assert_lt(player.global_position.y - top, 40.0, "falls slowly while striking")
	await wait_physics_frames(16)
	assert_gt(_loss(monster), 0, "hits what stands below")


## Steps until the dive is over. True when the hit threw the hero back up.
func _bounces(skill: String, monster: Monster) -> bool:
	_cast(skill)
	for i: int in 150:
		await wait_physics_frames(1)
		if _loss(monster) > 0:
			return player.velocity.y < -200.0
	return false


func test_heavenfall_throws_the_hero_back_up_too() -> void:
	await _hero("dragoon")
	player.cooldowns["vault"] = 3.0
	assert_true(await _bounces("heavenfall", _dummy(50.0)))
	assert_false(player.cooldowns.has("vault"), "the leap is ready again")


func test_a_dive_bends_towards_its_enemy() -> void:
	await _hero("dragoon")
	player.place(MapData.feet(20, 20) - Vector2(0, 300))
	player.facing = 1
	var monster: Monster = world.spawn_monster("clay_golem", MapData.feet(20, 20) + Vector2(230, 0))
	monster.def = monster.def.duplicate()
	monster.def["avoid"] = 0
	monster.hp = 100000000
	monster.set_physics_process(false)
	var from: float = player.global_position.x
	assert_true(await _bounces("piercing_dive", monster))
	assert_gt(player.global_position.x - from, 90.0, "further than a dive drifts alone")


func test_a_leap_pressed_a_little_early_still_happens() -> void:
	await _hero("dragoon")
	player.cooldowns.clear()
	Game.hero.mp = 9999
	Game.hero.skill_keys[0] = "vault"
	player.attack_lock = 0.15
	Input.action_press("skill_1")
	await wait_physics_frames(3)
	Input.action_release("skill_1")
	assert_false(player.cooldowns.has("vault"), "the last attack is not over")
	await wait_physics_frames(12)
	assert_true(player.cooldowns.has("vault"), "remembered")


func test_the_hero_floats_a_moment_after_an_attack() -> void:
	await _hero("dragoon")
	player.place(MapData.feet(28, 20) - Vector2(0, 250))
	await wait_physics_frames(3)
	player.velocity = Vector2.ZERO
	player.attack_lock = 0.05
	await wait_physics_frames(18)
	assert_lt(player.velocity.y, 60.0, "still floating")
	await wait_physics_frames(15)
	assert_gt(player.velocity.y, 100.0, "and then falls")


# --- Earthbreaker -----------------------------------------------------------------------------

func _slam(hold: int) -> void:
	player.cooldowns.clear()
	player.attack_lock = 0.0
	player.facing = 1
	Game.hero.mp = 9999
	Game.hero.skill_keys[0] = "ground_slam"
	Input.action_press("skill_1")
	await wait_physics_frames(hold)
	Input.action_release("skill_1")
	await wait_physics_frames(40)


func test_holding_a_blow_charges_it_and_raises_a_pillar() -> void:
	await _hero("earthbreaker")
	var style: EarthStyle = player.style
	var monster: Monster = _dummy(60.0)
	var quick: int = 0
	var full: int = 0
	for i: int in 4:
		await _slam(2)
		quick += _loss(monster)
		assert_eq(style.standing().size(), 0)
		monster.hp = 100000000
	for i: int in 4:
		await _slam(80)
		full += _loss(monster)
		style.clear()
		monster.hp = 100000000
	assert_gt(full, roundi(quick * 2.4))
	await _slam(80)
	assert_eq(style.standing().size(), 1, "a pillar stands")


func test_charging_shrugs_off_hits() -> void:
	await _hero("earthbreaker")
	var monster: Monster = _dummy(300.0)
	Game.hero.skill_keys[0] = "ground_slam"
	Input.action_press("skill_1")
	await wait_physics_frames(20)
	assert_true(player.style.busy())
	player.invulnerable = 0.0
	assert_true(player.hurt(monster.def, 500.0, monster.global_position.x, false, monster))
	assert_false(player.is_staggered())
	assert_true(player.style.busy(), "still charging")
	Input.action_release("skill_1")
	await wait_physics_frames(5)


func test_pillars_block_monsters_and_shots_and_shatter() -> void:
	await _hero("earthbreaker")
	var style: EarthStyle = player.style
	var monster: Monster = _dummy(220.0)
	monster.span = Vector2(0, 4000)
	style.raise_pillar(player.global_position + Vector2(120, 0))
	assert_eq(world.pillars.size(), 1)
	for i: int in 100:
		monster._shift(-3.0)
	assert_gt(monster.global_position.x, player.global_position.x + 120.0, "it cannot get past")
	var path: Rect2 = Rect2(player.global_position + Vector2(90, -40), Vector2(60, 4))
	assert_not_null(world.pillar_in(path), "shots stop there")
	_cast("fault_line")
	await wait_physics_frames(40)
	assert_eq(style.standing().size(), 0, "shattered")
	_cast("stone_garden")
	await wait_physics_frames(40)
	assert_eq(style.standing().size(), 3)


# --- Emberlord --------------------------------------------------------------------------------

func test_heat_builds_burns_at_the_top_and_is_let_out() -> void:
	await _hero("emberlord")
	for i: int in player.gauge.most():
		_cast("fire_orb")
		await wait_physics_frames(2)
	assert_eq(player.gauge.value, player.gauge.most())
	Game.hero.hp = int(Game.stats()["max_hp"])
	_cast("fire_orb")
	assert_lt(Game.hero.hp, int(Game.stats()["max_hp"]), "too hot to be free")
	Game.hero.hp = 100
	_cast("vent")
	assert_eq(player.gauge.value, 0)
	assert_gt(Game.hero.hp, 100, "gives health back")
	Game.hero.hp = 1
	player.scorch(500)
	assert_eq(Game.hero.hp, 1, "heat alone never kills")


func test_detonate_needs_fire_and_spreads_it() -> void:
	await _hero("emberlord")
	var lit: Monster = _dummy(100.0)
	var near: Monster = _dummy(190.0)
	var far: Monster = _dummy(400.0)
	_cast("detonate")
	await wait_physics_frames(30)
	assert_eq(_loss(lit), 0, "nothing burned")
	lit.inflict("burn", 5.0, 10.0)
	_cast("detonate")
	await wait_physics_frames(30)
	assert_gt(_loss(lit), _loss(near))
	assert_gt(_loss(near), 0)
	assert_eq(_loss(far), 0)
	assert_false(lit.status.has("burn"), "used up")
	assert_true(near.status.has("burn"), "passed on")


# --- Stormsage --------------------------------------------------------------------------------

func test_ice_freezes_and_lightning_shatters() -> void:
	await _hero("stormsage")
	var monster: Monster = _dummy(120.0)
	var near: Monster = _dummy(200.0)
	_cast("winter_breath")
	await wait_physics_frames(45)
	assert_eq(FrostStyle.stacks(monster), 3)
	_cast("winter_breath")
	await wait_physics_frames(45)
	assert_true(monster.status.has("frozen"))
	near.status.clear()
	near.hp = 100000000
	var style: FrostStyle = player.style
	var bolt: Dictionary = SkillCaster.spec_for(DB.skills["thunder_web"], 20)
	assert_gt(style.damage_mult(monster, bolt), 1.9)
	SkillCaster.hit_monster(player, monster, bolt)
	await wait_physics_frames(12)
	assert_false(monster.status.has("frozen"))
	assert_eq(player.gauge.value, 1, "a shatter feeds the storm")
	assert_gt(_loss(near), 0, "shards")


# --- Lightbringer -----------------------------------------------------------------------------

func test_extra_healing_becomes_a_shield() -> void:
	await _hero("lightbringer")
	var style: LightStyle = player.style
	Game.hero.hp = int(Game.stats()["max_hp"])
	_cast("mend")
	assert_gt(style.shield, 0.0)
	await wait_physics_frames(2)
	assert_gt(player.gauge.value, 0)
	var held: float = style.shield
	player.invulnerable = 0.0
	var monster: Monster = _dummy(200.0)
	player.hurt(monster.def, 100.0, monster.global_position.x, false, monster)
	assert_lt(style.shield, held)
	assert_eq(Game.hero.hp, int(Game.stats()["max_hp"]), "the shield took it")
	await wait_physics_frames(2)
	_cast("judgement")
	assert_eq(style.shield, 0.0, "thrown away for damage")


func test_light_step_returns_to_holy_ground() -> void:
	await _hero("lightbringer")
	_cast("hallowed_ground")
	await wait_physics_frames(30)
	var style: LightStyle = player.style
	assert_true(style.on_ground())
	var home: float = player.global_position.x
	player.place(MapData.feet(35, 20))
	await wait_physics_frames(3)
	assert_false(style.on_ground())
	_cast("light_step")
	assert_almost_eq(player.global_position.x, home, 60.0)


# --- Hawkshot ---------------------------------------------------------------------------------

func test_five_bolts_then_a_reload() -> void:
	await _hero("hawkshot")
	assert_eq(player.gauge.value, 5)
	for i: int in 5:
		_cast("steady_shot")
	assert_eq(player.gauge.value, 0)
	await wait_physics_frames(2)
	player.attack_lock = 0.0
	player.cooldowns.clear()
	assert_false(SkillCaster.cast(player, "steady_shot"), "empty")
	await wait_physics_frames(70)
	assert_eq(player.gauge.value, 5)
	_cast("steady_shot")
	_cast("recoil_roll")
	assert_eq(player.gauge.value, 5, "tumbling reloads")
	_cast("steady_shot")
	await wait_physics_frames(130)
	assert_gt((player.style as AimStyle).reload, 0.0, "tops up when idle")
	_cast("steady_shot")
	assert_eq(player.gauge.value, 3, "but never blocks a shot")


func test_standing_still_takes_aim() -> void:
	await _hero("hawkshot")
	var style: AimStyle = player.style
	await wait_physics_frames(90)
	assert_eq(style.aim, 1.0)
	Input.action_press("move_right")
	await wait_physics_frames(40)
	Input.action_release("move_right")
	assert_lt(style.aim, 0.2)
	var monster: Monster = _dummy(300.0)
	assert_gt(style.damage_mult(monster, {"aim": 1.0}), style.damage_mult(monster, {}) * 1.3)
	assert_gt(style.damage_mult(monster, {}), 1.0, "far targets hurt more")


# --- Moonshade --------------------------------------------------------------------------------

func test_stars_come_back_and_are_caught() -> void:
	await _hero("moonshade")
	var monster: Monster = _dummy(110.0)
	_cast("star_fan")
	var hits: Array[int] = []
	var last: int = 0
	for i: int in 100:
		await wait_physics_frames(1)
		if _loss(monster) != last:
			last = _loss(monster)
			hits.append(i)
	assert_gt(hits.size(), 1)
	assert_gt(hits[-1] - hits[0], 10, "cut again on the way back")
	assert_gt(player.gauge.value, 0, "caught")
	assert_eq(world._fx.get_children().filter(func(n: Node) -> bool: return n is Projectile).size(), 0, "none left flying")


func test_the_shadow_copies_and_changes_places() -> void:
	await _hero("moonshade")
	var style: MoonStyle = player.style
	var left: float = player.global_position.x
	_cast("shadow_twin")
	assert_true(style.has_shadow())
	player.place(MapData.feet(34, 20))
	await wait_physics_frames(3)
	var monster: Monster = world.spawn_monster("clay_golem", Vector2(left + 120.0, player.global_position.y))
	monster.def = monster.def.duplicate()
	monster.def["avoid"] = 0
	monster.hp = 100000000
	monster.set_physics_process(false)
	_cast("moon_stars")
	await wait_physics_frames(50)
	assert_gt(_loss(monster), 0, "only the shadow stood near enough")
	_cast("shadow_twin")
	assert_almost_eq(player.global_position.x, left, 4.0)
	assert_almost_eq(style.shadow.global_position.x, MapData.feet(34, 20).x, 4.0)


# --- Phantom ----------------------------------------------------------------------------------

func test_blink_lands_behind_and_backstabs_score_twice() -> void:
	await _hero("phantom")
	var monster: Monster = _dummy(150.0)
	monster.facing = -1
	_cast("slip_through")
	assert_gt(player.global_position.x, monster.global_position.x, "behind it")
	assert_eq(player.facing, -1)
	var style: GhostStyle = player.style
	assert_true(style.behind(monster))
	player.attack_lock = 0.0
	Game.hero.mp = 9999
	SkillCaster.cast(player, "ghost_flurry")
	await wait_physics_frames(40)
	assert_eq(player.gauge.value, 3, "two from behind, one for the Rival")
	SkillCaster.cast(player, "thousand_cuts")
	assert_eq(player.gauge.value, 0, "the finisher spends them")


## A blink that leaves the hero standing there would give the enemy time to turn round.
func test_a_strike_can_follow_a_blink_at_once() -> void:
	await _hero("phantom")
	var monster: Monster = _dummy(150.0)
	monster.facing = -1
	monster.set_physics_process(true)
	Game.hero.skill_keys[0] = "slip_through"
	Game.hero.skill_keys[1] = "ghost_flurry"
	await tap("skill_1")
	await wait_physics_frames(4)
	assert_eq(player.attack_lock, 0.0, "free to act")
	assert_eq(_loss(monster), 0)
	await tap("skill_2")
	await wait_physics_frames(30)
	assert_gt(_loss(monster), 0)
	assert_eq(player.gauge.value, 3, "in the back of the Rival")


func test_slip_through_makes_one_enemy_the_rival() -> void:
	await _hero("duelist")
	var style: GhostStyle = player.style
	var first: Monster = _dummy(100.0)
	first.facing = -1
	_cast("slip_through")
	assert_eq(style.rival(), first)
	var finisher: Dictionary = {"skill": DB.skills["thousand_cuts"]}
	var second: Monster = _dummy(-300.0)
	second.facing = first.facing
	player.global_position.x = first.global_position.x - 40.0
	assert_almost_eq(style.damage_mult(first, finisher), GhostStyle.RIVALRY * style.damage_mult(first, {"skill": {}}), 0.001, "a finisher cuts deeper")
	style.landed(second, {"skill": {}})
	assert_eq(style.rival(), first, "a hit on somebody else changes nothing")
	player.cooldowns["slip_through"] = 1.5
	first._die()
	await wait_physics_frames(3)
	assert_null(style.rival())
	assert_eq(float(player.cooldowns.get("slip_through", 0.0)), 0.0, "ready for the next one")
	second.facing = -1 if second.global_position.x < player.global_position.x else 1
	style.landed(second, {"skill": {}})
	assert_eq(style.rival(), second, "without a Rival a hit from behind picks one")
	style.clear()
	assert_null(style.rival())


func test_a_blink_with_nobody_near_is_a_short_dash() -> void:
	await _hero("phantom")
	_cast("slip_through")
	assert_lt(player.attack_lock, 0.25)


func test_vanish_hides_until_the_next_strike() -> void:
	await _hero("phantom")
	var monster: Monster = _dummy(40.0)
	monster.aggro = 5.0
	_cast("vanish")
	await wait_physics_frames(3)
	assert_true(player.style.hidden())
	assert_eq(monster.aggro, 0.0)
	player.invulnerable = 0.0
	assert_false(player.hurt(monster.def, 500.0, monster.global_position.x, false, monster))
	_cast("ghost_flurry")
	assert_false(player.style.hidden(), "striking gives it away")


# --- All lines --------------------------------------------------------------------------------

func test_every_line_has_its_own_gauge_or_pack_and_one_buff() -> void:
	var names: Dictionary = {}
	for job: String in DB.classes:
		if int(DB.classes[job]["tier"]) != 3:
			continue
		var gauge: Dictionary = DB.classes[job].get("gauge", {})
		assert_false(names.has(str(gauge.get("name", "Pack"))), job)
		names[str(gauge.get("name", "Pack"))] = true
		var buffs: int = 0
		for owner_id: String in [DB.classes[job]["from"], job]:
			for skill: Dictionary in DB.skills_for(owner_id):
				buffs += int(skill["type"] == "buff")
		assert_lte(buffs, 1, job + " keeps at most one buff to renew")
	assert_eq(names.size(), 12)


func test_changing_job_changes_the_style() -> void:
	await _hero("moonshade")
	_cast("shadow_twin")
	var shadow: HeroShadow = (player.style as MoonStyle).shadow
	TestBench.rebuild(Game.hero, "hawkshot", 90, true, true)
	await wait_physics_frames(30)
	assert_true(player.style is AimStyle)
	assert_eq(player.gauge.value, 5)
	assert_false(is_instance_valid(shadow))
