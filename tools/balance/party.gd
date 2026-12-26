extends "res://tests/coop/bot.gd"
## One hero of a party that fights a boss of the Shifting Wood for real: one copy of the game for each hero, over the local
## network, three times as fast as usual, or at normal speed with MEASURE=1, which also tells how much work a frame is. tools/balance/party.py starts them.
## -- <host|guest> <name> <level> <class> "" <file with the room code> <heroes> <boss> <port>

const BrainBot: GDScript = preload("res://tools/balance/brain.gd")
const MEASURED: Dictionary = {"process": Performance.TIME_PROCESS, "physics": Performance.TIME_PHYSICS_PROCESS, "calls": Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME,
	"objects": Performance.RENDER_TOTAL_OBJECTS_IN_FRAME, "triangles": Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME, "nodes": Performance.OBJECT_NODE_COUNT}
const LIMIT: float = 420.0

var brain: BrainBot = null
var _fighting: bool = false
var pace: int = 3
var _frames: Dictionary = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -10
	var args: PackedStringArray = OS.get_cmdline_user_args()
	role = args[0]
	file = args[5]
	heroes = int(args[6])
	if OS.get_environment("MEASURE") != "":
		pace = 1
	Engine.physics_ticks_per_second = 60 * pace
	SaveManager.root = "user://party_%s" % args[1]
	Settings.path = "user://party_%s.json" % args[1]
	Settings.values.merge({"touch_controls": "off", "relay": "", "direct": false, "auto_hp": 0.0, "auto_mp": 0.0, "auto_pickup": false}, true)
	DB.dungeons["bosses"] = {args[7]: 1}
	if args.size() > 8:
		DB.net["lan_port"] = int(args[8])
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.2)
	brain = BrainBot.new()
	add_child(brain)
	var hero: CharacterData = brain.dress(args[3], int(args[2]))
	hero.name = args[1]
	main.start_game(hero, 11)
	await _wait(0.6)
	var level: int = int(args[2])
	var step_id: String = "near" if level < 60 else "far" if level < 90 else "deep"
	if heroes > 1:
		await _join(step_id)
	else:
		Game.world.enter_dungeon(DungeonRun.create(step_id, level, 1, 7))
	await _until(func() -> bool: return Game.world.run != null and Game.world.area != null and not Game.world._travelling)
	var run: DungeonRun = Game.world.run
	await _wait(1.0)
	if heroes == 1:
		Game.world.travel(run.map_id(run.areas.size() - 1), "")
	elif Game.world.shared.mine:
		Game.world.shared_run()._go(run.areas.size() - 1)
	await _until(func() -> bool: return run.number == run.areas.size() - 1 and Game.world.area != null and not Game.world._travelling and Game.world.monsters().any(func(m: Monster) -> bool: return m.def.has("boss")))
	run.revives = 99
	brain.enter()
	_fighting = true


func _join(step_id: String) -> void:
	if role == "host":
		Party.host_nearby()
		await _until(Party.together)
		FileAccess.open(file, FileAccess.WRITE).store_string("x")
		await _until(func() -> bool: return Party.friends().size() == heroes - 1 and Party.friends().all(func(id: int) -> bool: return Party.members[id]["ready"]))
		Party.start(step_id, 1)
	else:
		await _until(func() -> bool: return FileAccess.get_file_as_string(file) != "")
		Party.join_nearby("127.0.0.1")
		await _until(Party.together)
		await _wait(0.4)
		Party.set_ready(true)


var _fight_time: float = 0.0
var _down: float = 0.0


func _process(_delta: float) -> void:
	if not _fighting or pace > 1 or _fight_time < 2.0:
		return
	for key: String in MEASURED:
		_frames.get_or_add(key, []).append(Performance.get_monitor(MEASURED[key]))


## The middle of all frames, the worst one in a hundred, and the worst.
func _summary() -> Dictionary:
	var made: Dictionary = {}
	for key: String in _frames:
		var list: Array = _frames[key]
		list.sort()
		made[key] = [list[list.size() / 2], list[list.size() * 99 / 100], list[-1]]
	return made


func _physics_process(delta: float) -> void:
	Engine.time_scale = pace
	if not _fighting:
		return
	var world: World = Game.world
	_fight_time += delta
	brain.live()
	if Game.player.dead:
		# Somebody who falls needs a moment before getting up.
		if _down == 0.0:
			brain.falls += 1
		_down += delta
		if _down > 3.0:
			_down = 0.001
			if world.shared_run() != null:
				world.shared_run().ask_rise()
			else:
				world.stand_up()
	else:
		_down = 0.0
	if world.run.cleared or _fight_time > LIMIT:
		_fighting = false
		print("RESULT " + JSON.stringify({"job": Game.hero.class_id, "time": _fight_time, "won": world.run.cleared, "falls": brain.falls, "potions": brain.potions, "frames": _summary()}))
		await _wait(1.5)
		get_tree().quit()
