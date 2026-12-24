class_name PlaystyleTest
extends WorldTest
## Shared set-up for the tests of what each job line does differently.


func _hero(job: String, level: int = 90) -> void:
	await start("orchard_path")
	clear_monsters()
	TestBench.rebuild(Game.hero, job, level, true, true)
	Game.hero.stats["dex"] = 9999
	Events.stats_changed.emit()
	await wait_physics_frames(2)
	player.place(MapData.feet(20, 20))
	player.invulnerable = 0.0
	await wait_physics_frames(5)


func _dummy(offset: float) -> Monster:
	var monster: Monster = world.spawn_monster("clay_golem", player.global_position + Vector2(offset, 0))
	monster.def = monster.def.duplicate()
	monster.def["avoid"] = 0
	monster.def["accuracy"] = 99999
	monster.modulate.a = 1.0
	monster.hp = 100000000
	monster.set_physics_process(false)
	return monster


func _loss(monster: Monster) -> int:
	return 100000000 - monster.hp


func _cast(id: String) -> void:
	player.cooldowns.erase(id)
	player.attack_lock = 0.0
	player.facing = 1
	Game.hero.mp = 9999
	assert_true(SkillCaster.cast(player, id), id)
