extends SceneTree
## Plays short scenes with real input so the README GIFs can be recorded:
## godot --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s tools/demo.gd -- SCENE OUT_DIR
## Saves every fourth frame as a PNG (15 fps). tools/gifs.sh turns them into docs/media/*.gif.

const SCENES: Dictionary = {
	"meadow": {"class": "ranger", "level": 16, "map": "mushroom_hollow", "x": 26, "y": 18, "seconds": 7},
	"mine": {"class": "spellweaver", "level": 24, "map": "crystal_gallery", "x": 6, "y": 18, "seconds": 7},
	"boss": {"class": "vanguard", "level": 30, "map": "rootbound_heart", "x": 26, "y": 18, "seconds": 7},
	"shade": {"class": "shade", "level": 18, "map": "sunpetal_meadow", "x": 14, "y": 18, "seconds": 7},
}

var _out: String = ""
var _frame: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var spec: Dictionary = SCENES[args[0]]
	_out = args[1]
	var game: Node = root.get_node("Game")
	var db: Node = root.get_node("DB")
	var hero: RefCounted = load("res://scripts/stats/character_data.gd").create("Juniper", "relaxed")
	var factory: Script = load("res://scripts/items/item_factory.gd")
	while hero.level < int(spec["level"]):
		hero.gain_exp(hero.exp_needed() - hero.exp_points)
		if hero.level == 10:
			hero.advance_job(spec["class"])
	var slot: int = 0
	for round_index: int in 20:
		for skill: Dictionary in db.skills.values():
			if skill["class"] == spec["class"]:
				hero.learn(skill["id"])
	for skill: Dictionary in db.skills.values():
		if skill["class"] == spec["class"] and skill["type"] == "active" and slot < 8:
			hero.skill_keys[slot] = skill["id"]
			slot += 1
	hero.auto_assign()
	_gear(hero, db, factory)
	hero.full_heal()
	hero.map_id = spec["map"]
	seed(7)
	game.rng.seed = 7
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.start_game(hero, -1)
	await process_frame
	var player: Node2D = game.player
	player.place(Vector2(float(spec["x"]) + 0.5, float(spec["y"])) * 32.0)
	for i: int in 50:
		await process_frame
	for step: int in int(spec["seconds"]) * 60:
		_think(game, player, step, slot)
		await process_frame
		if step % 4 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d.png" % [_out, _frame])
			_frame += 1
	quit()


func _gear(hero: RefCounted, db: Node, factory: Script) -> void:
	for id: String in db.items:
		var item: Dictionary = db.items[id]
		if not item.has("slot") or item["slot"] in ["ring", "shield"] or hero.equip_problem(id) != "":
			continue
		var worn: Variant = hero.equipment.get(item["slot"])
		if worn == null or int(db.items[worn["id"]].get("level", 0)) <= int(item.get("level", 0)):
			hero.equipment[item["slot"]] = factory.create(id)


## Walks to the nearest monster on this level, then alternates skills and basic attacks.
func _think(game: Node, player: Node2D, step: int, skill_count: int) -> void:
	for action: String in ["move_left", "move_right", "attack", "jump"]:
		Input.action_release(action)
	for i: int in range(1, 9):
		Input.action_release("skill_%d" % i)
	var best: Node2D = null
	for monster: Node2D in game.world.monsters():
		if absf(monster.global_position.y - player.global_position.y) < 60.0 and monster.is_hittable():
			if best == null or absf(monster.global_position.x - player.global_position.x) < absf(best.global_position.x - player.global_position.x):
				best = monster
	var gap: float = 999.0 if best == null else best.global_position.x - player.global_position.x
	var reach: float = 62.0 if game.hero.class_id in ["vanguard", "shade"] else 210.0
	if absf(gap) > reach or (absf(gap) > 8.0 and signf(gap) != player.facing):
		Input.action_press("move_right" if gap > 0.0 else "move_left")
		if step % 110 == 70:
			Input.action_press("jump")
	elif step % 24 == 0:
		Input.action_press("skill_%d" % (1 + (step / 24) % maxi(1, skill_count)))
	elif step % 24 == 12:
		Input.action_press("attack")
