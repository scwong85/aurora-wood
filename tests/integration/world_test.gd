class_name WorldTest
extends GutTest
## Base for tests that run the real world headlessly with simulated input.

var world: World = null
var player: Player = null


func start(map_id: String, class_id: String = "novice", level: int = 1, mode: String = "relaxed") -> void:
	var hero: CharacterData = CharacterData.create("Testa", mode)
	while hero.level < level:
		hero.gain_exp(hero.exp_needed() - hero.exp_points)
		if hero.level == 10 and class_id != "novice":
			hero.advance_job(class_id)
			hero.equipment["weapon"] = ItemFactory.create(DB.classes[class_id]["starter"])
	hero.auto_assign()
	hero.full_heal()
	hero.map_id = map_id
	Game.rng.seed = 42
	Game.begin(hero, -1)
	world = World.new()
	add_child(world)
	player = Game.player
	await wait_physics_frames(3)


func after_each() -> void:
	for action: String in Settings.bindings:
		Input.action_release(action)
	get_tree().paused = false
	if is_instance_valid(world):
		world.free()
	world = null
	await wait_physics_frames(1)


func hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	await wait_physics_frames(roundi(seconds * 60.0))
	Input.action_release(action)


func tap(action: String) -> void:
	await hold(action, 0.05)
	await wait_physics_frames(2)


func clear_monsters() -> void:
	world._slots.clear()
	for monster: Monster in world.monsters().duplicate():
		monster.free()


func _target(id: String, distance: float = 40.0) -> Monster:
	var monster: Monster = world.spawn_monster(id, player.global_position + Vector2(distance, 0))
	monster.set_physics_process(false)
	await wait_physics_frames(2)
	return monster


## Runs a boss through all phases with a hero who cannot die, and returns the hazard art it used.
func run_boss(map_id: String, feet: Vector2) -> Dictionary:
	await start(map_id, "vanguard", 45)
	await wait_physics_frames(5)
	var boss: Boss = world.monsters().filter(func(m: Monster) -> bool: return m is Boss)[0]
	player.place(feet)
	var kinds: Dictionary = {}
	var steps: Array = (boss.def["phases"] as Array).slice(1).map(func(share: float) -> float: return share - 0.03) + [0.0001]
	for step: int in steps.size():
		assert_eq(boss.phase, step + 1, boss.id)
		for i: int in 900:
			if i % 20 == 0:
				player.invulnerable = 1.0
				Game.hero.hp = 900
			await wait_physics_frames(1)
			for node: Node in world._fx.get_children():
				if node is Hazard:
					kinds[(node as Hazard).kind] = true
				elif node is Projectile:
					kinds["shot"] = true
			if i % 100 == 0:
				assert_between(boss.position.x, boss.span.x, boss.span.y)
		boss.hp = int(float(boss.def["hp"]) * float(steps[step]))
		await wait_physics_frames(3)
	boss.take_hit({"miss": false, "crit": false, "damage": 9999999}, 1)
	await wait_physics_frames(60)
	assert_null(world.boss())
	return kinds
