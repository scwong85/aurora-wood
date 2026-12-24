extends GutTest

var rng: RandomNumberGenerator


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 7


func test_exp_curve_matches_spec_and_never_drops() -> void:
	assert_eq(Formulas.exp_to_next(1, DB.exp_table), 15)
	assert_eq(Formulas.exp_to_next(10, DB.exp_table), roundi(15.0 * pow(10, 2.2)))
	for level: int in range(1, 100):
		assert_gt(Formulas.exp_to_next(level + 1, DB.exp_table), Formulas.exp_to_next(level, DB.exp_table))


func test_soft_wall_multiplies_after_seventy() -> void:
	var at_wall: float = Formulas.exp_to_next(70, DB.exp_table)
	assert_almost_eq(Formulas.exp_to_next(71, DB.exp_table) / at_wall, 1.15, 0.001)


func test_damage_range_grows_with_mastery() -> void:
	var low: Vector2 = Formulas.damage_range(50, 10, 4.0, 40, 0.2)
	var high: Vector2 = Formulas.damage_range(50, 10, 4.0, 40, 0.9)
	assert_eq(low.y, high.y)
	assert_gt(high.x, low.x)
	assert_lt(high.x, high.y)


func test_hit_chance_is_clamped_and_level_aware() -> void:
	assert_eq(Formulas.hit_chance(1000, 10), 1.0)
	assert_eq(Formulas.hit_chance(0, 100), 0.05)
	assert_eq(Formulas.hit_chance(50, 100), 0.5)
	assert_lt(Formulas.hit_chance(1000, 10, 1, 10), 1.0)


func test_level_gap_modifiers() -> void:
	assert_eq(Formulas.level_damage_mult(10, 14), 1.0)
	assert_lt(Formulas.level_damage_mult(10, 15), 1.0)
	assert_eq(Formulas.level_exp_mult(14, 10), 1.0)
	assert_lt(Formulas.level_exp_mult(15, 10), 1.0)
	assert_almost_eq(Formulas.level_exp_mult(90, 1), 0.1, 0.0001)


func test_elements() -> void:
	var target: Dictionary = {"weak": ["fire"], "resist": ["ice"]}
	assert_eq(Formulas.element_mult("fire", target), 1.5)
	assert_eq(Formulas.element_mult("ice", target), 0.5)
	assert_eq(Formulas.element_mult("neutral", target), 1.0)


func test_damage_never_below_one() -> void:
	assert_eq(Formulas.final_damage(1, 100, 9999), 1)
	assert_eq(Formulas.contact_damage(5, 9999), 1)
	assert_eq(Formulas.contact_damage(50, 20), 40)


func test_roll_hit_misses_and_crits_at_expected_rates() -> void:
	var stats: Dictionary = {"acc": 50, "dmg_min": 100, "dmg_max": 100, "crit_rate": 20, "crit_damage": 50}
	var target: Dictionary = {"level": 1, "avoid": 100, "defense": 0}
	var hits: int = 0
	var crits: int = 0
	for i: int in 4000:
		var result: Dictionary = Formulas.roll_hit(stats, 1, target, 100, "neutral", rng)
		if not result["miss"]:
			hits += 1
			if result["crit"]:
				crits += 1
				assert_eq(result["damage"], 150)
	assert_almost_eq(hits / 4000.0, 0.5, 0.03)
	assert_almost_eq(float(crits) / hits, 0.2, 0.03)


func test_scaling_accepts_constant_array_and_expression() -> void:
	assert_eq(Scaling.value(28, 5), 28.0)
	assert_eq(Scaling.value([10, 20, 30], 2), 20.0)
	assert_eq(Scaling.value([10, 20, 30], 99), 30.0)
	assert_eq(Scaling.value("150 + 5*lvl", 10), 200.0)
	assert_eq(Scaling.value(null, 1, 4.0), 4.0)


func test_status_set_timing_and_poison() -> void:
	var status: StatusSet = StatusSet.new()
	status.apply("poison", 3.0, 7)
	status.apply("stun", 0.5)
	assert_eq(status.speed_mult(), 0.0)
	var total: int = 0
	for i: int in 40:
		total += status.tick(0.1)
	assert_eq(total, 21, "three one-second ticks")
	assert_false(status.has("poison"))
	assert_eq(status.speed_mult(), 1.0)
