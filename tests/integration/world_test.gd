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
