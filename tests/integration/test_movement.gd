extends WorldTest


## The body moves at 60 Hz, so frames between ticks must be interpolated or the view judders on
## other refresh rates. Parts animated per frame opt out, and travel must not smear across the map.
func test_motion_is_interpolated_between_physics_ticks() -> void:
	await start("orchard_path")
	assert_true(get_tree().physics_interpolation)
	assert_true(player.is_physics_interpolated_and_enabled())
	assert_false(player.doll.is_physics_interpolated_and_enabled())
	assert_false(world.view.is_physics_interpolated_and_enabled())
	assert_eq(player.camera.process_callback, Camera2D.CAMERA2D_PROCESS_PHYSICS)


func test_walk_speed_and_jump_height_match_spec() -> void:
	await start("hearthwick")
	var from: float = player.global_position.x
	await hold("move_right", 1.0)
	assert_almost_eq(player.global_position.x - from, 140.0, 12.0)
	await wait_physics_frames(20)
	var ground: float = player.global_position.y
	var highest: float = ground
	Input.action_press("jump")
	for i: int in 45:
		await wait_physics_frames(1)
		highest = minf(highest, player.global_position.y)
	assert_almost_eq(ground - highest, 75.0, 6.0, "520 px/s against 1800 px/s^2")
	assert_almost_eq(player.global_position.y, ground, 1.0, "lands again")


func test_jump_onto_platform_and_drop_through() -> void:
	await start("orchard_path")
	clear_monsters()
	player.place(MapData.feet(12, 20))
	await wait_physics_frames(3)
	await tap("jump")
	await wait_physics_frames(45)
	assert_almost_eq(player.global_position.y, 18.0 * 32.0, 1.0, "stands on the platform")
	Input.action_press("move_down")
	await wait_physics_frames(3)
	await tap("jump")
	await wait_physics_frames(40)
	Input.action_release("move_down")
	assert_almost_eq(player.global_position.y, 20.0 * 32.0, 1.0, "fell through to the ground")


func test_climb_ladder_up_and_down() -> void:
	await start("orchard_path")
	clear_monsters()
	player.place(MapData.feet(71, 20))
	await wait_physics_frames(3)
	await hold("move_up", 0.3)
	assert_true(player.is_climbing())
	await hold("move_up", 1.4)
	assert_false(player.is_climbing())
	assert_almost_eq(player.global_position.y, 16.0 * 32.0, 2.0, "stands at the top")
	await wait_physics_frames(20)
	await hold("move_down", 0.6)
	assert_true(player.is_climbing(), "climbs down from the top")
	Input.action_press("move_right")
	await tap("jump")
	assert_false(player.is_climbing(), "jumps off sideways")


func test_portal_round_trip() -> void:
	await start("hearthwick")
	player.place(MapData.feet(61, 20))
	await wait_physics_frames(2)
	await tap("move_up")
	await wait_physics_frames(40)
	assert_eq(Game.hero.map_id, "orchard_path")
	assert_almost_eq(player.global_position.x, MapData.feet(2, 20).x, 2.0)
	await tap("move_up")
	await wait_physics_frames(40)
	assert_eq(Game.hero.map_id, "hearthwick")


func test_level_gate_blocks_boss_portal() -> void:
	await start("wraith_tunnels")
	clear_monsters()
	player.place(MapData.feet(85, 30))
	await wait_physics_frames(2)
	await tap("move_up")
	await wait_physics_frames(40)
	assert_eq(Game.hero.map_id, "wraith_tunnels")


func test_every_map_loads_and_spawns() -> void:
	await start("hearthwick")
	for id: String in DB.maps:
		world._load(id, "")
		await wait_physics_frames(6)
		var spawns: int = (DB.maps[id]["spawns"] as Array).size()
		assert_eq(world.monsters().size(), spawns, id)
		assert_true(player.is_on_floor(), id + " start is on the floor")
		for monster: Monster in world.monsters():
			assert_gt(monster.span.y - monster.span.x, 90.0, "%s: %s has room to move" % [id, monster.id])


func test_player_cannot_leave_the_map() -> void:
	await start("hearthwick")
	player.global_position = Vector2(-300, 100)
	await wait_physics_frames(3)
	assert_gt(player.global_position.x, 0.0)
	player.global_position.y = 5000.0
	await wait_physics_frames(3)
	assert_lt(player.global_position.y, 1000.0)


func test_dashes_stop_where_they_should() -> void:
	await start("orchard_path")
	clear_monsters()
	player.place(player.global_position + Vector2(300, 0))
	player.facing = 1
	await wait_physics_frames(20)
	for distance: float in [120.0, 190.0]:
		var from: float = player.global_position.x
		player.dash(distance, 0.0)
		await wait_physics_frames(60)
		assert_almost_eq(player.global_position.x - from, distance, 15.0)
