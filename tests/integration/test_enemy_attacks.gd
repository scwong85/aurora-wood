extends WorldTest
## Monsters' special attacks and the ways their shots move.


func _solo(id: String, distance: float) -> Monster:
	await start("sunpetal_meadow", "vanguard", 60)
	clear_monsters()
	await wait_physics_frames(25)
	var monster: Monster = world.spawn_monster(id, player.global_position + Vector2(distance, 0))
	monster.aggro = 60.0
	return monster


func _shots() -> Array:
	return world._fx.get_children().filter(func(n: Node) -> bool: return n is EnemyShot)


func test_every_attack_block_is_complete() -> void:
	var looks: Dictionary = {}
	for id: String in DB.monsters:
		var def: Dictionary = DB.monsters[id]
		var shots: Array = [def.get("shot"), def.get("move", {}).get("shot"), def.get("script", {}).get("shot")].filter(func(s: Variant) -> bool: return s != null)
		for shot: Dictionary in shots:
			for key: String in ["range", "speed", "tint", "art", "size"]:
				assert_true(shot.has(key), "%s shot needs %s" % [id, key])
			assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % shot.get("sound", "cast")), id)
			if not def.has("boss") and not def.has("sprite"):
				var look: String = "%s %s %s" % [shot["art"], shot.get("motion", "straight"), shot.get("pattern", "one")]
				assert_false(looks.has(look), "%s attacks just like %s" % [id, looks.get(look, "")])
				looks[look] = id
		if def.has("move"):
			assert_gt(float(def["move"].get("windup", 0.6)) + float(def["move"].get("shot", {}).get("aim", 0.0)), 0.45, id + " warns first")
			if def["move"].has("art"):
				assert_true(Hazard.SHAPES.has(def["move"]["art"]), id)


func test_each_monster_uses_its_attack_and_can_hit() -> void:
	await start("sunpetal_meadow", "vanguard", 60)
	for id: String in DB.monsters:
		var def: Dictionary = DB.monsters[id]
		if def.has("boss") or not (def.has("move") or def.has("shot")):
			continue
		clear_monsters()
		for node: Node in world._fx.get_children():
			node.free()
		var near: float = float(def.get("move", {}).get("nearest", 40.0)) + 30.0
		var monster: Monster = world.spawn_monster(id, player.global_position + Vector2(near, 0))
		if monster.moves != null:
			monster.moves._wait = 0.0
		monster.cooldown = 0.0
		monster.span = Vector2(monster.position.x - 60.0, monster.position.x + 60.0)
		var seen: bool = false
		for i: int in 240:
			monster.aggro = 5.0
			player.invulnerable = 1.0
			Game.hero.hp = 900
			await wait_physics_frames(1)
			seen = seen or not _shots().is_empty() or world._fx.get_children().any(func(n: Node) -> bool: return n is Hazard) \
				or (monster.moves != null and monster.moves.active and monster.state == Monster.State.CHARGE)
			if seen:
				break
		assert_true(seen, id + " attacks")
	await wait_physics_frames(120)


func test_lobbed_shots_land_on_their_mark_and_can_be_left() -> void:
	var monster: Monster = await _solo("bog_toad", 200.0)
	monster.set_physics_process(false)
	var before: int = Game.hero.hp
	MonsterMoves.fire(monster, player, DB.monsters["bog_toad"]["move"]["shot"])
	var goal: Vector2 = (_shots()[0] as EnemyShot)._goal
	assert_almost_eq(goal.x, player.global_position.x, 2.0)
	player.place(player.global_position - Vector2(110, 0))
	await wait_physics_frames(90)
	assert_eq(_shots().size(), 0)
	assert_eq(Game.hero.hp, before, "stepping aside is enough")


func test_boomerangs_come_back_and_bouncing_shots_end() -> void:
	var monster: Monster = await _solo("reed_wraith", 260.0)
	monster.set_physics_process(false)
	player.place(player.global_position - Vector2(300, 0))
	MonsterMoves.fire(monster, player, DB.monsters["reed_wraith"]["shot"])
	var shot: EnemyShot = _shots()[0]
	var least: float = shot.global_position.x
	for i: int in 200:
		await wait_physics_frames(1)
		if not is_instance_valid(shot):
			break
		least = minf(least, shot.global_position.x)
	assert_false(is_instance_valid(shot))
	assert_lt(least, monster.center().x - 150.0)
	MonsterMoves.fire(monster, player, DB.monsters["mirror_seer"]["shot"])
	await wait_physics_frames(400)
	assert_eq(_shots().size(), 0)


func test_an_aimed_shot_warns_before_it_flies() -> void:
	var monster: Monster = await _solo("storm_cogling", 200.0)
	monster.set_physics_process(false)
	MonsterMoves.fire(monster, player, DB.monsters["storm_cogling"]["shot"])
	var shot: EnemyShot = _shots()[0]
	var spot: Vector2 = shot.global_position
	await wait_physics_frames(30)
	assert_eq(shot.global_position, spot)
	assert_eq(Game.hero.hp, int(Game.stats()["max_hp"]))


func test_a_hit_breaks_off_a_special_attack() -> void:
	var monster: Monster = await _solo("hollow_armor", 100.0)
	monster.moves._wait = 0.0
	await wait_physics_frames(10)
	assert_true(monster.moves.active)
	monster.take_hit({"miss": false, "crit": false, "damage": 1}, 1)
	await wait_physics_frames(25)
	assert_false(monster.moves.active)
	assert_eq(_shots().size(), 0)
