extends WorldTest


func _target(id: String, distance: float = 40.0) -> Monster:
	var monster: Monster = world.spawn_monster(id, player.global_position + Vector2(distance, 0))
	monster.set_physics_process(false)
	await wait_physics_frames(2)
	return monster


func test_basic_attack_kills_and_rewards() -> void:
	await start("orchard_path")
	clear_monsters()
	var exp_before: int = Game.hero.exp_points
	QuestLog.accept(Game.hero, "first_steps")
	Game.hero.quests["first_steps"]["state"] = "done"
	QuestLog.accept(Game.hero, "moss_on_the_lane")
	var monster: Monster = await _target("mossling")
	watch_signals(Events)
	Input.action_press("attack")
	for i: int in 400:
		await wait_physics_frames(1)
		if not is_instance_valid(monster) or not monster.is_hittable():
			break
	Input.action_release("attack")
	assert_signal_emitted(Events, "monster_killed")
	assert_eq(Game.hero.exp_points, exp_before + 5)
	assert_eq(QuestLog.progress_of(Game.hero, "moss_on_the_lane", 0), 1)


func test_contact_damage_and_invulnerability() -> void:
	await start("orchard_path")
	clear_monsters()
	var full: int = Game.hero.hp
	var monster: Monster = world.spawn_monster("mossling", player.global_position)
	Game.hero.stats["luk"] = 0
	Events.stats_changed.emit()
	for i: int in 200:
		await wait_physics_frames(1)
		if Game.hero.hp < full:
			break
	var hurt_to: int = Game.hero.hp
	assert_lt(hurt_to, full)
	player.place(monster.global_position)
	await wait_physics_frames(30)
	assert_eq(Game.hero.hp, hurt_to, "still blinking")


func test_every_skill_of_every_class() -> void:
	for class_id: String in DB.classes:
		var tier: int = int(DB.classes[class_id]["tier"])
		if tier == 0:
			continue
		await start("orchard_path", class_id if tier == 1 else str(DB.classes[class_id]["from"]), 30)
		if tier == 2:
			assert_true(Game.hero.advance_job(class_id), class_id)
		clear_monsters()
		Game.hero.equipment["weapon"] = ItemFactory.create(DB.classes[class_id]["starter"])
		for owner_id: String in ["novice", class_id]:
			for skill: Dictionary in DB.skills_for(owner_id):
				Game.hero.skills[skill["id"]] = 1
				if skill["type"] == "passive":
					continue
				Game.hero.mp = 900
				player.velocity = Vector2.ZERO
				player.place(MapData.feet(20, 20))
				player.cooldowns.clear()
				player.facing = 1
				player.attack_lock = 0.0
				Game.hero.buffs.clear()
				Events.stats_changed.emit()
				await wait_physics_frames(2)
				var monster: Monster = await _target("clay_golem", 45.0)
				monster.def = monster.def.duplicate()
				monster.def["avoid"] = 0
				assert_true(SkillCaster.cast(player, skill["id"]), skill["id"])
				await wait_physics_frames(50)
				match str(skill["type"]):
					"active": assert_lt(monster.hp, int(monster.def["hp"]), "%s deals damage" % skill["id"])
					"buff": assert_true(Game.hero.buffs.has(skill["id"]), skill["id"])
				monster.free()
		await after_each()


func test_cooldown_mana_and_seal_block_casting() -> void:
	await start("orchard_path", "vanguard", 12)
	clear_monsters()
	Game.hero.skills["power_strike"] = 1
	Game.hero.mp = 300
	assert_true(SkillCaster.cast(player, "power_strike"))
	assert_false(SkillCaster.cast(player, "power_strike"), "cooling down")
	player.cooldowns.clear()
	Game.hero.mp = 0
	assert_false(SkillCaster.cast(player, "power_strike"), "no mana")
	Game.hero.mp = 300
	player.status.apply("seal", 5.0)
	assert_false(SkillCaster.cast(player, "power_strike"), "sealed")


func test_splitter_and_respawn() -> void:
	await start("orchard_path", "vanguard", 20)
	clear_monsters()
	var mite: Monster = await _target("coal_mite")
	mite.take_hit({"miss": false, "crit": false, "damage": 9999}, 1)
	await wait_physics_frames(3)
	var pebbles: int = 0
	for monster: Monster in world.monsters():
		pebbles += 1 if monster.id == "coal_pebble" else 0
	assert_eq(pebbles, 2)
	world._slots.append({"def": {"monster": "mossling", "x": 40, "y": 18}, "monster": null, "timer": 0.2})
	await wait_physics_frames(20)
	assert_true(world.monsters().any(func(m: Monster) -> bool: return m.id == "mossling"))


func test_monsters_stay_on_their_surface() -> void:
	await start("mushroom_hollow", "ranger", 12)
	player.invulnerable = 99.0
	for i: int in 300:
		await wait_physics_frames(1)
		if i % 60 == 0:
			for monster: Monster in world.monsters():
				assert_between(monster.position.x, monster.span.x, monster.span.y, monster.id)


func test_loot_is_collected() -> void:
	await start("orchard_path")
	clear_monsters()
	var drop: Drop = Drop.new()
	drop.item_id = "moss_clump"
	drop.qty = 3
	drop.launch(player.center(), player.global_position)
	world._actors.add_child(drop)
	await wait_physics_frames(50)
	assert_eq(Game.hero.inventory.count("moss_clump"), 3)
	assert_false(is_instance_valid(drop))


func test_death_and_revival_in_classic() -> void:
	await start("orchard_path", "novice", 5, "classic")
	clear_monsters()
	Game.hero.exp_points = 200
	watch_signals(Events)
	Game.hero.stats["dex"] = 0
	Game.hero.stats["luk"] = 0
	Events.stats_changed.emit()
	player.invulnerable = 0.0
	assert_true(player.hurt({"accuracy": 9999}, 99999.0, 0.0))
	assert_true(player.dead)
	assert_signal_emitted(Events, "player_died")
	assert_eq(Game.hero.exp_points, 200 - floori(Game.hero.exp_needed() * 0.05))
	world.revive()
	await wait_physics_frames(45)
	assert_eq(Game.hero.map_id, "hearthwick")
	assert_false(player.dead)
	assert_gt(Game.hero.hp, 0)


func test_boss_runs_three_phases_and_stays_dead() -> void:
	await start("rootbound_heart", "vanguard", 28)
	await wait_physics_frames(5)
	var boss: Boss = world.monsters()[0]
	player.place(MapData.feet(28, 18))
	var kinds: Dictionary = {}
	for step: int in 3:
		assert_eq(boss.phase, step + 1)
		for i: int in 720:
			if i % 20 == 0:
				player.invulnerable = 0.0 if i == 400 else 1.0
				Game.hero.hp = 600
			await wait_physics_frames(1)
			for node: Node in world._fx.get_children():
				if node is Hazard:
					kinds[(node as Hazard).kind] = true
		boss.hp = int(float(boss.def["hp"]) * [0.6, 0.3, 0.0001][step])
		await wait_physics_frames(3)
	assert_eq(kinds.size(), 3, "roots, acorns and waves were all used: %s" % [kinds])
	assert_not_null(world.boss())
	boss.take_hit({"miss": false, "crit": false, "damage": 99999}, 1)
	await wait_physics_frames(60)
	assert_null(world.boss())
	assert_true(Game.hero.flags.has("boss_grandmother_oak"))
	world._load("rootbound_heart", "")
	await wait_physics_frames(10)
	assert_eq(world.monsters().size(), 0, "waits out its respawn timer")


func test_chain_lightning_leaps_between_monsters() -> void:
	await start("orchard_path", "spellweaver", 30)
	clear_monsters()
	Game.hero.advance_job("frostcaller")
	Game.hero.skills["chain_lightning"] = 20
	Game.hero.mp = 500
	Game.hero.stats["dex"] = 400
	Events.stats_changed.emit()
	player.facing = 1
	var row: Array[Monster] = []
	for i: int in 3:
		row.append(await _target("clay_golem", 200.0 + i * 150.0))
	var far: Monster = await _target("clay_golem", 200.0 + 2 * 150.0 + 400.0)
	assert_true(SkillCaster.cast(player, "chain_lightning"))
	await wait_physics_frames(50)
	for monster: Monster in row:
		assert_lt(monster.hp, int(monster.def["hp"]))
	assert_eq(far.hp, int(far.def["hp"]), "too far for the last leap")


func test_burn_hurts_over_time_and_scales_with_attack() -> void:
	await start("orchard_path", "spellweaver", 30)
	clear_monsters()
	Game.hero.advance_job("pyromancer")
	var monster: Monster = await _target("clay_golem")
	monster.inflict("burn", 3.0, 50.0)
	monster.set_physics_process(true)
	await wait_physics_frames(200)
	assert_eq(monster.hp, int(monster.def["hp"]) - 150)


func test_follow_up_hits_and_coin_find() -> void:
	await start("orchard_path", "shade", 30)
	clear_monsters()
	Game.hero.stats["dex"] = 400
	Game.hero.buffs["shadow_twin"] = {"time": 60.0, "stats": {"final_attack": 100, "coin_find": 100}}
	Events.stats_changed.emit()
	assert_eq(float(Game.stats()["coin_find"]), 100.0)
	var monster: Monster = await _target("clay_golem")
	var spec: Dictionary = {"hits": 1, "percent": 0.0, "element": "neutral"}
	SkillCaster.hit_monster(player, monster, spec)
	assert_lt(monster.hp, int(monster.def["hp"]) - 20, "the follow-up did the damage")


func test_leap_skills_reach_higher_than_a_jump() -> void:
	await start("orchard_path", "ranger", 30)
	clear_monsters()
	Game.hero.advance_job("hunter")
	Game.hero.skills["back_flip"] = 10
	Game.hero.mp = 200
	Events.stats_changed.emit()
	var ground: float = player.global_position.y
	SkillCaster.cast(player, "back_flip")
	var top: float = ground
	for i: int in 60:
		await wait_physics_frames(1)
		top = minf(top, player.global_position.y)
	assert_gt(ground - top, 64.0)
	assert_true(player.is_on_floor())


## Runs a boss through all phases with a hero who cannot die, and returns the hazard art it used.
func _run_boss(map_id: String, feet: Vector2) -> Dictionary:
	await start(map_id, "vanguard", 45)
	await wait_physics_frames(5)
	var boss: Boss = world.monsters()[0]
	player.place(feet)
	var kinds: Dictionary = {}
	for step: int in 3:
		assert_eq(boss.phase, step + 1, boss.id)
		for i: int in 900:
			if i % 20 == 0:
				player.invulnerable = 1.0
				Game.hero.hp = 600
			await wait_physics_frames(1)
			for node: Node in world._fx.get_children():
				if node is Hazard:
					kinds[(node as Hazard).kind] = true
				elif node is Projectile:
					kinds["shot"] = true
			if i % 100 == 0:
				assert_between(boss.position.x, boss.span.x, boss.span.y)
		boss.hp = int(float(boss.def["hp"]) * [0.6, 0.3, 0.0001][step])
		await wait_physics_frames(3)
	boss.take_hit({"miss": false, "crit": false, "damage": 9999999}, 1)
	await wait_physics_frames(60)
	assert_null(world.boss())
	return kinds


func test_tidemother() -> void:
	var kinds: Dictionary = await _run_boss("drowned_shrine", MapData.feet(28, 18))
	assert_true(kinds.has_all(["geyser", "bubble", "tide", "shot"]), str(kinds))


func test_aurora_king() -> void:
	var kinds: Dictionary = await _run_boss("aurora_throne", MapData.feet(28, 20))
	assert_true(kinds.has_all(["ice", "icicle", "frostwave", "shot"]), str(kinds))
