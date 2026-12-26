extends SceneTree
## Makes docs/skills.md and the pictures of the play guide from the real game:
## tools/guide.sh   (or one part: godot ... -s tools/guide.gd -- text | <class> | windows)

const OUT: String = "res://docs/"
## Which skills show a line at its best, and how many frames later the picture is taken.
const SHOTS: Dictionary = {
	"blade_sovereign": ["thousand_swords", 48], "wyrmlord": ["wyrm_breath", 26], "titan": ["avalanche", 30],
	"sunheart": ["burning_sky", 50], "stormcrown": ["worldstorm", 44], "dawnkeeper": ["sunspear", 24],
	"wildheart": ["heart_of_the_wood", 66], "starpiercer": ["falling_star", 44], "nightweaver": ["black_moon", 40],
	"wraithdancer": ["danse_macabre", 22],
	"skyreaver": ["open_sky", 60], "seraph": ["ten_thousand_feathers", 70],
}

var _game: Node = null
var _db: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = root.get_node("Game")
	_db = root.get_node("DB")
	var part: String = OS.get_cmdline_user_args()[0]
	if part == "text":
		_write_skills()
	else:
		await _pictures(part)
	quit()


# --- Skill tables ------------------------------------------------------------------------------------------

func _write_skills() -> void:
	var lines: PackedStringArray = ["# All skills", "",
		"Every skill in the game, by class. This page is made from the game's own data by `tools/guide.sh`. How to use them well is in the",
		"[play guide](play-guide.md#classes).", "",
		"Level is the most points a skill takes. Mana and wait are at that level. Passive skills always work; everything else goes on a button.", "",
		"![The four first jobs](media/guide/portrait_first_jobs.jpg)", ""]
	for id: String in _in_order(""):
		var def: Dictionary = _db.classes[id]
		lines.append_array(["%s %s" % ["###" if int(def["tier"]) > 1 else "##", def["name"]], "",
			("" if int(def["tier"]) != 2 else "![%s](media/guide/portrait_%s.jpg)\n\n" % [def["name"], id]) + "From level %d.%s" % [int(def["level"]), "" if int(def["tier"]) < 2 else " Follows %s." % _db.classes[def["from"]]["name"]], "",
			"| | Skill | Kind | Level | Mana | Wait | What it does |", "| --- | --- | --- | --- | --- | --- | --- |"])
		for skill: Dictionary in _db.skills.values():
			if skill["class"] == id:
				lines.append(_row(skill))
		lines.append("")
	FileAccess.open(OUT + "skills.md", FileAccess.WRITE).store_string("\n".join(lines))


func _in_order(from: String) -> Array[String]:
	var list: Array[String] = []
	for id: String in _db.classes:
		if str(_db.classes[id].get("from", "")) == from:
			list.append(id)
			list.append_array(_in_order(id))
	return list


func _row(skill: Dictionary) -> String:
	var scaling: Script = load("res://scripts/skills/scaling.gd")
	var most: int = int(skill["maxLevel"])
	var passive: bool = skill["type"] == "passive"
	var wait: float = scaling.value(skill.get("cooldown", 0), most)
	var kind: String = "ultimate" if skill.get("ultimate", false) else str(skill["type"])
	return "| <img src=\"../assets/ui/skills/%s.png\" width=\"40\"> | **%s** | %s | %d | %s | %s | %s |" % [skill["id"], skill["name"], kind, most,
		"" if passive else str(int(scaling.value(skill.get("mpCost", 0), most))), "" if wait <= 0.0 else "%s s" % String.num(wait, 1), skill["desc"]]


# --- Pictures ----------------------------------------------------------------------------------------------

func _pictures(part: String) -> void:
	load("res://scripts/save/save_manager.gd").root = "user://guide_saves"
	root.get_node("Settings").path = "user://guide_settings.json"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var line: String = part if SHOTS.has(part) else "blade_sovereign"
	var hero: RefCounted = load("res://scripts/stats/character_data.gd").create("Juniper", "relaxed")
	load("res://scripts/stats/test_bench.gd").rebuild(hero, line, 100, true, true)
	hero.coins = 1250000
	hero.map_id = "night_orchard" if SHOTS.has(part) else "hearthwick"
	seed(5)
	_game.rng.seed = 5
	main.start_game(hero, 11)
	await _frames(20)
	if SHOTS.has(part):
		await _fight(part)
	else:
		await _windows(main._ui, hero)


func _fight(line: String) -> void:
	var player: Node2D = _game.player
	player.invulnerable = 90.0
	var goal: Node2D = null
	for monster: Node2D in _game.world.monsters():
		if goal == null or absf(monster.global_position.x - 1600.0) < absf(goal.global_position.x - 1600.0):
			goal = monster
	var spot: Vector2 = goal.home
	var nearby: Array = _game.world.monsters()
	for i: int in mini(5, nearby.size()):
		nearby[i].position = spot + Vector2(i * 62 - 60, -2)
	player.place(spot + Vector2(-130, -4))
	player.facing = 1
	await _frames(24)
	if line == "wildheart":
		await _frames(30)
	var caster: Script = load("res://scripts/skills/skill_caster.gd")
	caster.cast(player, SHOTS[line][0])
	await _frames(int(SHOTS[line][1]))
	await _snap(line)


func _windows(ui: Node, hero: RefCounted) -> void:
	await _snap("town")
	ui._show("skills", load("res://scripts/ui/skills_window.gd").new())
	await _snap("skills")
	ui._show("equipment", load("res://scripts/ui/equipment_window.gd").new())
	await _snap("equipment")
	for id: String in ["dream_dust", "dream_thread", "dream_heart", "chime_petal", "bramble_pin", "prism_wing", "fawn_lantern"]:
		hero.inventory.add_id(id, 60)
	hero.inventory.add_id("weapon_scroll_60", 12)
	hero.inventory.add_id("protection_charm", 2)
	ui.open_upgrade("weapon_scroll_60")
	await _snap("scrolls")
	hero.flags["deepest"] = 6
	ui.open_dungeon()
	await _snap("shifting_wood")
	ui.open_crafting()
	ui._window._open("class")
	await _snap("crafting")
	ui._show("map", load("res://scripts/ui/map_window.gd").new())
	await _snap("map")


func _snap(name: String) -> void:
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg(ProjectSettings.globalize_path(OUT + "media/guide/" + name + ".jpg"), 0.86)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
