extends WorldTest
## Moonbell Crossing, crossed from end to end by a hero who only runs and jumps.

const MARGIN: float = 4.0  # pixels to spare on every jump


## Everything to stand on, left to right.
func _steps() -> Array:
	var steps: Array = []
	for key: String in ["solids", "platforms"]:
		for rect: Array in world.map.def[key]:
			steps.append({"x": float(rect[0]), "y": float(rect[1]), "w": float(rect[2])})
	for pad: Course.SinkingPad in world.course.pads:
		steps.append({"x": pad.position.x / 32.0 - 1.0, "y": pad.position.y / 32.0, "w": 2.0})
	for raft: Course.Raft in world.course.rafts:
		steps.append({"x": minf(float(raft.def["from"][0]), float(raft.def["to"][0])), "y": 0.0, "w": 3.0, "raft": raft})
	steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["x"] < b["x"])
	return steps


## The deck of a step some seconds from now, in pixels.
func _deck(step: Dictionary, ahead: float) -> Rect2:
	if step.has("raft"):
		return Rect2(step["raft"].ahead(ahead) - Vector2(48, 0), Vector2(96, 8))
	return Rect2(step["x"] * 32.0, step["y"] * 32.0, step["w"] * 32.0, 8)


func _steer(way: float) -> void:
	for pair: Array in [["move_left", way < 0.0], ["move_right", way > 0.0]]:
		if pair[1]:
			Input.action_press(pair[0])
		else:
			Input.action_release(pair[0])


## True when a jump taken now would come down on the next deck.
func _can_jump(from: Vector2, step: Dictionary) -> bool:
	for tick: int in range(19, 60):
		var air: float = tick / 60.0
		var deck: Rect2 = _deck(step, air)
		if world.course.jump * air - Player.GRAVITY * 0.5 * air * air <= from.y - deck.position.y:
			var slow: float = world.course.walk - maxf(0.0, player.velocity.x)
			return deck.position.x - from.x < world.course.walk * air - slow * slow / (2.0 * Player.AIR_ACCEL) - MARGIN
	return false


func _cross(limit: float) -> void:
	var steps: Array = _steps()
	var at: int = 0
	for frame: int in roundi(limit * 60.0):
		if world.course.finished:
			break
		var here: Vector2 = player.global_position
		if player.is_on_floor():
			for i: int in steps.size():
				var deck: Rect2 = _deck(steps[i], 0.0)
				if absf(deck.position.y - here.y) < 8.0 and here.x > deck.position.x - 11.0 and here.x < deck.end.x + 11.0:
					at = i
		var deck: Rect2 = _deck(steps[at], 0.0)
		var last: bool = at == steps.size() - 1
		var way: float = 1.0
		if player.is_on_floor():
			for spout: Course.WaterSpout in world.course.spouts:
				var gap: float = spout.position.x - here.x
				if gap > 0.0 and gap < 50.0 and (spout.rise() > 0.0 or spout.wait() < 0.7):
					way = 0.0
			if not last and here.x > deck.end.x - 8.0:
				way = 0.0
				if _can_jump(here, steps[at + 1]):
					way = 1.0
					Input.action_press("jump")
		else:
			Input.action_release("jump")
			if not last:
				var next: Rect2 = _deck(steps[at + 1], 0.0)
				var goal: float = next.position.x + 16.0
				if steps[at + 1].has("raft"):
					goal = next.get_center().x
				way = 0.0 if here.x > goal else 1.0
		_steer(way)
		await wait_physics_frames(1)
	_steer(0.0)
	Input.action_release("jump")


func test_the_crossing_can_be_run_without_a_fall() -> void:
	await start("moonbell_crossing", "vanguard", 36)
	var course: Course = world.course
	assert_false(course.running)
	var coins: int = Game.hero.coins
	await _cross(150.0)
	assert_true(course.finished, "stopped at tile %s" % (player.global_position / 32.0))
	assert_eq(course.falls, 0)
	assert_eq(course.lamp, 3)
	assert_eq(Course.best(), course.time)
	assert_lt(course.time, float(course.def["gold"]), "gold is within reach of a steady run")
	assert_true(Game.hero.flags[PaperDoll.AURORA_FLAG])
	assert_eq(Game.hero.coins, coins + int(course.def["silver_coins"]))


func test_falling_returns_to_the_last_lamp() -> void:
	await start("moonbell_crossing", "vanguard", 36)
	var lamp: Vector2 = MapData.feet(62, 17)
	player.place(lamp)
	await wait_physics_frames(6)
	assert_eq(world.course.lamp, 1)
	var hp: int = Game.hero.hp
	player.global_position = Vector2(66 * 32, 700)
	await wait_physics_frames(60)
	assert_almost_eq(player.global_position.x, lamp.x, 2.0)
	assert_eq(world.course.falls, 1)
	assert_eq(Game.hero.hp, hp, "a fall costs time, not health")


func test_every_class_moves_alike_and_keeps_its_skills_sheathed() -> void:
	await start("moonbell_crossing", "ranger", 40)
	Game.hero.inventory.add_id("strider_whistle")
	await tap("mount")
	assert_false(player.mounted)
	await tap("attack")
	assert_eq(player.attack_lock, 0.0)
	await hold("move_right", 0.5)
	assert_almost_eq(player.velocity.x, world.course.walk, 40.0)


func test_pads_sink_and_come_back() -> void:
	await start("moonbell_crossing")
	var pad: Course.SinkingPad = world.course.pads[0]
	player.global_position = pad.position
	await wait_physics_frames(10)
	assert_true(pad.is_up() and player.is_on_floor())
	await wait_physics_frames(40)
	assert_false(pad.is_up())
	assert_false(player.is_on_floor())
	await wait_physics_frames(150)
	assert_true(pad.is_up())
	assert_eq(pad.collision_layer, 2)


func test_spouts_push_without_harm() -> void:
	await start("moonbell_crossing")
	var spout: Course.WaterSpout = world.course.spouts[0]
	player.place(spout.position + Vector2(10, 0))
	player.invulnerable = 0.0
	var hp: int = Game.hero.hp
	var pushed: bool = false
	for i: int in 200:
		await wait_physics_frames(1)
		pushed = pushed or player._hurt > 0.0
	assert_true(pushed)
	assert_eq(Game.hero.hp, hp)


func test_the_bellkeeper_sends_heroes_back_for_another_try() -> void:
	await start("moonbell_crossing")
	player.place(MapData.feet(168, 14))
	world.course.running = true
	world.course.time = 500.0
	await wait_physics_frames(5)
	assert_true(world.course.finished)
	assert_false(Game.hero.flags.has(PaperDoll.AURORA_FLAG), "a slow run earns no medal")
	world.course.restart()
	await wait_physics_frames(5)
	assert_false(world.course.finished or world.course.running)
	assert_lt(player.global_position.x, 300.0)


func test_leaving_the_crossing_gives_skills_back() -> void:
	await start("moonbell_crossing", "vanguard", 36)
	world._load("stiltwater", "bell")
	await wait_physics_frames(5)
	assert_null(world.course)
	assert_almost_eq(player.global_position.y, 16.0 * 32.0, 1.0)
