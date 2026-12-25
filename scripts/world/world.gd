class_name World
extends Node2D
## Runs one loaded map: builds it from JSON, spawns and respawns monsters, and offers
## the services gameplay nodes need (hits, drops, effects, travel).

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const RESPAWN: Vector2 = Vector2(8.0, 15.0)
const PORTAL_RANGE: float = 30.0
const NPC_RANGE: float = 46.0
const PICKUP_RANGE: float = 46.0
const HELP_TIME: float = 2.0  # to get a fallen friend back on their feet
const MAX_NUMBERS: int = 40
const START_MAP: String = "hearthwick"
const EXP_REACH: int = 8  # friends teach a hero no more than monsters this many levels above them

signal talk_requested(npc_id: String)

var map: MapData = null
var view: MapView = null
## The obstacle course on this map, if it is one.
var course: Course = null
## The random dungeon the hero is in, if any.
var run: DungeonRun = null
var area: DungeonArea = null
## Set while the hero is in a party. In a run with friends it is a SharedRun.
var shared: SharedMap = null
var ui_open: bool = false
var _actors: Node2D = Node2D.new()
var _fx: Node2D = Node2D.new()
var _art: Array[Resource] = []
var _slots: Array[Dictionary] = []
var _monsters: Array[Monster] = []
var _travelling: bool = false
var _joining: int = 0  # the friend to stand next to on arrival
var _helping: Ally = null
var _help_time: float = 0.0
var _help_spot: Vector2 = Vector2.ZERO
var _input_block: float = 0.0
var _shake: float = 0.0
var _fade: ColorRect = ColorRect.new()
## Rock pillars standing on this map. They look after this list themselves.
var pillars: Array[RockPillar] = []
var _dim: Tween = null
var _frozen: int = 0


func _ready() -> void:
	Game.world = self
	add_child(_actors)
	_actors.child_exiting_tree.connect(func(node: Node) -> void:
		if node is Monster:
			_monsters.erase(node))
	_fx.z_index = 20
	add_child(_fx)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_fade.color = Color("1c2a2e")
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	Game.player = PLAYER_SCENE.instantiate()
	add_child(Game.player)
	Game.player.z_index = 5
	_load(Game.hero.map_id, "")
	_fade_to(0.0)
	Events.settings_changed.connect(_on_settings)
	_on_settings()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Game.world = null
	Game.player = null


func _physics_process(delta: float) -> void:
	_input_block = maxf(0.0, _input_block - delta)
	_tick_spawns(delta)
	if _helping != null:
		_tick_help(delta)
	_shake = move_toward(_shake, 0.0, 24.0 * delta)
	var amount: float = _shake if Settings.get_value("screen_shake") else 0.0
	Game.player.camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


func _on_settings() -> void:
	if _frozen <= 0:
		Engine.time_scale = _pace()
	if view != null:
		view.modulate = scenery_tone()


## Friends share one clock, so the slower game speed waits until the hero is alone.
func _pace() -> float:
	return float(Settings.get_value("game_speed")) if not in_company() else 1.0


## Darker, flatter scenery makes heroes, monsters and warnings stand out.
static func scenery_tone() -> Color:
	return Color(0.62, 0.64, 0.7) if Settings.get_value("calm_scenery") else Color.WHITE


# --- Map loading ------------------------------------------------------------------------

func _load(id: String, portal_id: String) -> void:
	for node: Node in _actors.get_children() + _fx.get_children():
		node.queue_free()
	if view != null:
		# Out of the tree at once, so its ground cannot push the hero around on the new map.
		remove_child(view)
		view.queue_free()
	if course != null:
		remove_child(course)
		course.queue_free()
		course = null
	if area != null:
		remove_child(area)
		area.queue_free()
		area = null
	if not DungeonMaps.is_dungeon(id):
		if shared_run() != null:
			shared_run().leave()
			_share(null)
		run = null
		DungeonRun.close()
	_monsters.clear()
	_slots.clear()
	map = MapData.new(DB.maps[id])
	view = MapView.new()
	view.map = map
	view.modulate = scenery_tone()
	add_child(view)
	move_child(view, 0)
	if map.def.has("course"):
		course = Course.new()
		course.def = map.def["course"]
		add_child(course)
		Game.player.dismount()

	var spawn: Vector2 = MapData.feet(float(map.def["start"][0]), float(map.def["start"][1]))
	for portal: Dictionary in map.def["portals"]:
		if portal["id"] == portal_id:
			spawn = MapData.feet(float(portal["x"]), float(portal["y"]))
	var camera: Camera2D = Game.player.camera
	camera.limit_left = 0
	camera.limit_top = -200
	camera.limit_right = int(map.bounds().end.x)
	camera.limit_bottom = int(map.bounds().end.y)
	Game.player.place(spawn)
	Game.player.invulnerable = 1.5

	for entry: Dictionary in map.def["npcs"]:
		var npc: Npc = Npc.new()
		npc.id = str(entry["id"])
		npc.position = MapData.feet(float(entry["x"]), float(entry["y"]))
		_actors.add_child(npc)
	for entry: Dictionary in map.def["portals"]:
		var gate: Portal = Portal.new()
		gate.def = entry
		gate.position = MapData.feet(float(entry["x"]), float(entry["y"]))
		_actors.add_child(gate)
	for entry: Dictionary in map.def["spawns"]:
		for i: int in int(entry.get("max", 1)):
			_slots.append({"def": entry, "monster": null, "timer": 0.0, "index": _slots.size()})

	if run != null:
		run.number = int(id.trim_prefix(DungeonMaps.PREFIX))
		area = DungeonArea.new()
		area.run = run
		add_child(area)
	Game.hero.map_id = id
	_helping = null
	if shared == null and Party.together():
		_share(SharedMap.new())
	if shared != null:
		shared.arrived()
	if is_town():
		Game.hero.town_id = id
	Game.hero.remember_town(Game.hero.town_id)
	Game.record_quest("visit", id)
	Sound.music(str(map.def["bgm"]))
	_gather_art()
	Events.map_changed.emit(id)


## Keeps every picture this map can need in memory, so nothing is read from disk in the middle of a fight.
func _gather_art() -> void:
	var paths: Dictionary = {}
	for file: String in ResourceLoader.list_directory(Projectile.DIR):
		if file.ends_with(".png"):
			paths[Projectile.DIR + file] = true
	var kinds: Array = map.def["spawns"].map(func(entry: Dictionary) -> String: return str(entry["monster"]))
	if run != null and run.number + 1 < run.areas.size():
		kinds.append_array(run.areas[run.number + 1]["spawns"].map(func(entry: Dictionary) -> String: return str(entry["monster"])))
	for kind: String in kinds:  # grows while it runs: helpers may call helpers of their own
		var def: Dictionary = DB.monsters[kind]
		paths[Monster.DIR + str(def.get("sprite", kind)) + ".png"] = true
		var helper: String = str((def.get("summon", {}) as Dictionary).get("monster", ""))
		if helper != "" and helper not in kinds:
			kinds.append(helper)
		for drop: Dictionary in DB.drops.get(kind, {}).get("items", []):
			paths["res://assets/ui/icons/%s.png" % DB.item(str(drop["id"]))["icon"]] = true
	for id: String in Game.hero.skills:
		if DB.skills[id].has("pet"):
			paths[Monster.DIR + str(Pet.SHEETS[DB.skills[id]["pet"]["kind"]]) + ".png"] = true
	var art: Array[Resource] = []
	for path: String in paths:
		art.append(load(path))
	_art = art


func travel(map_id: String, portal_id: String) -> void:
	if _travelling:
		return
	_travelling = true
	Sound.play("portal")
	await _fade_to(1.0).finished
	_load(map_id, portal_id)
	Game.save()
	_travelling = false
	_fade_to(0.0)


## True if a friend's game moves the monsters.
func follows() -> bool:
	return shared != null and not shared.mine


## The run with friends the hero is in, if any.
func shared_run() -> SharedRun:
	return shared as SharedRun


## True while friends are on this map, or in this run.
func in_company() -> bool:
	return shared != null and shared.company() > 0


func _share(next: SharedMap) -> void:
	if shared != null:
		remove_child(shared)
		shared.queue_free()
	shared = next
	if shared != null:
		shared.world = self
		add_child(shared)
	company_changed()


func party_begins() -> void:
	if shared == null:
		_share(SharedMap.new())
	if not _travelling:
		shared.arrived(true)


func party_over() -> void:
	if shared == null:
		return
	shared.alone()
	if shared_run() == null:
		_share(null)


## Friends came or went: the clock, the pause and the strength of the monsters follow.
func company_changed() -> void:
	_on_settings()
	if is_inside_tree():
		get_tree().paused = ui_open and not in_company()
	if run == null and map != null:
		for monster: Monster in _monsters:
			if monster.is_hittable():
				monster.rescale(_strength(monster.id))


## A story monster as this hero meets it. With friends around it is at least as strong as the hero, so nobody has to
## hold back; it never gets weaker, so nobody is carried past their level.
func _strength(id: String) -> Dictionary:
	var def: Dictionary = DB.monsters[id]
	if not in_company():
		return def
	if int(def["level"]) < Game.hero.level:
		def = DungeonRun.at_level(id, Game.hero.level)
	if def.has("boss"):
		def = def.duplicate()
		def["hp"] = roundi(float(def["hp"]) * (1.0 + 0.7 * shared.company()))
	return def


## Trials and races are for one hero.
static func is_solo(id: String) -> bool:
	return DB.maps[id].has("trial") or DB.maps[id].has("course")


## The level a hero needs to have come to a map on foot.
static func level_for(id: String) -> int:
	var needs: Dictionary = {START_MAP: 1}
	var open: Array = [START_MAP]
	while not open.is_empty():
		var at: String = open.pop_front()
		for portal: Dictionary in DB.maps[at]["portals"]:
			var to: String = str(portal["map"])
			var need: int = maxi(needs[at], int(portal.get("requires", {}).get("level", 1)))
			if DB.maps.has(to) and need < int(needs.get(to, 999)):
				needs[to] = need
				open.append(to)
	return int(needs.get(id, 999))


## Why the hero cannot go to a friend now, or nothing.
func why_not_to(friend: int) -> String:
	var info: Dictionary = Party.members.get(friend, {})
	var id: String = str(info.get("map", ""))
	if run != null or Game.player.dead or is_solo(str(map.def["id"])):
		return "You cannot leave from here"
	if id == "wood":
		return "In the Shifting Wood"
	if id == "" or is_solo(id):
		return "Nobody can follow there"
	if Game.hero.level < level_for(id):
		return "From level %d" % level_for(id)
	return "Right here" if id == map.def["id"] else ""


func go_to(friend: int) -> void:
	if why_not_to(friend) == "" and not _travelling:
		_joining = friend
		travel(Party.members[friend]["map"], "")


## A friend has been seen on this map.
func reached(friend: Ally) -> void:
	if friend.id != _joining or _travelling:
		return
	_joining = 0
	Game.player.place(Vector2(friend.position.x, map.floor_below(friend.position - Vector2(0, 24))))
	Game.player.invulnerable = 2.0


## The hero a monster goes after: the closest one it can see.
func prey(monster: Monster) -> Node2D:
	if not in_company():
		return Game.player
	var heroes: Array[Node2D] = shared.prey()
	if not Game.player.dead and not Game.player.unseen():
		heroes.append(Game.player)
	var best: Node2D = Game.player
	var closest: float = INF
	for hero: Node2D in heroes:
		var gap: float = hero.global_position.distance_squared_to(monster.global_position)
		if gap < closest:
			closest = gap
			best = hero
	return best


## Everything on the ground goes into the bag before the party moves on.
func keep_drops() -> void:
	for drop: Drop in drops():
		drop.collect()


func enter_dungeon(new_run: DungeonRun, friends: Array = [], starter: int = 0) -> void:
	var barred: bool = TestBench.active(Game.hero)
	if barred:
		Game.toast(TestBench.NO_WOOD, Color("ffd9a0"))
	if _travelling or barred:
		if new_run.shared:
			Party.send("left")
		return
	if new_run.shared:
		var together: SharedRun = SharedRun.new()
		together.run = new_run
		together.starter = starter
		together.others = friends
		_share(together)
	new_run.open()
	run = new_run
	for id: String in run.omens:
		Game.toast("%s: %s" % [DB.dungeons["omens"][id]["name"], DB.dungeons["omens"][id]["desc"]], Color("ffb36b"))
	travel(run.map_id(0), "")


## Stands up again where the hero fell. Costs one of the run's revives.
func stand_up() -> void:
	if shared_run() == null:
		run.revives -= 1
	stand_up_again(0.7)


func stand_up_again(share: float) -> void:
	Game.hero.hp = maxi(1, floori(float(Game.stats()["max_hp"]) * share))
	Game.hero.mp = maxi(Game.hero.mp, floori(float(Game.stats()["max_mp"]) * 0.5))
	Game.player.dead = false
	Game.player.invulnerable = 3.0
	Game.player.doll.play("idle", true)
	Events.stats_changed.emit()


## Stays with a fallen friend until they can stand. Walking off or getting hurt ends it.
func _help_up(friend: Ally) -> void:
	_helping = friend
	_help_time = 0.0
	_help_spot = Game.player.global_position
	number(friend.center() - Vector2(0, 40), "Hold on...", Color("c9f0a8"))


func _tick_help(delta: float) -> void:
	if not is_instance_valid(_helping) or not _helping.dead or Game.player.is_staggered() or Game.player.global_position.distance_to(_help_spot) > 40.0:
		_helping = null
		return
	_help_time += delta
	if _help_time >= HELP_TIME:
		shared.help(_helping.id)
		Game.record_quest("do", "help")
		_helping = null


## A friend has helped the hero up where they fell. What the fall cost comes back.
func helped_up(by: String) -> void:
	if run != null or not Game.player.dead or Game.hero.permadeath:
		return
	Game.undo_death(str(map.def["id"]))
	stand_up_again(0.5)
	Game.toast("%s helped you up" % by, Color("c9f0a8"))
	Events.hero_rose.emit()


func revive(hurt: bool = true) -> void:
	Game.hero.map_id = Game.hero.town_id
	if hurt or Game.player.dead:
		Game.hero.hp = maxi(1, floori(float(Game.stats()["max_hp"]) * 0.5))
	Game.player.dead = false
	Game.player.doll.play("idle", true)
	travel(Game.hero.town_id, "")


func _fade_to(alpha: float) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, 0.28)
	return tween


func is_town() -> bool:
	return map.def.get("town", false)


func input_locked() -> bool:
	return _travelling or ui_open or _input_block > 0.0


## Nothing can hurt the hero now. With friends the fight goes on behind an open window.
func is_safe() -> bool:
	return _travelling or (ui_open or _input_block > 0.0) and not in_company()


## Swallows input briefly after a window closes so the closing key is not also a jump or attack.
func block_input(seconds: float) -> void:
	_input_block = seconds


# --- Monsters ------------------------------------------------------------------------------

func monsters() -> Array[Monster]:
	return _monsters


func boss() -> Monster:
	for monster: Monster in _monsters:
		if monster.def.has("boss") and monster.is_hittable() and (monster.aggro > 0.0 or monster.hp < int(monster.def["hp"])):
			return monster
	return null


func _tick_spawns(delta: float) -> void:
	if follows():
		return
	for slot: Dictionary in _slots.duplicate():
		if slot["monster"] != null and is_instance_valid(slot["monster"]) and slot["monster"].is_hittable():
			continue
		slot["timer"] = float(slot["timer"]) - delta
		if float(slot["timer"]) > 0.0:
			continue
		var entry: Dictionary = slot["def"]
		var id: String = str(entry["monster"])
		if entry.get("once", false):
			# Dungeon monsters come once, a few at a time.
			spawn_monster(id, MapData.feet(float(entry["x"]), float(entry["y"])), entry.get("champion", false), slot["index"])
			return
		if DB.monsters[id].has("boss") and _boss_wait(id, float(entry.get("respawn", 1200))) > 0.0 and not (shared != null and shared.somebody_is_due()):
			slot["timer"] = 5.0
			continue
		spawn_monster(id, MapData.feet(float(entry["x"]), float(entry["y"])), false, slot["index"])


func _respawn_of(id: String) -> float:
	for entry: Dictionary in map.def["spawns"]:
		if entry["monster"] == id:
			return float(entry.get("respawn", 1200))
	return 1200.0


## Seconds of play time left before a defeated boss returns.
func _boss_wait(id: String, respawn: float) -> float:
	var key: String = "boss_" + id
	return 0.0 if not Game.hero.flags.has(key) else float(Game.hero.flags[key]) + respawn - Game.hero.playtime


## True if this map has a boss that this hero has not beaten lately.
func boss_is_back() -> bool:
	return run == null and map.def["spawns"].any(func(entry: Dictionary) -> bool:
		return DB.monsters[entry["monster"]].has("boss") and _boss_wait(str(entry["monster"]), float(entry.get("respawn", 1200))) <= 0.0)


## Dungeon monsters that have not come out yet, for the other games.
func waiting_slots() -> PackedInt32Array:
	return PackedInt32Array(_slots.filter(func(slot: Dictionary) -> bool: return slot["def"].get("once", false)).map(func(slot: Dictionary) -> int: return slot["index"]))


func keep_slots(waits: PackedInt32Array) -> void:
	_slots = _slots.filter(func(slot: Dictionary) -> bool: return not slot["def"].get("once", false) or slot["index"] in waits)


## Takes a monster away without a fight, because another game says it is not there.
func forget(monster: Monster) -> void:
	_monsters.erase(monster)
	monster.queue_free()
	_actors.remove_child(monster)


func forget_monsters() -> void:
	for monster: Monster in _monsters.duplicate():
		forget(monster)


## Monsters still to be beaten on this map.
func waiting() -> int:
	return _slots.size() + _monsters.filter(func(m: Monster) -> bool: return m.is_hittable()).size()


func spawn_monster(id: String, feet: Vector2, champion: bool = false, slot: int = -1) -> Monster:
	var monster: Monster = Monster.create(id)
	monster.slot = slot
	monster.def = run.scaled(id, champion) if run != null else _strength(id)
	monster.hp = int(monster.def["hp"])
	for place: Dictionary in _slots.filter(func(one: Dictionary) -> bool: return one["index"] == slot):
		place["monster"] = monster
		place["timer"] = Game.rng.randf_range(RESPAWN.x, RESPAWN.y)
		if place["def"].get("once", false):
			_slots.erase(place)
	monster.place(feet, map.surface_span(Vector2i(floori(feet.x / MapData.TILE), roundi(feet.y / MapData.TILE))))
	monster.died.connect(_on_monster_died)
	_monsters.append(monster)
	_actors.add_child(monster)
	if shared != null:
		shared.spawned(monster)
	return monster


func _on_monster_died(monster: Monster) -> void:
	if shared != null:
		shared.died(monster)
	var amount: int = maxi(1, roundi(float(monster.def["exp"]) * Formulas.level_exp_mult(Game.hero.level, int(monster.def["level"]))))
	var again: bool = false
	if in_company():
		if run == null:
			amount = mini(amount, roundi(DungeonRun.curve("exp", Game.hero.level + EXP_REACH) * (float(monster.def["exp"]) / DungeonRun.curve("exp", int(monster.def["level"])))))
		amount = roundi(amount * (1.0 + 0.1 * shared.company()))
	Game.give_exp(amount)
	Game.record_quest("kill", monster.id)
	Events.monster_killed.emit(monster.id)
	if monster.def.has("champion"):
		Game.record_quest("do", "champion")
	if monster.def.has("boss") and in_company():
		Game.record_quest("do", "boss_together")
	if monster.def.has("boss"):
		if run == null:
			again = _boss_wait(monster.id, _respawn_of(monster.id)) > 0.0
			if not again:
				Game.hero.flags["boss_" + monster.id] = Game.hero.playtime
		shake(14.0)
		for minion: Monster in monster.minions:
			if is_instance_valid(minion) and minion.is_hittable():
				minion._die.call_deferred()
		Game.toast(str(monster.def["name"]) + " has been defeated!", Color("ffe07a"))
	if run != null:
		spill(run.loot(monster, Game.rng, Game.hero), monster.center())
		return
	if again:
		Game.toast("You beat it not long ago, so its treasure is for your friends", Color("ffd9a0"))
		return
	var loot: Dictionary = Loot.roll(DB.drops[monster.id], Game.rng, Game.rules.charm_drop_multiplier)
	var items: Array = (loot["items"] as Array).duplicate()
	if int(loot["coins"]) > 0:
		var coins: float = float(loot["coins"]) * (1.0 + float(Game.stats()["coin_find"]) / 100.0)
		items.push_front({"id": "", "qty": roundi(coins)})
	var piece: String = _class_piece(monster.id)
	if piece != "":
		items.append({"id": piece, "qty": 1})
	spill(items, monster.center())


func add_actor(node: Node2D) -> void:
	_actors.add_child.call_deferred(node)


## Throws loot out from a point. An empty id means coins.
func spill(items: Array, from: Vector2) -> void:
	for i: int in items.size():
		var drop: Drop = Drop.new()
		drop.item_id = str(items[i]["id"])
		drop.qty = int(items[i]["qty"])
		var x: float = clampf(from.x + (i - (items.size() - 1) * 0.5) * 26.0, 16.0, map.bounds().end.x - 16.0)
		drop.launch(from, Vector2(x, map.floor_below(Vector2(x, from.y))))
		_actors.add_child.call_deferred(drop)


## The strongest monsters sometimes leave a piece of the hero's own class set.
func _class_piece(id: String) -> String:
	var gear: String = Game.hero.class_set()
	if gear == "" or Game.rng.randf() >= float(DB.drops[id].get("class_set", 0.0)):
		return ""
	var pieces: Array = DB.sets[gear]["pieces"]
	return str(pieces[Game.rng.randi_range(0, pieces.size() - 1)])


# --- Interaction ------------------------------------------------------------------------------

## Rope or ladder at a point: {x, top, bottom} in pixels, or {}. `down` also matches standing on its top.
func rope_at(point: Vector2, down: bool) -> Dictionary:
	for rope: Array in map.def["ropes"]:
		var x: float = (float(rope[0]) + 0.5) * MapData.TILE
		var top: float = float(rope[1]) * MapData.TILE
		var bottom: float = float(rope[2]) * MapData.TILE
		var high: float = top - 4.0 if down else top + 4.0
		if absf(point.x - x) < 16.0 and point.y >= high and point.y <= bottom + 2.0:
			return {"x": x, "top": top, "bottom": bottom}
	return {}


## Nearest portal or NPC in reach of a point.
func interactable_near(point: Vector2) -> Node2D:
	var best: Node2D = null
	var best_distance: float = INF
	for node: Node in _actors.get_children():
		if node is Portal or node is Npc or (node is DungeonChest and not (node as DungeonChest).opened) or (node is Ally and (node as Ally).dead and run == null and _helping == null):
			var offset: Vector2 = (node as Node2D).global_position - point
			var limit: float = PORTAL_RANGE if node is Portal else NPC_RANGE
			if absf(offset.x) < limit and absf(offset.y) < 40.0 and absf(offset.x) < best_distance:
				best_distance = absf(offset.x)
				best = node
	return best


## What the hero can do with it, for the button and the hint.
static func prompt_for(node: Node2D) -> String:
	if node is Npc:
		return "Talk to " + str(DB.npcs[(node as Npc).id]["name"])
	if node is Ally:
		return "Help %s up" % (node as Ally).hero_name
	return "Open" if node is DungeonChest else "Enter"


func interact(player: Player) -> bool:
	var target: Node2D = interactable_near(player.global_position)
	if target is Ally:
		_help_up(target as Ally)
		return true
	if target is Npc:
		Game.record_quest("talk", (target as Npc).id)
		talk_requested.emit((target as Npc).id)
		return true
	if target is DungeonChest:
		(target as DungeonChest).unlock()
		return true
	if target is Portal:
		var portal: Dictionary = (target as Portal).def
		if shared_run() != null and DungeonMaps.is_dungeon(str(portal["map"])):
			shared_run().ask_onward(Party.me)
			return true
		var needed: int = int(portal.get("requires", {}).get("level", 0))
		if Game.hero.level < needed:
			Game.toast("The way is sealed until level %d" % needed)
			return true
		travel(str(portal["map"]), str(portal["portal"]))
		return true
	return false


func drops() -> Array[Drop]:
	var found: Array[Drop] = []
	for node: Node in _actors.get_children():
		if node is Drop:
			found.append(node)
	return found


func pickup_near(player: Player) -> void:
	for drop: Drop in drops():
		if drop.global_position.distance_to(player.global_position) < PICKUP_RANGE:
			drop.collect()


# --- Combat services ----------------------------------------------------------------------------

func shoot_from_player(player: Player, spec: Dictionary) -> void:
	var shot: Projectile = Projectile.new()
	var from: Vector2 = player.center() + Vector2(player.facing * 14.0, -2.0)
	shot.direction = Projectile.aim(from, player.facing, float(spec["range"]))
	shot.reach = float(spec["range"])
	shot.spec = spec
	shot.shooter = player
	shot.position = from
	shot.setup(str(spec["projectile"]), Color(str(spec["tint"])))
	_fx.add_child(shot)
	if shared != null:
		shared.fly(spec, from, shot.direction, shot.reach)


## Pets and shadows aim for themselves. Their shots carry the hero's own strength.
func shoot_from_companion(player: Player, from: Vector2, direction: Vector2, spec: Dictionary) -> void:
	var shot: Projectile = Projectile.new()
	shot.direction = direction
	shot.reach = float(spec["range"]) * 1.3
	shot.spec = spec
	shot.shooter = player
	shot.position = from
	shot.setup(str(spec["projectile"]), Color(str(spec["tint"])))
	_fx.add_child(shot)
	if shared != null:
		shared.fly(spec, from, direction, shot.reach)


## A friend's shot: it looks the same, but only their own game counts its hits.
func show_shot(recipe: Dictionary, art: String, tint: Color, from: Vector2, direction: Vector2, reach: float, targets: int) -> void:
	var shot: Projectile = Projectile.new()
	shot.direction = direction
	shot.reach = reach
	shot.spec = {"fx": recipe, "vfx": "hit", "targets": targets, "harmless": true}
	shot.position = from
	shot.setup(art, tint)
	_fx.add_child(shot)


## A friend's patch of holy ground, storm or stars.
func show_field(layers: Array, spot: Vector2, tint: Color, life: float) -> void:
	for data: Dictionary in layers:
		var layer: Fx = Fx.new()
		layer.setup(data.merged({"life": life}, true), tint)
		layer.position = spot + Vector2(float(data.get("x", 0)), float(data.get("y", 0)))
		_fx.add_child(layer)


## Sends a parried shot back the way it came.
func throw_back(player: Player, shot: Projectile, spec: Dictionary) -> void:
	shoot_from_companion(player, player.center(), -shot.direction, spec)


## The pillar a shot runs into, if any.
func pillar_in(path: Rect2) -> RockPillar:
	for pillar: RockPillar in pillars:
		if pillar.body().intersects(path):
			return pillar
	return null


## How far something on the ground gets from `from` to `to` before a pillar stops it.
func walk_until_pillar(from: float, to: float, y: float, half: float) -> float:
	for pillar: RockPillar in pillars:
		var gap: float = RockPillar.SIZE.x * 0.4 + half
		if absf(pillar.global_position.y - y) < 60.0 and absf(from - pillar.global_position.x) >= gap - 0.5 and absf(to - pillar.global_position.x) < gap:
			to = pillar.global_position.x + signf(from - pillar.global_position.x) * gap
	return to


func leave_field(player: Player, area: Rect2, spec: Dictionary) -> SkillField:
	var field: SkillField = SkillField.new()
	field.player = player
	field.area = area
	field.spec = spec
	field.life = float(spec["life"])
	field.every = float(spec["every"])
	_fx.add_child(field)
	if shared != null and spec.has("key"):
		shared.look(spec["key"], 0, "field", Vector2(area.get_center().x, area.end.y - 4.0), player.facing)
	return field


## `spot` is where the shot starts (the monster by default) and `goal` where a lobbed one lands.
func shoot_from_monster(monster: Monster, direction: Vector2, shot_def: Dictionary, spot: Vector2 = Vector2.INF,
		goal: Vector2 = Vector2.INF, side: float = 1.0, power: float = 1.0) -> void:
	var shot: EnemyShot = EnemyShot.new()
	shot.source = monster.def
	shot.attack = float(monster.def["attack"]) * monster.status.attack_mult() * power
	shot.position = spot if spot != Vector2.INF else monster.center()
	shot.z_index = 5
	shot.arm(shot_def, direction, goal, side)
	_fx.add_child(shot)
	if shared != null:
		shared.shot(monster, direction, shot_def, spot, goal, side, power)
	Sound.play(str(shot_def.get("sound", "cast")))


func add_hazard(kind: String, area: Rect2, delay: float, owner_monster: Monster, attack: float,
		direction: int = 0) -> void:
	var hazard: Hazard = Hazard.new()
	hazard.z_index = 5  # warnings stay readable above skill effects
	hazard.kind = kind
	hazard.area = area
	hazard.delay = delay
	hazard.source = owner_monster.def
	hazard.attack = attack
	hazard.direction = owner_monster.facing if direction == 0 else direction
	owner_monster.died.connect(hazard.queue_free.unbind(1))
	_fx.add_child(hazard)
	if shared != null:
		shared.hazard(owner_monster, kind, area, delay, attack, hazard.direction)


## The boss of a run with friends, while it stands.
func party_boss() -> Monster:
	for monster: Monster in _monsters:
		if monster.tasks != null and monster.is_hittable():
			return monster
	return null


## A boss gives the party a task. `monster` is the boss, or the roots that hold somebody.
func mark_heroes(monster: Monster, kind: String, ids: Array, seconds: float) -> void:
	if shared != null and shared.mine:
		shared.task(monster, kind, PackedInt32Array(ids), seconds)
	if BossTasks.TEXT.has(kind) and not ids.is_empty():
		var text: String = BossTasks.TEXT[kind]
		Events.task_given.emit(text % ("you" if ids[0] == Party.me else str(Party.members.get(ids[0], PartyWindow.info_of_nobody())["name"])) if "%s" in text else text)
	if kind == "snare" and monster is Ward:
		(monster as Ward).holds = ids[0]
		if ids[0] == Party.me:
			Game.player.catch(monster)
	if kind in ["lantern", "snare"]:
		return
	var mark: HeroMark = HeroMark.new()
	mark.kind = kind
	mark.ids = PackedInt32Array(ids)
	mark.seconds = seconds
	mark.source = monster.def
	mark.attack = float(monster.def["attack"])
	_fx.add_child(mark)


func vfx(id: String, point: Vector2, tint: Color, direction: int = 1, size: float = 1.0) -> void:
	var effect: Vfx = Vfx.new()
	effect.setup(id, tint, direction, size)
	effect.position = point
	_fx.add_child(effect)


## Plays the layers of an effect recipe. Each layer says where it belongs with `on`: the hero's
## `center` (default), `feet` or the `ground` below; targets pass their own point. x and y are offsets.
func fx(layers: Array, point: Vector2, tint: Color, direction: int = 1, follow: Node2D = null) -> void:
	for data: Dictionary in layers:
		if data.get("extra", false) and not Fx.full():
			continue
		var layer: Fx = Fx.new()
		layer.setup(data, tint)
		var offset: Vector2 = Vector2(float(data.get("x", 0)) * direction, float(data.get("y", 0)))
		if follow != null:
			match str(data.get("on", "center")):
				"center": offset.y -= 30.0
				"ground": offset.y += ground_below(follow.global_position).y - follow.global_position.y
		layer.scale.x = direction
		_fx.add_child(layer)
		if follow != null and data.get("follow", false):
			layer.attach(follow, offset)
		else:
			layer.position = (follow.global_position if follow != null else point) + offset


## The floor under a point, or the point itself when there is none near.
func ground_below(point: Vector2) -> Vector2:
	var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(point - Vector2(0, 4), point + Vector2(0, 420), 0b11)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(ray)
	return hit.get("position", point)


## After-images of the hero, `count` of them, a moment apart.
func ghosts(player: Player, tint: Color, count: int) -> void:
	for i: int in count if Fx.full() else 0:
		await get_tree().create_timer(0.035, false, true).timeout
		if not is_instance_valid(player) or not is_inside_tree():
			return
		var copy: Node2D = player.doll.ghost(tint)
		copy.position = player.doll.global_position
		_fx.add_child(copy)
		var tween: Tween = copy.create_tween()
		tween.tween_property(copy, "modulate:a", 0.0, 0.28)
		tween.tween_callback(copy.queue_free)


## Darkens the scenery, but never monsters or warnings, for a signature skill.
func darken(seconds: float, color: Color = Color(0.3, 0.28, 0.45)) -> void:
	if not Fx.full() or view == null or Settings.get_value("fewer_flashes"):
		return
	if _dim != null:
		_dim.kill()
	_dim = view.create_tween()
	_dim.tween_property(view, "modulate", color, 0.1)
	_dim.tween_interval(maxf(seconds - 0.35, 0.05))
	_dim.tween_property(view, "modulate", scenery_tone(), 0.25)


## Holds the whole scene for a blink, so a big hit lands with weight.
func freeze(seconds: float) -> void:
	if not Fx.full() or in_company():
		return
	_frozen += 1
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	_frozen -= 1
	if _frozen <= 0:
		Engine.time_scale = _pace()


## A short jagged flash between two points, used by leaping lightning.
func arc(from: Vector2, to: Vector2, tint: Color, size: float = 1.0) -> void:
	for width: float in [7.0, 2.5]:
		var line: Line2D = Line2D.new()
		line.width = width * size
		line.default_color = Color(tint, 0.5) if width > 3.0 else Color("fffbe0")
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		for i: int in 7:
			var bend: float = 0.0 if i in [0, 6] else 9.0 * size * (1.0 if i % 2 == 0 else -1.0)
			line.add_point(from.lerp(to, i / 6.0) + from.direction_to(to).orthogonal() * bend)
		_fx.add_child(line)
		var tween: Tween = line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(line.queue_free)


func number(point: Vector2, text: String, color: Color, big: bool = false) -> void:
	if not Settings.get_value("damage_numbers") and text.is_valid_int():
		return
	if _fx.get_child_count() > MAX_NUMBERS * 2:
		return
	var label: FloatingText = FloatingText.new()
	label.setup(text, color, big)
	label.position = point
	_fx.add_child(label)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
	Settings.rumble(amount / 10.0, 0.18)


## Words above a hero's head for a moment.
func bubble(speaker: Node2D, text: String) -> void:
	var old: Node = speaker.get_node_or_null("Bubble")
	if old != null:
		speaker.remove_child(old)
		old.queue_free()
	var words: SpeechBubble = SpeechBubble.new()
	words.name = "Bubble"
	words.text = text
	speaker.add_child(words)
