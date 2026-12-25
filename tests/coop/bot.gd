extends Node
## One player of tools/coop_test.sh. Several copies of the game run at once and play together for real, a dungeon
## ("wood") or out in the world ("world"):
## -- <host|guest> <name> <level> <class> <address or ""> <file with the room code> <heroes> <wood|world>

var role: String = ""
var url: String = ""
var file: String = ""
var heroes: int = 2
var main: Main = null
var failed: bool = false
var step: String = "start"
var _tasks: int = 0
var _learned: int = 0  # what the hero knew before this area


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
	Settings.values["direct"] = args_world()
	DB.net["stun"] = []  # all on one computer
	get_tree().create_timer(100.0).timeout.connect(func() -> void: _end("no end in sight at: " + step))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.2)
	var hero: CharacterData = CharacterData.create(args[1], "relaxed")
	TestBench.rebuild(hero, args[3], int(args[2]), true, true)
	hero.wardrobe.append("honey_keeper" if DB.costumes.has("honey_keeper") else DB.costumes.keys()[0])
	Costumes.wear_set(hero, hero.wardrobe[0])
	main.start_game(hero, 11)
	await _wait(0.6)
	await _play()
	_end("" if not failed else "see above")


func _play() -> void:
	await _meet()
	if args_world():
		await _travel_together()
		await _fight_outside()
		await _help_a_friend()
		await _boss_for_one()
		await _host_freezes()
		await _host_vanishes()
		return
	await _walk_the_wood()
	await _all_fall()
	await _host_walks_out()


func args_world() -> bool:
	return OS.get_cmdline_user_args()[7] == "world"


func _meet() -> void:
	step = "meeting"
	if role == "host":
		if url == "":
			_check(Party.host_nearby(), "the network relay opens")
		else:
			Party.host_online()
		await _until(Party.together)
		FileAccess.open(file, FileAccess.WRITE).store_string(Party.room if url != "" else "127.0.0.1")
		await _until(func() -> bool: return Party.friends().size() == heroes - 1 and Party.friends().all(func(id: int) -> bool: return Party.members[id]["ready"] or args_world() and Party.members[id]["name"] != "Friend"))
		_check(Party.friends().all(func(id: int) -> bool: return Party.members[id]["name"] != "Friend"), "everybody has a name")
		if not args_world():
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
		if args_world():
			return
		main._ui._open_pause()  # an open window must not keep a friend behind
		Party.set_ready(true)


func _walk_the_wood() -> void:
	var world: World = Game.world
	step = "entering"
	await _until(func() -> bool: return world.run != null and world.area != null and not world._travelling)
	var shared: SharedRun = world.shared_run()
	var run: DungeonRun = world.run
	_check(shared != null and shared.others.size() == heroes - 1, "everybody is in the run")
	_check(main._ui._window == null and not get_tree().paused, "windows close when the run begins")
	_check(run.level == maxi(30, Game.hero.level), "monsters are of the hero's own level")
	for number: int in run.areas.size():
		step = "area %d" % number
		_learned = _knows()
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
	_check(world.shared_run() == null and world.shared != null, "home again")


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
	var shared: SharedRun = Game.world.shared_run()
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
	else:
		var world: World = Game.world
		var left: int = world.waiting()
		_learned = _knows()
		await _until(func() -> bool: return world.shared_run().others.size() == heroes - 2)
		await _until(func() -> bool: return world.shared.mine or world.shared.owner_id > 1)
		_check(world.run != null and absi(world.waiting() - left) <= 1, "the run goes on without the host: %d of %d left" % [world.waiting(), left])
		_check(world.shared.mine == (Party.me == 2), "the next hero moves the monsters")
		await _fight(world, 0)
		_check(world.area.open, "the area can be finished")
		world.travel(Game.hero.town_id, "")
		await _until(func() -> bool: return world.run == null and not world._travelling)
	await _wait(1.5)
	if role == "host":
		Party.leave()
	elif url == "":
		await _until(func() -> bool: return not Party.together())
	else:
		await _until(func() -> bool: return Party.leader == 2)
		_check(Party.together() and Party.friends().size() == heroes - 2, "the party outlives its host")
		await _wait(0.5)
		Party.leave()
	_check(Party.members.is_empty() and Game.world.shared == null, "the party is over")


# --- Out in the world ---------------------------------------------------------------------------------

const FIELD: String = "sunpetal_meadow"


func _all_here() -> bool:
	return not Game.world._travelling and Game.world.shared != null and Game.world.shared.allies.size() == heroes - 1


## Everybody waits until everybody has got this far.
func _gather(at: int, amount: int = heroes) -> void:
	var path: String = file + ".step%d." % at
	FileAccess.open(path + str(Party.me), FileAccess.WRITE).store_string("x")
	await _until(func() -> bool: return range(1, 5).filter(func(id: int) -> bool: return FileAccess.file_exists(path + str(id))).size() >= amount)


func _all_direct() -> bool:
	return Party.friends().all(func(id: int) -> bool: return Party.is_direct(id))


func _travel_together() -> void:
	var world: World = Game.world
	step = "in town"
	await _until(_all_here)
	_check(world.is_town(), "friends see each other in town")
	await _until(_all_direct)
	await _trade_in_town()
	await _gather(1)
	step = "travelling"
	if role == "host":
		world.travel(FIELD, "")
		await _until(func() -> bool: return world.monsters().size() > 4 and not world._travelling)
		_check(world.shared.mine and world.shared.here.is_empty(), "the first hero runs the map")
		_check(world.monsters()[0].def["level"] < 20, "alone, monsters are as always")
		main._ui._open_pause()
		_check(get_tree().paused, "alone, a window stops the game")
		Game.player.place(Game.player.global_position + Vector2(200, 0))
	else:
		await _until(func() -> bool: return Party.members[1]["map"] == FIELD)
		_check(world.why_not_to(1) == "", "nothing keeps friends from following")
		world.go_to(1)
	await _until(_all_here)
	await _wait(1.2)
	if role == "host":
		_check(not get_tree().paused, "with friends here the game goes on")
		main._ui.close_all()
	else:
		_check(Game.player.global_position.distance_to(world.shared.ally(1).position) < 90.0, "arrives beside the friend")
		_check(world.follows() and world.monsters().all(func(m: Monster) -> bool: return m.puppet), "the first hero moves the monsters")
	_check(world.monsters().all(func(m: Monster) -> bool: return int(m.def["level"]) == Game.hero.level), "monsters are as strong as this hero")
	_same_list(2)
	await _gather(2)


## The first two swap a ring and coins for potions, first with a change of mind.
func _trade_in_town() -> void:
	step = "trading"
	Game.player.gesture("dance")
	await _gather(20)
	await _wait(0.8)
	_check(Game.world.shared.ally(1 if Party.me != 1 else 2).doll.anim == "dance", "a gesture is seen by friends")
	if Party.me > 2:
		return
	var bag: Inventory = Game.hero.inventory
	Game.hero.coins = 5000
	var ring: Dictionary = {}
	for slots: Array in bag.tabs.values():
		slots.fill({})
	if Party.me == 1:
		ring = ItemFactory.create("copper_ring" if DB.items.has("copper_ring") else str(DB.items.keys().filter(func(id: String) -> bool: return DB.item(id).get("tab", "") == "equip")[0]))
		ring["bonus"] = {"str": 7}
		bag.add(ring)
	else:
		bag.add_id("dream_dust", 50)
	Party.ask_to_trade(3 - Party.me)
	await _until(func() -> bool: return Party.trade != null)
	await _wait(0.3)
	_check(main._ui._kind == "trade", "the window opens for both")
	var trade: Trade = Party.trade
	if Party.me == 1:
		trade.add("equip", 0, 1)
		trade.set_coins(1200)
	else:
		trade.add("misc", bag.slots("misc").find_custom(func(slot: Dictionary) -> bool: return slot.get("id", "") == "dream_dust"), 10)
	await _until(func() -> bool: return trade.their_items.size() == 1 and (Party.me == 1 or trade.their_coins == 1200))
	trade.agree(true)
	if Party.me == 2:
		trade.add("misc", bag.slots("misc").find_custom(func(slot: Dictionary) -> bool: return slot.get("id", "") == "dream_dust"), 10)
	else:
		await _until(func() -> bool: return int(trade.their_items[0]["qty"]) == 20)
	_check(not trade.done, "a new offer needs a new yes")
	await _wait(0.4)
	trade.agree(true)
	await _until(func() -> bool: return trade.done)
	await _wait(0.3)
	_check(Party.trade == null and main._ui._window == null, "the window closes")
	if Party.me == 1:
		_check(bag.count("dream_dust") == 20 and Game.hero.coins == 3800 and bag.free_slots("equip") == Inventory.START_SLOTS, "the first has the dust")
	else:
		var got: Dictionary = bag.slots("equip")[0]
		_check(bag.count("dream_dust") == 30 and Game.hero.coins == 6200 and got.get("bonus", {}).get("str", 0) == 7, "the second has the ring as it was: %s" % got)


## Writes down which monsters there are, and compares with what the others wrote.
func _same_list(at: int) -> void:
	var list: Array = Game.world.monsters().filter(func(m: Monster) -> bool: return m.is_hittable()).map(func(m: Monster) -> String: return "%d %s" % [m.number, m.id])
	list.sort()
	FileAccess.open(file + ".list%d.%d" % [at, Party.me], FileAccess.WRITE).store_string("\n".join(list))
	for id: int in Party.members:
		var other: String = FileAccess.get_file_as_string(file + ".list%d.%d" % [at, id]) if FileAccess.file_exists(file + ".list%d.%d" % [at, id]) else ""
		_check(other == "" or other == "\n".join(list), "everybody has the same monsters")


## Beats what is there for a while. Every hero must get credit for the same victims.
func _hunt(until: Callable) -> void:
	while not until.call():
		Game.player.invulnerable = 2.0
		for monster: Monster in Game.world.monsters().duplicate():
			if monster.is_hittable() and not until.call():
				monster.take_hit({"miss": false, "crit": false, "damage": ceili(float(monster.def["hp"]) * 0.2)}, 1)
		await _wait(0.3)


func _fight_outside() -> void:
	step = "fighting outside"
	var beaten: Array = [0]
	var count: Callable = func(_id: String) -> void: beaten[0] += 1
	Events.monster_killed.connect(count)
	if Party.me == 3:
		Party._direct._friends[1].line.close()  # one line breaks in the middle of the fight, the others stay
	await _hunt(func() -> bool: return beaten[0] >= 6)
	if Party.me != 2:
		await _until(func() -> bool: return not Party.is_direct(4 - Party.me))
	_check(Party.is_direct(2 if Party.me != 2 else 1) and Party.members.size() == heroes, "only the broken line goes back to the relay")
	await _gather(3)
	await _wait(0.5)
	Events.monster_killed.disconnect(count)
	FileAccess.open(file + ".kills%d" % Party.me, FileAccess.WRITE).store_string(str(beaten[0]))
	await _gather(4)
	_check(int(FileAccess.get_file_as_string(file + ".kills1")) == beaten[0], "a shared victory counts for everybody")


func _help_a_friend() -> void:
	step = "helping a friend"
	var world: World = Game.world
	if Party.me == 2:
		Game.hero.exp_points = 1000
		Game.player.invulnerable = 0.0
		Game.rules = DifficultyRules.load_mode("classic")
		Game.player._lose_hp(99999999, Color.RED)
		_check(Game.hero.exp_points < 1000, "a fall costs something")
		await _until(func() -> bool: return not Game.player.dead)
		_check(Game.hero.exp_points >= 1000 and Game.hero.map_id == FIELD and world.map.def["id"] == FIELD, "help brings it back")
	else:
		Game.player.invulnerable = 60.0
		await _until(func() -> bool: return world.shared.ally(2).dead)
		await _wait(0.4 * Party.me)
		Game.player.place(Vector2(world.shared.ally(2).position.x, world.map.floor_below(world.shared.ally(2).position - Vector2(0, 20))))
		await _until(func() -> bool: return Game.player.is_on_floor() or not world.shared.ally(2).dead)
		if world.shared.ally(2).dead:
			world.interact(Game.player)
		await _until(func() -> bool: return not world.shared.ally(2).dead)
	Party.call_out(Party.me)
	await _gather(5)
	await _wait(0.4)
	_check(world.shared.ally(world.shared.here[0]).has_node("Bubble"), "calls are seen")


## The boss is back for one hero only. All fight it, and only that one is paid.
func _boss_for_one() -> void:
	step = "a boss for one"
	var world: World = Game.world
	var key: String = "boss_old_tusker"
	if Party.me != 2:
		Game.hero.flags[key] = Game.hero.playtime
	if Party.me == 1:
		world.travel("tusker_glade", "")
	await _until(func() -> bool: return Party.members[1]["map"] == "tusker_glade")
	if Party.me != 1:
		_check(world.why_not_to(1) == "", "a boss can be visited: " + world.why_not_to(1))
		world.go_to(1)
	await _until(_all_here)
	await _until(func() -> bool: return world.monsters().any(func(m: Monster) -> bool: return m.def.has("boss")))
	_check(is_equal_approx(float(world.monsters().filter(func(m: Monster) -> bool: return m.def.has("boss"))[0].def["hp"]),
		roundf(float(DungeonRun.at_level("old_tusker", Game.hero.level)["hp"]) * (1.0 + 0.7 * (heroes - 1)))), "a boss is sturdier for more heroes")
	var before: Variant = Game.hero.flags.get(key)
	var dead: Array = [false]
	Events.monster_killed.connect(func(id: String) -> void: dead[0] = dead[0] or id == "old_tusker")
	await _hunt(func() -> bool: return dead[0])
	await _wait(1.0)
	_check((world.drops().size() > 0) == (Party.me == 2), "only the hero it was back for gets its treasure: %d" % world.drops().size())
	_check((Game.hero.flags.get(key) == before) == (Party.me != 2), "the wait of the others does not start again")
	await _gather(6)


## The game that moves the monsters hangs. Another takes over, and there is no quarrel when it comes back.
func _host_freezes() -> void:
	step = "the host hangs"
	var world: World = Game.world
	if Party.me == 1:
		world.travel(FIELD, "")
	else:
		await _until(func() -> bool: return Party.members[1]["map"] == FIELD)
		world.go_to(1)
	await _until(_all_here)
	await _until(func() -> bool: return world.monsters().size() > 4)
	await _wait(1.0)
	_check(world.shared.mine == (Party.me == 1), "one game runs the map")
	await _gather(7)
	if Party.me == 1:
		await _wait(0.5)
		OS.delay_msec(4500)
		await _until(func() -> bool: return world.follows() and world.shared.owner_id == 2 and world.shared._filled)
	else:
		var there: Array = world.monsters().map(func(m: Monster) -> int: return m.number)
		await _until(func() -> bool: return world.shared.mine or world.shared.owner_id == 2)
		_check(world.shared.mine == (Party.me == 2), "the next hero takes the map over")
		_check(there.all(func(n: int) -> bool: return world.monsters().any(func(m: Monster) -> bool: return m.number == n)), "the same monsters are still there")
	await _gather(8)
	await _wait(1.6)
	_check(world.shared.mine == (Party.me == 2), "still one game runs the map")
	_same_list(8)
	await _gather(9)


func _host_vanishes() -> void:
	step = "the host is gone"
	var world: World = Game.world
	if Party.me == 2:
		# Back to the host first, so that the game that is killed is the one that runs the map.
		world.travel("hearthwick", "")
		await _until(func() -> bool: return not world._travelling and Party.members[1]["map"] == FIELD)
		await _wait(1.5)
		world.go_to(1)
	await _wait(3.5)
	await _until(_all_here)
	_check(world.shared.mine == (Party.me == 1), "the map changes hands when its hero walks off")
	await _gather(10)
	if Party.me == 1:
		await _wait(0.6)
		if not failed:
			print("COOP PASS host")
			OS.kill(OS.get_process_id())
		return
	var beaten: Array = [0]
	Events.monster_killed.connect(func(_id: String) -> void: beaten[0] += 1)
	await _hunt(func() -> bool: return not Party.members.has(1))
	await _until(func() -> bool: return world.shared.mine or world.shared.owner_id == 2)
	_check(Party.leader == 2 and world.shared.mine == (Party.me == 2), "the next hero leads and moves the monsters")
	var so_far: int = beaten[0]
	await _hunt(func() -> bool: return beaten[0] >= so_far + 4)
	await _gather(11, heroes - 1)
	await _wait(1.0)
	_same_list(11)
	await _wait(0.5)


## Both games must show the same monsters in about the same places, and each other.
func _look_around(world: World, shared: SharedRun) -> void:
	step = "looking around"
	await _until(func() -> bool: return world.monsters().size() >= 5)
	var friend: Ally = shared.ally(shared.others[0])
	_check(friend != null and friend.hero_name == Party.members[friend.id]["name"], "a friend is on the screen")
	_check(friend.doll._sprites["hat"].texture == Game.player.doll._sprites["hat"].texture and Game.hero.costume.size() == 3, "a friend's costume shows")
	Game.player.place(Game.player.global_position + Vector2(90, 0))
	await _wait(1.2)
	_check(friend.position.distance_to(Game.player.global_position) < 60.0, "friends stand where they are: %s" % friend.position.distance_to(Game.player.global_position))
	Game.player.swing("smash", 0.5)
	await _wait(0.25)
	Game.player.invulnerable = 9.0
	Game.hero.hp = 1
	if role == "host":
		shared.heal(0.5, Rect2(Game.player.center(), Vector2.ZERO).grow(300))
	else:
		await _until(func() -> bool: return Game.hero.hp > 1)
	Game.hero.hp = int(Game.stats()["max_hp"])
	step = "sharing a buff"
	if role == "host":
		for cast: int in 8:  # a slower game may still be on its way in
			shared.boon("rally", 15, Rect2(Game.player.center(), Vector2.ZERO).grow(300))
			await _wait(0.3)
	else:
		await _until(func() -> bool: return Game.hero.buffs.has("rally"))
		_check(Game.hero.buffs["rally"]["stats"] == {"wa": 18.0, "ma": 18.0}, "half of a friend's Rally")
	step = "using every skill"
	Game.player.invulnerable = 9.0
	for id: String in Game.hero.skills:
		if DB.skills[id]["type"] != "passive" and SkillCaster.can_cast(Game.player, id):
			SkillCaster.cast(Game.player, id)
			await _wait(0.12)
	SkillCaster.basic_attack(Game.player)
	await _wait(0.3)


## Every task a boss can give a party, one after the other.
func _boss_tasks(world: World) -> void:
	step = "tasks of the boss"
	await _until(func() -> bool: return world.party_boss() != null and _all_here())
	var boss: Monster = world.party_boss()
	boss.tasks._hold_back(999.0)
	boss.tasks.wait = 999.0
	await _wait(1.0)
	for kind: String in ["share", "apart", "lantern", "snare"]:
		step = "task " + kind
		await _gather(30 + _tasks)
		Game.player.invulnerable = 60.0
		Game.player.place(MapData.feet(8 + Party.me * 6, world.map.def["start"][1]))
		await _wait(0.6)
		if Party.me == 1:
			boss.tasks.give(kind)
		match kind:
			"share", "apart":
				await _until(func() -> bool: return _marks(world).size() > 0)
				_check(_marks(world)[0].kind == kind, "everybody sees the mark")
				await _until(func() -> bool: return _marks(world).is_empty())
			"lantern":
				await _until(func() -> bool: return _wards(world).size() == heroes)
				_check(boss.tasks.is_warded(), "lanterns keep the boss safe")
				var before: int = boss.hp
				boss.take_hit({"miss": false, "crit": false, "damage": 9999}, 1)
				await _wait(0.4)
				# News from the owner rounds the health by a few points; the hit would take 9999.
				_check(absi(before - boss.hp) < 1000, "nothing gets through: %d" % (before - boss.hp))
				await _break_wards(world)
			"snare":
				await _until(func() -> bool: return _wards(world).size() == 1 and _wards(world)[0].holds != 0)
				_check(Game.player.is_held() == (_wards(world)[0].holds == Party.me), "the roots hold one hero")
				if not Game.player.is_held():
					await _break_wards(world)
				await _until(func() -> bool: return _wards(world).is_empty() and not Game.player.is_held())
		_tasks += 1
	await _gather(40)


func _marks(world: World) -> Array:
	return world._fx.get_children().filter(func(node: Node) -> bool: return node is HeroMark)


func _wards(world: World) -> Array:
	return world.monsters().filter(func(m: Monster) -> bool: return m is Ward and m.is_hittable())


func _break_wards(world: World) -> void:
	while not _wards(world).is_empty():
		for ward: Ward in _wards(world):
			if ward.is_hittable():
				ward.take_hit({"miss": false, "crit": false, "damage": ceili(float(ward.def["hp"]) * 0.2)}, 1)
		await _wait(0.2)


func _knows() -> int:
	return Game.hero.exp_points + Game.hero.level * 1000000


func _fight(world: World, number: int) -> void:
	step = "fighting in area %d" % number
	var share: float = 0.22 if number < world.run.areas.size() - 1 else 0.06
	if number == world.run.areas.size() - 1:
		await _boss_tasks(world)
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
	if world.run.areas.size() - 1 == number:
		_check(_tasks == 4 or Party.me != 1, "the boss gave all its tasks")
	_check(_knows() > _learned or Game.hero.level >= 100, "everybody learns from the fight")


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
