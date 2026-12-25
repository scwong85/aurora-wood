extends GutTest
## What the game accepts from friends, and the relay it carries. tools/coop_test.sh plays whole runs.


func test_only_well_formed_messages_pass() -> void:
	assert_true(Party.fits(["hit", 3, 0.5, 1]))
	assert_true(Party.fits(["left"]))
	for bad: Array in [[], [3], ["nothing"], ["hit"], ["hit", 3, 0.5], ["hit", "3", 0.5, 1], ["hit", 3, NAN, 1], ["hit", 3, 0.5, 1, 2],
			["pillar", Vector2(INF, 0)], ["heal", 0.5, Rect2(0, 0, INF, 3)]]:
		assert_false(Party.fits(bad), str(bad))


func test_a_friend_cannot_claim_nonsense() -> void:
	var clean: Dictionary = Party.tidy({"name": "  A very long name\n that never ends ", "level": 5000, "class": "wizard_king", "look": {"hair": "red", "skin": 2},
		"gear": {"hat": "red_potion", "top": "linen_shirt", "nose": "linen_shirt", "weapon": 7}, "ready": "yes"})
	assert_lte(str(clean["name"]).length(), 16)
	assert_false("\n" in clean["name"])
	assert_eq(clean["level"], 100)
	assert_eq(clean["class"], "novice")
	assert_eq(clean["look"], {"skin": 2, "hair": 0, "hair_color": 0})
	assert_eq(clean["gear"], {"top": "linen_shirt"})
	assert_false(clean["ready"])
	assert_eq(Party.tidy({})["name"], "Friend")


func test_addresses_as_people_type_them() -> void:
	for pair: Array in [["my-relay.onrender.com", "wss://my-relay.onrender.com"], ["https://a.b/", "wss://a.b"], ["192.168.0.4:8910", "ws://192.168.0.4:8910"],
			["localhost:8910", "ws://localhost:8910"], ["ws://x", "ws://x"], ["", ""]]:
		assert_eq(Party.tidy_url(pair[0]), pair[1])


func test_the_relay_in_the_game() -> void:
	var relay: LanRelay = LanRelay.new()
	add_child_autofree(relay)
	assert_true(relay.open(0))
	var heard: Array = []
	var lines: Array[NetLink] = []
	var ends: Array = []
	for i: int in 5:
		var line: NetLink = NetLink.new()
		add_child_autofree(line)
		line.received.connect(func(from: int, message: Array) -> void: heard.append([i + 1, from, message]))
		line.closed.connect(func(why: String) -> void: ends.append([i + 1, why]))
		line.open("ws://127.0.0.1:%d" % relay.port, "" if i == 0 else "-")
		lines.append(line)
		await _real_time(func() -> bool: return line._in_room or line._over)
	assert_eq(ends, [[5, "The party is full"]])
	lines[1].send(0, ["left"])
	lines[0].send(3, ["pillar", Vector2(1, 2)])
	await _real_time(func() -> bool: return heard.size() >= 4)
	heard.sort()
	assert_eq(heard, [[1, 2, ["left"]], [3, 1, ["pillar", Vector2(1, 2)]], [3, 2, ["left"]], [4, 2, ["left"]]])
	lines[0].hang_up()
	lines[0].set_process(true)
	for i: int in 200:
		lines[0]._socket.poll()
		await get_tree().process_frame
		OS.delay_msec(2)
		if ends.size() >= 4:
			break
	assert_eq(ends.size(), 4, "everybody hears that the host is gone")


## Sockets need real time, which tests otherwise run faster than.
func _real_time(test: Callable) -> void:
	for i: int in 1000:
		if test.call():
			return
		OS.delay_msec(2)
		await get_tree().process_frame


func test_a_shared_run_is_the_same_wood_at_every_level() -> void:
	var low: DungeonRun = DungeonRun.create("near", 34, 1, 7, 3, true)
	var high: DungeonRun = DungeonRun.create("near", 100, 1, 7, 3, true)
	assert_eq(low.areas, high.areas)
	assert_eq(low.level, 34)
	assert_eq(high.level, 100)
	assert_gt(high.scaled("owlbear")["hp"], low.scaled("owlbear")["hp"])
	assert_gt(low.richness(), DungeonRun.create("near", 34, 1, 7).richness())


func test_a_monster_fits_in_ten_bytes() -> void:
	var monster: Monster = Monster.create("tidemother")
	add_child_autofree(monster)
	monster.set_physics_process(false)
	monster.number = 517
	monster.position = Vector2(2871.25, -40.5)
	monster.facing = 1
	monster.state = Monster.State.WINDUP
	monster.set("phase", 3)
	monster.modulate.a = 1.0
	monster.hp = int(monster.def["hp"]) / 2
	var row: PackedByteArray = SharedMap.pack_row(monster)
	assert_eq(row.size(), SharedMap.ROW)
	var back: PackedFloat32Array = SharedMap.unpack_row(row, 0)
	assert_eq([back[0], back[1], back[2], back[4], back[6], back[7]], [517.0, 2871.25, -40.5, 1.0, 3.0, 1.0])
	assert_eq(int(back[3]) % 10, int(Monster.State.WINDUP))
	assert_almost_eq(back[5], 0.5, 0.01)


func test_friends_can_only_be_followed_where_a_hero_could_walk() -> void:
	assert_eq(World.level_for("hearthwick"), 1)
	assert_eq(World.level_for("sunpetal_meadow"), 1)
	assert_eq(World.level_for("rootbound_heart"), 25)
	assert_eq(World.level_for("antler_crown"), 98)
	for id: String in DB.maps:
		assert_lte(World.level_for(id), DB.level_cap(), id)
	for id: String in ["hall_of_echoes", "mirror_halls", "hall_of_tomorrows", "moonbell_crossing"]:
		assert_true(World.is_solo(id), id)
	assert_false(World.is_solo("tusker_glade"))


func test_a_fall_can_be_undone() -> void:
	var before: CharacterData = Game.hero
	Game.hero = CharacterData.create("Tester", "hardcore")
	Game.hero.exp_points = 50
	Game.hero.inventory.add_id("straw_hat")
	var rules: DifficultyRules = DifficultyRules.load_mode("hardcore")
	Game._fall = Game.hero.apply_death(rules, RandomNumberGenerator.new())
	Game.undo_death("hearthwick")
	assert_eq(Game.hero.exp_points, 50)
	assert_eq(Game.hero.inventory.count("straw_hat"), 1)
	Game.undo_death("hearthwick")
	assert_eq(Game.hero.exp_points, 50, "only once")
	Game.hero = before


## Two friends on one computer. The relay between them is slow, as real ones are.
func _pair() -> Dictionary:
	var world: Dictionary = {"mail": [], "heard": {1: [], 2: []}, "links": {}}
	for id: int in [1, 2]:
		var links: DirectLinks = DirectLinks.new()
		links.me = id
		links.relay = func(kind: String, parts: Array, target: int) -> void: world["mail"].append([Time.get_ticks_msec() + 30, id, target, kind, parts])
		links.received.connect(func(_from: int, message: Array) -> void: world["heard"][id].append(message[0]))
		add_child_autofree(links)
		world["links"][id] = links
	for id: int in [1, 2]:
		world["links"][id].want([3 - id])
	return world


func _deliver(world: Dictionary) -> void:
	while not world["mail"].is_empty() and world["mail"][0][0] <= Time.get_ticks_msec():
		var letter: Array = world["mail"].pop_front()
		var links: DirectLinks = world["links"][letter[2]]
		var parts: Array = letter[4]
		match letter[3]:
			"rtc": links.hear(letter[1], parts[0], parts[1], parts[2])
			"late": links.hear_late(letter[1], parts[0], parts[1], parts[2])
			_: world["heard"][letter[2]].append(parts[0])


func test_direct_lines_lose_nothing_when_they_come_and_go() -> void:
	assert_true(DirectLinks.possible(), "the library is there")
	var servers: Array = DB.net["stun"]
	DB.net["stun"] = []
	var world: Dictionary = _pair()
	var links: Dictionary = world["links"]
	var count: Array = [0]
	var talk: Callable = func() -> void:
		count[0] += 1
		for id: int in [1, 2]:
			if not links[id].send(3 - id, [count[0]], false):
				links[id].relay.call("plain", [count[0]], 3 - id)
	for round_number: int in 2:
		await _real_time(func() -> bool:
			_deliver(world)
			talk.call()
			return links[1].is_open(2) and links[2].is_open(1))
		assert_true(links[1].is_open(2), "direct, time %d" % round_number)
		for i: int in 60:
			_deliver(world)
			talk.call()
			OS.delay_msec(2)
			await get_tree().process_frame
		# The line dies without a word: one side only notices that it has become quiet.
		links[1]._friends[2].line.close()
		for i: int in 5:
			talk.call()
		await _real_time(func() -> bool:
			_deliver(world)
			talk.call()
			return not links[1].is_open(2) and not links[2].is_open(1))
		assert_false(links[1].is_open(2))
		links[1]._friends[2].pause = 0.0
	await _real_time(func() -> bool:
		_deliver(world)
		return world["heard"][1].size() >= count[0] and world["heard"][2].size() >= count[0])
	for id: int in [1, 2]:
		assert_eq(world["heard"][id], range(1, count[0] + 1), "every message once and in order")
	await wait_process_frames(2)
	for complaint: Variant in get_errors():
		complaint.handled = true  # the library says so when a line is cut
	DB.net["stun"] = servers
