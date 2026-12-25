extends WorldTest
## Every platform of every map holds the hero, and nothing leaves a hero who falls through them.


func _stands_at(x: int, y: int, wet: bool) -> bool:
	player.place(Vector2((x + 0.5) * MapData.TILE, y * MapData.TILE - 20))
	await wait_physics_frames(50 if wet else 12)
	return player.is_on_floor() and absf(player.global_position.y - y * MapData.TILE) < 3.0


func _check(part: int) -> void:
	var ids: Array = DB.maps.keys().filter(func(id: String) -> bool: return not DB.maps[id].has("course"))
	for i: int in range(part, ids.size(), 3):
		await start(ids[i])
		clear_monsters()
		var checked: int = 0
		for strip: Array in world.map.def["platforms"]:
			for x: int in [int(strip[0]), int(strip[0]) + int(strip[2]) - 1]:
				if not await _stands_at(x, int(strip[1]), world.map.def.get("water", false)):
					fail_test("%s: platform %s does not hold at %d" % [ids[i], strip, x])
				checked += 1
		assert_eq(checked, world.map.def["platforms"].size() * 2, ids[i])
		world.free()


func test_platforms_hold_1() -> void:
	await _check(0)


func test_platforms_hold_2() -> void:
	await _check(1)


func test_platforms_hold_3() -> void:
	await _check(2)


## Climbing passes through platforms, so leaving a map from a rope has to end that.
func test_leaving_a_map_from_a_rope() -> void:
	await start("orchard_path")
	clear_monsters()
	var rope: Array = world.map.def["ropes"][0]
	player.place(MapData.feet(float(rope[0]), float(rope[2])))
	await wait_physics_frames(4)
	Input.action_press("move_up")
	await wait_physics_frames(20)
	Input.action_release("move_up")
	assert_true(player.is_climbing())
	await world.travel("driftlight", "")
	await wait_physics_frames(5)
	assert_true(await _stands_at(17, 18, false), "beside Lark")


func test_a_long_fall_ends_on_a_platform() -> void:
	await start("driftlight")
	player.place(MapData.feet(17, 18) - Vector2(0, 500))
	await wait_physics_frames(120)
	assert_almost_eq(player.global_position.y, 18.0 * MapData.TILE, 2.0)
