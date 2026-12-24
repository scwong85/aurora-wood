extends WorldTest
## Chapter four bosses. The two great ones have four phases.


func test_the_unchosen() -> void:
	var kinds: Dictionary = await run_boss("hall_of_tomorrows", MapData.feet(72, 26))
	assert_true(kinds.has_all(["beam", "comet", "eclipse", "shot"]), str(kinds))


func test_nidra() -> void:
	var kinds: Dictionary = await run_boss("dreaming_roots", MapData.feet(36, 20))
	assert_true(kinds.has_all(["thorn", "seed", "petals", "shot"]), str(kinds))


func test_aurelion() -> void:
	var kinds: Dictionary = await run_boss("antler_crown", MapData.feet(32, 20))
	assert_true(kinds.has_all(["antler", "lightdrop", "aurora", "shot"]), str(kinds))


## The cage leaves a way out: a hero who waits a beat and then walks is never hit.
func test_the_cage_can_be_left() -> void:
	await start("antler_crown", "vanguard", 45)
	await wait_physics_frames(5)
	var boss: Boss = world.monsters().filter(func(m: Monster) -> bool: return m is Boss)[0]
	boss.set_physics_process(false)
	boss.def = boss.def.duplicate(true)
	boss.def["script"]["patterns"] = [["cage"], ["cage"], ["cage"], ["cage"]]
	player.place(MapData.feet(44, 20))
	await wait_physics_frames(3)
	player.invulnerable = 0.0
	Game.hero.stats["dex"] = 0
	var before: int = Game.hero.hp
	boss._attack(player)
	await wait_physics_frames(76)
	await hold("move_right", 0.8)
	await wait_physics_frames(60)
	assert_eq(Game.hero.hp, before)
