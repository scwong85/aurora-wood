extends Node
## One player of tools/coop_test.sh. Several copies of the game run at once and play a dungeon together for real:
## -- <host|guest> <name> <level> <class> <address or ""> <file with the room code> <heroes>

var role: String = ""
var url: String = ""
var file: String = ""
var heroes: int = 2
var main: Main = null
var failed: bool = false
var step: String = "start"


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var args: PackedStringArray = OS.get_cmdline_user_args()
	role = args[0]
	url = args[4]
	file = args[5]
	heroes = int(args[6])
	SaveManager.root = "user://coop_%s" % args[1]
	Settings.path = "user://coop_%s.json" % args[1]
	Settings.values["touch_controls"] = "off"
	Settings.values["relay"] = url
	get_tree().create_timer(85.0).timeout.connect(func() -> void: _end("no end in sight at: " + step))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.2)
	var hero: CharacterData = CharacterData.create(args[1], "relaxed")
	TestBench.rebuild(hero, args[3], int(args[2]), true, true)
	main.start_game(hero, 11)
	await _wait(0.6)
	await _play()
	_end("" if not failed else "see above")


func _play() -> void:
	await _meet()
	await _walk_the_wood()
	await _all_fall()
	await _host_walks_out()


func _meet() -> void:
	step = "meeting"
	if role == "host":
		if url == "":
			_check(Party.host_nearby(), "the network relay opens")
		else:
			Party.host_online()
		await _until(Party.together)
		FileAccess.open(file, FileAccess.WRITE).store_string(Party.room if url != "" else "127.0.0.1")
		await _until(func() -> bool: return Party.friends().size() == heroes - 1 and Party.friends().all(func(id: int) -> bool: return Party.members[id]["ready"]))
		_check(Party.friends().all(func(id: int) -> bool: return Party.members[id]["name"] != "Friend"), "everybody has a name")
		Party.start("near", 1)
	else:
		await _until(func() -> bool: return FileAccess.get_file_as_string(file) != "")
		await _wait(0.3 * Party.me)
		if url != "":
			Party.join_online(FileAccess.get_file_as_string(file))
		else:
			Party.join_nearby("127.0.0.1")
		await _until(Party.together)
		await _wait(0.4)
		main._ui._open_pause()  # an open window must not keep a friend behind
		Party.set_ready(true)


func _walk_the_wood() -> void:
	var world: World = Game.world
	step = "entering"
	await _until(func() -> bool: return world.run != null and world.area != null and not world._travelling)
	var shared: SharedRun = world.shared
	var run: DungeonRun = world.run
	_check(shared != null and shared.others.size() == heroes - 1, "everybody is in the run")
	_check(main._ui._window == null and not get_tree().paused, "windows close when the run begins")
	_check(run.level == maxi(30, Game.hero.level), "monsters are of the hero's own level")
	for number: int in run.areas.size():
		step = "area %d" % number
		await _until(func() -> bool: return run.number == number and not world._travelling and shared.allies.size() == heroes - 1)
		await _wait(1.0)
		if number == 0:
			await _look_around(world, shared)
		await _fight(world, number)
		if number == 1:
			await _fall(world, shared)
		await _until(func() -> bool: return world.area.open)
		if number < run.areas.size() - 1:
			await _wait(0.4)
			var gate: Array = world.map.def["gate"]
			Game.player.place(MapData.feet(gate[0], gate[1]))
			if role == "host" or number == 1:
				_check(world.interact(Game.player), "the gate can be used")
	step = "chest"
	_check(run.cleared and int(Game.hero.flags.get("runs", 0)) == 1, "the run is finished")
	var dust: int = Game.hero.inventory.count("dream_dust")
	await _wait(0.6)
	world.area.chest.unlock()
	await _wait(1.0)
	world.keep_drops()
	_check(Game.hero.inventory.count("dream_dust") > dust, "everybody has a chest of their own")
	await _wait(0.5)
	world.travel(Game.hero.town_id, "")
	await _until(func() -> bool: return world.run == null and not world._travelling)
	_check(world.shared == null, "home again")


## Into the wood again, for the ends nobody hopes for.
func _again(what: String) -> void:
	step = what + ", gathering"
	await _wait(1.0)
	_check(Party.together() and Party.friends().size() == heroes - 1, "the party stays together after a run")
	if role == "host":
		await _until(func() -> bool: return Party.coming(DungeonRun.steps()[0]).size() == heroes - 1)
		Party.start("near", 1)
	else:
		Party.set_ready(true)
	await _until(func() -> bool: return Game.world.area != null and not Game.world._travelling and Game.world.shared.allies.size() == heroes - 1)
	await _wait(0.8)
	step = what


func _all_fall() -> void:
	await _again("all fall")
	var shared: SharedRun = Game.world.shared
	if role == "host":
		Game.world.run.revives = 0
	await _until(func() -> bool: return Game.world.run.revives == 0)
	Game.player.invulnerable = 0.0
	Game.player._lose_hp(99999999, Color.RED)
	if role == "host":
		shared.ask_rise()
		_check(Game.player.dead, "no revive is left to use")
	await _until(func() -> bool: return Game.world.run == null and not Game.world._travelling)
	_check(not Game.player.dead and Game.world.is_town(), "the run ends when nobody stands")


func _host_walks_out() -> void:
	await _again("host leaves")
	if role == "host":
		Game.world.travel(Game.hero.town_id, "")
	await _until(func() -> bool: return Game.world.run == null and not Game.world._travelling)
	_check(Game.world.is_town() and not Game.player.dead, "friends come home when the host leaves")
	await _wait(1.0)
	if role == "host":
		Party.leave()
	else:
		await _until(func() -> bool: return not Party.together())
	_check(Party.members.is_empty(), "the party is over")


## Both games must show the same monsters in about the same places, and each other.
func _look_around(world: World, shared: SharedRun) -> void:
	step = "looking around"
	await _until(func() -> bool: return world.monsters().size() >= 5)
	var friend: Ally = shared.ally(shared.others[0])
	_check(friend != null and friend.hero_name == Party.members[friend.id]["name"], "a friend is on the screen")
	Game.player.place(Game.player.global_position + Vector2(90, 0))
	await _wait(0.8)
	_check(friend.position.distance_to(Game.player.global_position) < 60.0, "friends stand where they are: %s" % friend.position.distance_to(Game.player.global_position))
	Game.player.swing("smash", 0.5)
	await _wait(0.25)
	Game.hero.hp = 1
	if role == "host":
		shared.heal(0.5, Rect2(Game.player.center(), Vector2.ZERO).grow(300))
	else:
		await _until(func() -> bool: return Game.hero.hp > 1)
	Game.hero.hp = int(Game.stats()["max_hp"])
	step = "using every skill"
	Game.player.invulnerable = 9.0
	for id: String in Game.hero.skills:
		if DB.skills[id]["type"] != "passive" and SkillCaster.can_cast(Game.player, id):
			SkillCaster.cast(Game.player, id)
			await _wait(0.12)
	SkillCaster.basic_attack(Game.player)
	await _wait(0.3)


func _fight(world: World, number: int) -> void:
	step = "fighting in area %d" % number
	var before: int = Game.hero.exp_points + Game.hero.level * 1000000
	var share: float = 0.22 if number < world.run.areas.size() - 1 else 0.06
	while not world.area.open:
		Game.player.invulnerable = 2.0
		for monster: Monster in world.monsters().duplicate():
			if monster.is_hittable() and not world.area.open:
				if world.follows():
					_check(monster.puppet, "the host moves the monsters")
				monster.take_hit({"miss": false, "crit": false, "damage": ceili(float(monster.def["hp"]) * share)}, 1)
				if randf() < 0.3:
					monster.inflict("burn", 2.0, 5.0)
		await _wait(0.35)
	_check(Game.hero.exp_points + Game.hero.level * 1000000 > before or Game.hero.level >= 100, "everybody learns from the fight")


## One hero falls, spends a shared revive, and stands again in every game.
func _fall(world: World, shared: SharedRun) -> void:
	step = "falling"
	var left: int = world.run.revives
	if role == "host":
		await _until(func() -> bool: return world.run.revives == left - 1)
	else:
		var last: bool = Party.me == Party.members.keys().max()
		if last:
			Game.player.invulnerable = 0.0
			Game.player._lose_hp(99999999, Color.RED)
			_check(Game.player.dead, "the hero falls")
			await _wait(0.5)
			shared.ask_rise()
		await _until(func() -> bool: return world.run.revives == left - 1 and not Game.player.dead)
	await _wait(0.5)


# --- Helpers -----------------------------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(test: Callable) -> void:
	while not test.call():
		await get_tree().process_frame


func _check(good: bool, what: String) -> void:
	if not good:
		failed = true
		print("COOP WRONG %s: %s" % [role, what])


func _end(why: String) -> void:
	print("COOP %s %s %s" % ["FAIL" if why != "" else "PASS", role, why])
	SaveManager.delete(11)
	get_tree().quit(1 if why != "" else 0)
