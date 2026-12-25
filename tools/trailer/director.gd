extends Node
## Films the trailer inside the real game, one shot per run: tools/trailer/make.py starts it with a shot and its place on the
## timeline. Heroes, skills, monsters and maps are the ones players meet; only the light, the camera and who stands where are staged.
## The movie also holds the seconds before the shot. "ACTION <frame>" tells make.py where the shot begins.

const TILE: float = 32.0
const FPS: float = 60.0
## A film that is taller than wide has its own framing: camera steps sideways and up in tiles, and zoom, from start to end of the shot.
const TALL: Dictionary = {
	"night": [0.0, 0.0, -1.7, 1.85, 2.5], "run": [-0.6, -0.6, -1.6, 2.0, 2.0], "skill": [-0.5, -0.5, -1.4, 1.9, 2.05],
	"swim": [-0.8, -0.8, 0.0, 2.0, 1.85], "lethea": [-1.8, 4.6, -1.0, 1.8, 1.7], "nimbus": [-0.9, 0.0, -0.9, 1.7, 1.8],
	"stargazer": [-0.5, -0.4, -0.9, 1.75, 1.9], "aurelion": [-0.2, -0.4, -0.6, 1.75, 2.0], "share": [-0.5, -0.7, -0.8, 1.75, 1.95],
	"lanterns": [-6.4, 6.6, -0.7, 1.75, 1.75], "party": [0.0, -0.9, -0.9, 1.75, 2.1], "morning": [0.0, -0.6, -1.4, 2.0, 1.55],
}
const HORIZON: float = 120.0  # how much lower the hills stand in a tall film
const NIGHT: Color = Color(0.3, 0.34, 0.6)
const FRIENDS: Array = [["Tessa", "dawnkeeper", 4, 3], ["Bram", "titan", 2, 6], ["Pim", "starpiercer", 5, 9]]

var shot: Dictionary = {}
var start: float = 0.0
var length: float = 1.0
var wide: bool = true
var captions: Array = []
var world: World = null
var player: Player = null
var hero: CharacterData = null
var shade: CanvasModulate = null

var _action: int = 1 << 30  # frame on which the shot begins
var _frame: int = 0
var _camera: Camera2D = Camera2D.new()
var _aim: Callable = Callable()
var _zoom: Vector2 = Vector2(1.5, 1.5)  # from, to
var _words: Array[Label] = []
var _lines: CanvasLayer = CanvasLayer.new()
var _logo: Control = null
var _friends: Dictionary = {}  # number -> [x, y, facing, anim]
var _lights: Array[PointLight2D] = []


func _ready() -> void:
	Settings.path = "user://trailer_settings.json"
	SaveManager.root = "user://trailer_saves"
	Settings.values["music"] = 0.0
	Settings.values["auto_pickup"] = false
	for key: String in ["auto_hp", "auto_mp"]:
		Settings.values[key] = 0.0
	Events.settings_changed.emit()
	Events.ultimate_cast.connect(func(id: String) -> void: if id == "dragonfall": _announce(id))
	process_priority = 100
	var order: Dictionary = JSON.parse_string(OS.get_cmdline_user_args()[0])
	shot = order["shot"]
	start = order["start"]
	length = order["length"]
	captions = order["captions"]
	var size: Vector2i = Vector2i(int(order["size"][0]), int(order["size"][1]))
	wide = size.x > size.y
	get_tree().root.content_scale_size = Vector2i(1280, 720) if wide else Vector2i(720, 1280)
	_lines.layer = 50
	add_child(_lines)
	_write_captions()
	seed(int(shot.get("seed", 7)))
	Game.rng.seed = int(shot.get("seed", 7))
	await call("_film_" + str(shot.get("kind", shot["id"])))
	await _at(length + 0.5)
	get_tree().quit()


func _process(_delta: float) -> void:
	_frame += 1
	if player != null and is_instance_valid(player):
		player.doll.modulate.a = 1.0
		if hero.hp < 100000:
			hero.full_heal()
		if _aim.is_valid():
			_camera.global_position = (_aim.call() as Vector2).round()
			_camera.offset = player.camera.offset * 0.7
			var share: float = clampf(_now() / length, 0.0, 1.0)
			var zoom: float = lerpf(_zoom.x, _zoom.y, share)
			if not wide:
				var tall: Array = TALL[str(shot.get("kind", shot["id"]))]
				_camera.global_position += Vector2(lerpf(tall[0], tall[1], share), tall[2]) * TILE
				zoom = lerpf(tall[3], tall[4], share)
			_camera.zoom = Vector2(zoom, zoom)
	for id: int in _friends:
		_tell(id)
	_hush_friends()
	if world != null:
		for drop: Drop in world.drops():
			drop.visible = false
	_show_captions(start + _now())


## The band with the hero's face and the name of the skill, as in the game; smaller where the film is narrow.
func _announce(skill: String) -> void:
	var band: CutIn = CutIn.create(DB.skills[skill])
	_lines.add_child(band)
	if not wide:
		band.set_anchors_preset(Control.PRESET_TOP_LEFT)
		band.scale = Vector2(0.72, 0.72)
		band.position = Vector2(0, 190)
		band.size = Vector2(1000, CutIn.TALL)


## Seconds since the shot began; negative before it.
func _now() -> float:
	return (_frame - _action) / FPS


func _at(moment: float) -> void:
	while _now() < moment:
		await get_tree().process_frame


## Lets the scene settle for `seconds`, and calls that the time before the shot.
func _roll(seconds: float) -> void:
	_action = _frame + roundi(seconds * FPS)
	print("ACTION %d" % _action)


# --- Words -----------------------------------------------------------------------------------------------

func _write_captions() -> void:
	for line: Dictionary in captions:
		var label: Label = UiTheme.label(line["text"] if wide else _in_two(line["text"]), 46 if wide else 44, Color("fff6dc"), true)
		label.add_theme_constant_override("outline_size", 14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.anchor_top = 0.8 if wide else 0.765
		label.offset_top = 0
		label.offset_left = 40
		label.offset_right = -40
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lines.add_child(label)
		_words.append(label)


## Breaks a longer line in the middle, so that no word stands alone.
func _in_two(text: String) -> String:
	if text.length() < 24:
		return text
	var best: int = -1
	for i: int in text.length():
		if text[i] == " " and (best < 0 or absi(i * 2 - text.length()) < absi(best * 2 - text.length())):
			best = i
	return text.left(best) + "\n" + text.substr(best + 1)


func _show_captions(time: float) -> void:
	for i: int in _words.size():
		var line: Dictionary = captions[i]
		var share: float = clampf(minf((time - float(line["from"])) / 0.22, (float(line["to"]) - time) / 0.18), 0.0, 1.0)
		_words[i].modulate.a = share
		_words[i].offset_top = (1.0 - share) * 12.0 if time < float(line["from"]) + 0.3 else 0.0


# --- Setting a scene -------------------------------------------------------------------------------------

func _cast_hero(job: String, level: int, look: Dictionary = {"skin": 0, "hair": 4, "hair_color": 3}) -> void:
	hero = CharacterData.create("Juniper", "relaxed", look)
	TestBench.rebuild(hero, job, level, true, true)
	if level >= 95:
		TestBench.wear_class_set(hero)


func _open(map: String, spot: Vector2, facing: int = 1) -> void:
	hero.map_id = map
	if not wide:
		_dig(DB.maps[map])
	Game.begin(hero, -1)
	world = World.new()
	add_child(world)
	player = Game.player
	if not wide:
		for layer: Node in world.view.get_children():
			if layer is Parallax2D:
				for part: Node in layer.get_children():
					if (layer as Parallax2D).scroll_scale == Vector2.ZERO:  # the sky reaches down to them
						(part as Sprite2D).scale.y *= 1.5
						continue
					part.set("position", part.get("position") + Vector2(0, HORIZON))
	_clear()
	player.place(spot * TILE)
	player.facing = facing
	add_child(_camera)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.limit_left = 0
	_camera.limit_right = int(world.map.bounds().end.x)
	_camera.limit_bottom = int(world.map.bounds().end.y)
	_camera.make_current()
	_aim = _follow.bind(Vector2(0, -56))
	_hush_names()


## More ground below the map, where a tall film has its words.
func _dig(map: Dictionary) -> void:
	for ground: Array in map["solids"]:
		if ground[1] + ground[3] >= map["size"][1]:
			ground[3] += 10
	map["size"][1] += 10


func _clear() -> void:
	for monster: Monster in world.monsters().duplicate():
		monster.free()
	world._slots.clear()


func _follow(offset: Vector2) -> Vector2:
	return player.global_position + offset


func _hold(tiles: Vector2) -> Vector2:
	return tiles * TILE


func _foe(id: String, tiles: Vector2, facing: int = -1) -> Monster:
	var monster: Monster = world.spawn_monster(id, tiles * TILE)
	monster.facing = facing
	return monster


## Lives here, and has nothing against the hero.
func _calm(monster: Monster) -> void:
	monster.def = monster.def.duplicate()
	monster.def["aggro"] = 0


func _use(skill: String) -> void:
	player.cooldowns.clear()
	player.attack_lock = 0.0
	player.gauge.value = player.gauge.most() if skill != "heavenfall" and skill != "dragonfall" else player.gauge.value
	hero.full_heal()
	SkillCaster.cast(player, skill)


func _hush_names() -> void:
	for node: Node in get_tree().get_nodes_in_group("npcs"):
		for child: Node in node.get_children():
			if child is Label:
				child.visible = false
	for gate: Node in world._actors.get_children():
		if gate is Portal:
			gate.visible = false


func _light(tiles: Vector2, tint: Color, size: float, energy: float) -> PointLight2D:
	var light: PointLight2D = PointLight2D.new()
	light.texture = load("res://assets/sprites/fx/glow.png")
	light.texture_scale = size
	light.color = tint
	light.energy = energy
	light.position = tiles * TILE
	world.add_child(light)
	_lights.append(light)
	return light


func _dusk(tint: Color) -> void:
	shade = CanvasModulate.new()
	shade.color = tint
	world.add_child(shade)


func _boss_does(boss: Monster, pattern: String) -> void:
	var made: Boss = boss as Boss
	made.def = made.def.duplicate(true)
	made.def["script"]["patterns"] = [[pattern], [pattern], [pattern]]
	made.set_state(Monster.State.WINDUP)
	made._attack(player)
	made._timer = 9.0


# --- Friends ---------------------------------------------------------------------------------------------

func _gather_friends(map: String) -> void:
	Party.state = Party.State.TOGETHER
	Party.me = 1
	Party.leader = 1
	Party.members = {1: {"name": hero.name, "level": hero.level, "title": "", "look": hero.look, "gear": {}, "map": map, "class": hero.class_id}}
	for i: int in FRIENDS.size():
		var other: CharacterData = CharacterData.create(FRIENDS[i][0], "relaxed", {"skin": i, "hair": FRIENDS[i][2], "hair_color": FRIENDS[i][3]})
		TestBench.rebuild(other, FRIENDS[i][1], 100, true, true)
		TestBench.wear_class_set(other)
		var gear: Dictionary = {}
		for slot: String in other.equipment:
			gear[slot] = str(other.equipment[slot]["id"])
		Party.members[i + 2] = {"name": other.name, "level": 100, "title": "", "look": other.look, "gear": gear, "map": map, "class": FRIENDS[i][1]}
		Party.places[i + 2] = SharedMap.key_of(map)


func _tell(id: int) -> void:
	var pose: Array = _friends[id]
	world.shared._hear_move(id, world.shared.place, PackedFloat32Array([pose[0] * TILE, pose[1] * TILE, pose[2], PaperDoll.ANIMS.keys().find(pose[3]), 1.0, 0.0, 1.0, 0.0]))


func _hush_friends() -> void:
	for id: int in _friends:
		if world.shared != null and world.shared.ally(id) != null:
			world.shared.ally(id)._plate.visible = false


## A friend's skill, as it looks when their game reports it.
func _friend_casts(id: int, skill: String) -> void:
	var friend: Ally = world.shared.ally(id)
	var look: Dictionary = DB.effects.get(skill, {})
	var tint: Color = Color(str(DB.skills[skill]["tint"]))
	friend.swing(str(look.get("gesture", "swing")), 0.55)
	Sound.play(str(look.get("sound", "swing")))
	if look.has("cast"):
		world.fx(look["cast"], friend.global_position, tint, friend.facing, friend)


# --- Shots -----------------------------------------------------------------------------------------------

## Hearthwick before dawn. The lanterns go out one by one, and the elder looks at the hero.
func _film_night() -> void:
	_cast_hero("novice", 1)
	var town: Dictionary = DB.maps["hearthwick"]
	town["props"].append({"id": "campfire", "x": 27.5, "y": 20})
	for x: float in [21.0, 34.0]:
		town["props"].append({"id": "lamp", "x": x, "y": 20})
	for npc: Dictionary in town["npcs"]:
		npc["x"] = {"elder_maren": 25.4, "pim": 32.2, "tessa": 44.0, "bram": 14.0}.get(npc["id"], 62.0)
		npc["y"] = 20
	_open("hearthwick", Vector2(30, 20), -1)
	_dusk(NIGHT)
	for x: float in [18.0, 21.0, 24.0, 34.0, 44.0]:
		_light(Vector2(x, 18.0), Color("ffb85c"), 1.5, 0.75)
	var fire: PointLight2D = _light(Vector2(27.5, 19.3), Color("ff9a4a"), 1.7, 0.9)
	_zoom = Vector2(1.8, 2.7)
	_aim = func() -> Vector2:
		var share: float = smoothstep(0.0, 1.0, _now() / length)
		return _hold(Vector2(28.0, 16.4)).lerp(_hold(Vector2(27.7, 17.8)), share)
	_roll(1.2)
	player.gesture("sit")
	for i: int in 5:
		_go_dark([4, 0, 3, 1, 2][i] as int, 3.2 + i * 0.16)
	await _at(4.1)
	Sound.play("puff")
	create_tween().tween_property(fire, "energy", 0.4, 0.4)
	create_tween().tween_property(shade, "color", NIGHT.darkened(0.35), 0.4)
	await _at(4.25)
	player.gesture("wave")
	player._gesture = ""
	player.facing = -1


func _go_dark(index: int, moment: float) -> void:
	await _at(moment)
	Sound.play("puff")
	create_tween().tween_property(_lights[index], "energy", 0.0, 0.12)


## One of four strides on the way, better dressed each time.
func _film_run() -> void:
	_cast_hero(shot["job"], int(shot["level"]))
	_open(shot["map"], Vector2(shot["x"], shot["y"]) - Vector2(8.4 if shot.get("mount", false) else 5.4, 0))
	_zoom = Vector2(2.0, 2.0)
	var level: float = (float(shot["y"]) - 1.7) * TILE
	_aim = func() -> Vector2: return Vector2(player.global_position.x + 50.0, level)
	_roll(1.1)
	if shot.get("mount", false):
		player.toggle_mount()
	Engine.time_scale = 1.7  # a trailer has no time to walk
	await _at(-0.5)
	Input.action_press("move_right")
	# Off the ledge, wherever the hero is by then.
	while player.global_position.x < (float(shot["x"]) - 0.6) * TILE and _now() < length:
		await get_tree().process_frame
	Input.action_press("jump")


## One job, one skill, right on the beat.
func _film_skill() -> void:
	if shot["job"] == "wyrmlord":
		_cast_hero("wyrmlord", 100)  # the hero of the whole trailer
	else:
		_cast_hero(shot["job"], 100, {"skin": hash(shot["id"]) % 4, "hair": hash(shot["id"]) % 6, "hair_color": hash(shot["id"]) % 11})
	var spot: Vector2 = Vector2(shot["x"], shot["y"])
	if spot == Vector2.ZERO:
		var begin: Array = DB.maps[shot["map"]]["start"]
		spot = Vector2(begin[0], begin[1]) + Vector2(4, 0)
	_open(shot["map"], spot)
	for i: int in 5:
		var foe: Monster = _foe(shot["foes"], spot + Vector2(3.2 + i * 1.7, 0) if wide else spot + Vector2(2.6 + i * 1.2, 0))
		foe.span = Vector2(foe.position.x - 6.0, foe.position.x + 6.0)
	_zoom = Vector2(1.95, 2.1)
	_aim = _hold.bind(spot + Vector2(3.6, -2.4))
	_roll(maxf(0.9, float(shot["lead"]) + 0.6))
	await _at(-float(shot["lead"]))
	_use(shot["skill"])
	await _at(length * 0.5)
	_use("skewer" if shot["job"] == "wyrmlord" else shot["skill"])


## Under water, on the seahorse.
func _film_swim() -> void:
	_cast_hero("wyrmlord", 100)
	_open("unsent_reef", Vector2(43, 36))
	for at: Vector2 in [Vector2(53, 33), Vector2(58, 32.5), Vector2(51, 40.5), Vector2(56, 40.5)]:
		_calm(_foe("letter_ray", at))
	_calm(_foe("lampshade_jelly", Vector2(55, 38.5)))
	_zoom = Vector2(1.9, 1.75)
	_aim = _follow.bind(Vector2(80, -30))
	_roll(1.1)
	player.toggle_mount()
	Engine.time_scale = 1.35
	await _at(-0.8)
	Input.action_press("move_right")
	for i: int in 8:
		await _at(-0.5 + i * 0.4)
		Input.action_press("jump")
		await _at(-0.35 + i * 0.4)
		Input.action_release("jump")


## The lamp of the lighthouse turns, and something is there.
func _film_lethea() -> void:
	_cast_hero("wyrmlord", 100)
	DB.maps["driftlight"]["npcs"].clear()
	_open("driftlight", Vector2(29.5, 18))
	_dusk(Color(0.24, 0.28, 0.5))
	var whale: Sprite2D = Sprite2D.new()
	whale.texture = load(Monster.DIR + "lethea.png")
	whale.hframes = 6
	whale.vframes = 2
	whale.scale = Vector2.ONE * 600.0 / (whale.texture.get_width() / 6.0)
	whale.flip_h = true
	whale.modulate = Color(0.12, 0.15, 0.3, 0.55)
	# Only what is above the water shows.
	var sea: Control = Control.new()
	sea.clip_contents = true
	sea.size = Vector2(1000, 900)
	sea.position = Vector2(36.4 * TILE, 15.7 * TILE - 900.0)
	sea.z_index = -10
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sea.add_child(whale)
	world.add_child(sea)
	var foam: Line2D = Line2D.new()
	foam.width = 5.0
	foam.default_color = Color(1.6, 1.8, 1.5, 0.6)
	foam.z_index = -9
	world.add_child(foam)
	var top: Vector2 = Vector2(35.0, 11.2) * TILE
	var lamp: PointLight2D = _light(top / TILE, Color("ffe2a0"), 1.6, 0.9)
	_light(Vector2(29.5, 16.8), Color("ffd9a0"), 1.2, 0.5)
	lamp.position = top
	var beam: Polygon2D = Polygon2D.new()
	beam.polygon = PackedVector2Array([Vector2(0, -5), Vector2(680, -190), Vector2(680, 190), Vector2(0, 5)])
	beam.vertex_colors = PackedColorArray([Color(1, 0.93, 0.7, 0.75), Color(1, 0.93, 0.7, 0.0), Color(1, 0.93, 0.7, 0.0), Color(1, 0.93, 0.7, 0.75)])
	beam.position = top
	beam.z_index = -8
	var glow: CanvasItemMaterial = CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	beam.material = glow
	world.add_child(beam)
	_zoom = Vector2(1.5, 1.62)
	_aim = func() -> Vector2: return _hold(Vector2(35, 13.6)).lerp(_hold(Vector2(37.5, 13.2)), clampf(_now() / length, 0.0, 1.0))
	_roll(0.6)
	while _now() < length + 0.4:
		var turn: float = clampf(_now() / 0.95, 0.0, 1.0)
		beam.rotation = lerpf(-PI * 0.95, 0.12, ease(turn, -1.8))
		whale.frame = floori(maxf(0.0, _now() + 1.0) * 5.0) % 4
		whale.position = Vector2(43.6 * TILE, 11.7 * TILE + lerpf(60.0, 0.0, turn) + sin(_now() * 1.6) * 5.0) - sea.position
		foam.clear_points()
		for i: int in 40:
			foam.add_point(Vector2(37.4 * TILE + i * 11.0, 15.7 * TILE + sin(i * 0.9 + _now() * 5.0) * 2.5))
		var seen: float = smoothstep(0.75, 1.0, turn)
		whale.modulate = Color(0.12, 0.15, 0.3, 0.55).lerp(Color(3.2, 2.9, 1.8, 1.0), seen)
		if turn >= 1.0 and not beam.has_meta("cry"):
			beam.set_meta("cry", true)
			_deep_cry()
			world.shake(4.0)
		await get_tree().process_frame


func _deep_cry() -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = load("res://assets/audio/sfx/roar.wav")
	voice.pitch_scale = 0.42
	voice.bus = "Sfx"
	add_child(voice)
	voice.play()


## A pillar of lightning, and the hero is no longer there.
func _film_nimbus() -> void:
	_cast_hero("wyrmlord", 100)
	_open("eye_of_the_storm", Vector2(32, 20))
	var boss: Monster = _foe("nimbus", Vector2(40, 20))
	_zoom = Vector2(1.75, 1.9)
	_aim = _hold.bind(Vector2(36.8, 17.0))
	_roll(1.3)
	await _at(-0.62)
	_boss_does(boss, "line")
	await _at(0.12)
	_use("vault")
	Input.action_press("move_right")
	await _at(0.42)
	_use("wyrm_breath")


func _film_stargazer() -> void:
	_cast_hero("wyrmlord", 100)
	_open("the_observatory", Vector2(24, 20))
	var boss: Monster = _foe("stargazer", Vector2(32, 20))
	_zoom = Vector2(1.75, 1.9)
	_aim = _hold.bind(Vector2(28.4, 17.0))
	_roll(1.4)
	await _at(-0.8)
	_boss_does(boss, "curtain")
	await _at(-0.2)
	_boss_does(boss, "fan")
	await _at(0.1)
	_use("skyrend")
	await _at(0.6)
	_use("dragon_sweep")


## The strongest skill of the main hero, on the one who took the morning.
func _film_aurelion() -> void:
	_cast_hero("wyrmlord", 100)
	_open("antler_crown", Vector2(28, 20))
	var boss: Monster = _foe("aurelion", Vector2(34, 20))
	_zoom = Vector2(1.65, 1.95)
	_aim = _hold.bind(Vector2(32, 16.4))
	_roll(1.4)
	await _at(-0.5)
	_boss_does(boss, "fan")
	await _at(0.15)
	_use("dragonfall")


func _party_scene(map: String, spot: Vector2, places: Array) -> void:
	_cast_hero("wyrmlord", 100)
	_gather_friends(map)
	_open(map, spot)
	for i: int in places.size():
		_friends[i + 2] = places[i]


## The blow is meant for one of them, so all of them take it.
func _film_share() -> void:
	_party_scene("dreaming_roots", Vector2(26, 20), [[23.0, 20.0, 1, "walk"], [31.0, 20.0, -1, "walk"], [21.0, 20.0, 1, "walk"]])
	var boss: Monster = _foe("nidra", Vector2(35, 20))
	_zoom = Vector2(1.7, 1.85)
	_aim = _hold.bind(Vector2(29.8, 17.0))
	_roll(1.6)
	await _at(-0.8)
	world.mark_heroes(boss, "share", [1], 1.72)
	boss.set_state(Monster.State.WINDUP)
	_walk_friend(2, 25.0, -0.3, 0.55)
	_walk_friend(3, 27.3, -0.3, 0.6)
	_walk_friend(4, 24.2, -0.3, 0.7)
	await _at(0.95)
	player.gesture("cheer")
	for id: int in _friends:
		_friends[id][3] = "cheer"


func _walk_friend(id: int, to: float, from: float, until: float) -> void:
	await _at(from)
	var begin: float = _friends[id][0]
	_friends[id][2] = 1 if to > begin else -1
	_friends[id][3] = "walk"
	while _now() < until:
		_friends[id][0] = lerpf(begin, to, clampf((_now() - from) / (until - from), 0.0, 1.0))
		await get_tree().process_frame
	if _friends[id][3] == "walk":
		_friends[id][3] = "idle"
		_friends[id][2] = 1


## Heart lanterns keep the boss safe until all of them are broken.
func _film_lanterns() -> void:
	_party_scene("dreaming_roots", Vector2(21.0, 20), [[41.4, 20.0, -1, "idle"], [27.0, 20.0, -1, "idle"], [35.6, 20.0, 1, "idle"]])
	var boss: Monster = _foe("nidra", Vector2(31, 20))
	var wards: Array[Monster] = []
	for x: float in [23.0, 25.0, 37.6, 39.4]:
		var ward: Monster = _foe("heart_ward", Vector2(x, 20))
		ward.hp = 1
		wards.append(ward)
	_zoom = Vector2(1.6, 1.75)
	_aim = _hold.bind(Vector2(31.2, 16.8))
	_roll(1.4)
	_break(wards[0], 1, "skewer", 0.12)
	_break(wards[1], 3, "titans_blow", 0.4)
	_break(wards[2], 4, "star_bolt", 0.7)
	_break(wards[3], 2, "dawn_lance", 0.95)
	await _at(1.1)
	boss.set_state(Monster.State.HIT)
	world.shake(9.0)


func _break(ward: Monster, by: int, skill: String, moment: float) -> void:
	await _at(moment - 0.2)
	if by == 1:
		player.swing("stab", 0.4)
		Sound.play("blade_thrust")
	else:
		_friend_casts(by, skill)
	await _at(moment)
	if is_instance_valid(ward) and ward.is_hittable():
		world.vfx("impact", ward.center(), Color("ff9fb4"), 1, 1.6)
		world.shake(4.0)
		Sound.play("glass_burst")
		ward._die()


## All four together, and then a dance.
func _film_party() -> void:
	_party_scene("dreaming_roots", Vector2(25.5, 20), [[23.6, 20.0, 1, "idle"], [27.4, 20.0, 1, "idle"], [22.0, 20.0, 1, "idle"]])
	var boss: Monster = _foe("nidra", Vector2(32.5, 20))
	_zoom = Vector2(1.55, 1.85)
	_aim = func() -> Vector2: return _hold(Vector2(28.5, 16.6)).lerp(_hold(Vector2(26.0, 17.4)), smoothstep(0.35, 1.1, _now()))
	_roll(1.4)
	await _at(-0.35)
	_use("dragon_sweep")
	_friend_casts(3, "titans_blow")
	await _at(-0.2)
	_friend_casts(2, "sunspear")
	_friend_casts(4, "star_bolt")
	await _at(0.1)
	world.vfx("impact", boss.center(), Color("fff0b0"), 1, 3.0)
	world.shake(12.0)
	boss._die()
	await _at(0.62)
	player.attack_lock = 0.0
	player.velocity = Vector2.ZERO
	player.place(Vector2(25.5, 20) * TILE)
	player.gesture("dance")
	for id: int in _friends:
		_friends[id][3] = "dance"


## The morning comes back to the place where the trailer began, and everybody is asleep for it.
func _film_morning() -> void:
	DB.maps["hearthwick"]["props"].append({"id": "campfire", "x": 27.5, "y": 20})
	_party_scene("hearthwick", Vector2(25.6, 20), [[23.8, 20.0, 1, "nap"], [29.6, 20.0, -1, "sit"], [31.6, 20.0, -1, "nap"]])
	get_tree().call_group("npcs", "hide")
	_dusk(NIGHT)
	var fire: PointLight2D = _light(Vector2(27.5, 19.3), Color("ff9a4a"), 1.7, 0.7)
	var sun: PointLight2D = _light(Vector2(36, 12), Color("ffd08a"), 9.0, 0.0)
	_zoom = Vector2(2.4, 1.6)
	_aim = func() -> Vector2: return _hold(Vector2(27.6, 17.7)).lerp(_hold(Vector2(28.4, 15.2)), smoothstep(0.0, 1.0, _now() / (length * 0.7)))
	_make_logo()
	_roll(1.0)
	player.gesture("nap")
	await _at(-0.3)
	var dawn: Tween = create_tween().set_parallel()
	dawn.tween_property(shade, "color", Color(1.0, 0.92, 0.82), 1.9).set_trans(Tween.TRANS_SINE)
	dawn.tween_property(fire, "energy", 0.0, 1.5)
	dawn.tween_property(sun, "energy", 0.35, 2.2)
	await _at(1.75)
	var rise: Tween = create_tween().set_parallel()
	rise.tween_property(_logo, "modulate:a", 1.0, 0.45)
	rise.tween_property(_logo, "scale", Vector2.ONE, 0.6).from(Vector2(0.9, 0.9)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sound.play("chime")


func _make_logo() -> void:
	_logo = VBoxContainer.new()
	(_logo as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_logo.anchor_bottom = 0.62
	_logo.offset_bottom = 0
	_logo.modulate.a = 0.0
	var size: Vector2 = Vector2(1280, 720) if wide else Vector2(720, 1280)
	_logo.pivot_offset = Vector2(size.x * 0.5, size.y * 0.31)
	for row: Array in [["Aurora Wood", 132 if wide else 104, "fff3d6", 30], ["Play free in your browser", 40, "ffe08a", 14]]:
		var label: Label = UiTheme.label(row[0], row[1], Color(row[2]), true)
		label.add_theme_constant_override("outline_size", row[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_logo.add_child(label)
	_lines.add_child(_logo)
