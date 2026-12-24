class_name Course
extends Node2D
## A timed obstacle course laid over a map: rafts, sinking pads, water spouts, lamps to return to, and a
## bell at the end. Every hero moves alike here, so it asks for good timing and never for good gear.

const DIR: String = "res://assets/sprites/props/"
const LAMP_REACH: float = 40.0
const BELL_REACH: float = 34.0
const MIST: Color = Color("bfe9dc")

var def: Dictionary = {}
var walk: float = 170.0
var jump: float = 560.0
var running: bool = false
var finished: bool = false
var time: float = 0.0
var falls: int = 0
var lamp: int = -1
var pads: Array[SinkingPad] = []
var rafts: Array[Raft] = []
var spouts: Array[WaterSpout] = []
var _lamps: Array[Sprite2D] = []
var _bell: Sprite2D = null
var _clock: float = 0.0


func _ready() -> void:
	walk = float(def["walk"])
	jump = float(def["jump"])
	for entry: Dictionary in def["rafts"]:
		var raft: Raft = Raft.new()
		raft.def = entry
		rafts.append(raft)
		add_child(raft)
	for entry: Array in def["pads"]:
		var pad: SinkingPad = SinkingPad.new()
		pad.position = Vector2(float(entry[0]) + SinkingPad.TILES * 0.5, float(entry[1])) * MapData.TILE
		pads.append(pad)
		add_child(pad)
	for entry: Dictionary in def["spouts"]:
		var spout: WaterSpout = WaterSpout.new()
		spout.position = MapData.feet(float(entry["x"]), float(entry["y"]))
		spout.every = float(entry["every"])
		spout.offset = float(entry["phase"])
		spouts.append(spout)
		add_child(spout)
	for entry: Array in def["lamps"]:
		var post: Sprite2D = standing("lamp", MapData.feet(float(entry[0]), float(entry[1])))
		post.modulate = Color("6f7f8f")
		post.z_index = -6
		_lamps.append(post)
		add_child(post)
	_bell = standing("moonbell", MapData.feet(float(def["bell"][0]), float(def["bell"][1])))
	_bell.z_index = -6
	add_child(_bell)
	_add_mist()


## A prop picture with its ground line on `feet`.
static func standing(art: String, feet: Vector2) -> Sprite2D:
	var spec: Dictionary = DB.read_json(DIR + "manifest.json")[art]
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = load(DIR + art + ".png")
	var factor: float = float(spec["world"]) / sprite.texture.get_width()
	sprite.scale = Vector2(factor, factor)
	sprite.position = feet - Vector2(0, (float(spec["anchor"]) - 0.5) * sprite.texture.get_height() * factor)
	return sprite


## Pale mist hides the drop, so it is clear where falling begins.
func _add_mist() -> void:
	var bounds: Rect2 = Game.world.map.bounds()
	var band: Polygon2D = Polygon2D.new()
	var top: float = bounds.end.y - 110.0
	band.polygon = PackedVector2Array([Vector2(0, top), Vector2(bounds.end.x, top), bounds.end, Vector2(0, bounds.end.y)])
	band.vertex_colors = PackedColorArray([Color(MIST, 0.0), Color(MIST, 0.0), Color(MIST, 0.95), Color(MIST, 0.95)])
	band.z_index = 8
	add_child(band)


func _physics_process(delta: float) -> void:
	_clock += delta
	var player: Player = Game.player
	if player == null or Game.world.map == null:
		return
	var feet: Vector2 = player.global_position
	for spout: WaterSpout in spouts:
		if spout.touches(player.hurt_rect()):
			player.splash(spout.global_position.x)
	if finished:
		return
	if not running:
		if feet.x > float(def["gate"]) * MapData.TILE:
			running = true
		return
	time += delta
	if feet.x < float(def["gate"]) * MapData.TILE - 24.0 and lamp < 0 and player.is_on_floor():
		reset()
		return
	if not player.is_on_floor():
		return
	for i: int in range(lamp + 1, _lamps.size()):
		var post: Vector2 = MapData.feet(float(def["lamps"][i][0]), float(def["lamps"][i][1]))
		if absf(feet.x - post.x) < LAMP_REACH and absf(feet.y - post.y) < 8.0:
			_light(i, post)
	if feet.distance_to(MapData.feet(float(def["bell"][0]), float(def["bell"][1]))) < BELL_REACH:
		_finish()


func _light(index: int, spot: Vector2) -> void:
	lamp = index
	for i: int in index + 1:
		_lamps[i].modulate = Color.WHITE
	Game.player.set_return(spot)
	Sound.play("chime")
	Game.world.vfx("aura", spot - Vector2(0, 40), Color("ffe3a0"), 1, 0.8)
	Game.toast("The lamp will catch you here", Color("ffe3a0"))


## The hero dropped into the mist and is back at the last lamp.
func fell() -> void:
	if running and not finished:
		falls += 1
	for pad: SinkingPad in pads:
		pad.restore()


func reset() -> void:
	running = false
	finished = false
	time = 0.0
	falls = 0
	lamp = -1
	for post: Sprite2D in _lamps:
		post.modulate = Color("6f7f8f")
	for pad: SinkingPad in pads:
		pad.restore()


## Back to the first step for another try.
func restart() -> void:
	reset()
	Game.player.place(MapData.feet(float(Game.world.map.def["start"][0]), float(Game.world.map.def["start"][1])))


static func best() -> float:
	return float(Game.hero.flags.get("moonbell_best", 0.0))


static func clock(seconds: float) -> String:
	return "%d:%04.1f" % [floori(seconds / 60.0), fmod(floorf(seconds * 10.0) / 10.0, 60.0)]


func medal(seconds: float) -> String:
	return "gold" if seconds <= float(def["gold"]) else ("silver" if seconds <= float(def["silver"]) else "")


func status_text() -> String:
	if not running and not finished:
		return "The clock starts with your first jump" + ("" if best() <= 0.0 else "  ·  best " + clock(best()))
	return clock(time) + ("  ·  falls %d" % falls if falls > 0 else "") + ("" if best() <= 0.0 else "  ·  best " + clock(best()))


func _finish() -> void:
	finished = true
	Sound.play("quest")
	Game.world.shake(3.0)
	Game.world.vfx("aura", _bell.position, Color("d8f3fb"), 1, 2.2)
	Game.player.doll.face.express("happy", 2.0)
	var swing: Tween = _bell.create_tween()
	for angle: float in [0.09, -0.07, 0.05, -0.03, 0.0]:
		swing.tween_property(_bell, "rotation", angle, 0.16)
	var flags: Dictionary = Game.hero.flags
	Game.toast("The Moonbell rings! " + clock(time), Color("d8f3fb"))
	if best() <= 0.0 or time < best():
		if best() > 0.0:
			Game.toast("A new best time", Color("ffe07a"))
		flags["moonbell_best"] = time
	if medal(time) != "" and not flags.get("moonbell_silver", false):
		flags["moonbell_silver"] = true
		Game.hero.coins += int(def["silver_coins"])
		Game.toast("Silver time! +%d coins" % int(def["silver_coins"]), Color("d6e4ee"))
	if medal(time) == "gold" and not flags.get(PaperDoll.AURORA_FLAG, false):
		flags[PaperDoll.AURORA_FLAG] = true
		Game.toast("Gold time! Stylists can now give you Aurora hair", Color("ffd84d"))
	Events.inventory_changed.emit()
	Game.save()


## Drifts between two points, easing at both ends.
class Raft:
	extends AnimatableBody2D

	var def: Dictionary = {}
	var _from: Vector2 = Vector2.ZERO
	var _to: Vector2 = Vector2.ZERO
	var _time: float = 0.0

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var width: float = float(def["width"])
		_from = Vector2(float(def["from"][0]) + width * 0.5, float(def["from"][1])) * MapData.TILE
		_to = Vector2(float(def["to"][0]) + width * 0.5, float(def["to"][1])) * MapData.TILE
		_time = float(def["phase"]) * float(def["time"])
		position = _at(_time)
		MapView._box(self, Rect2(-width * 0.5, 0, width, 0.25), true)
		var art: Sprite2D = Course.standing("raft", Vector2(0, 16))
		art.z_index = -4
		add_child(art)

	func _at(moment: float) -> Vector2:
		return _from.lerp(_to, 0.5 - 0.5 * cos(TAU * moment / float(def["time"])))

	func _physics_process(delta: float) -> void:
		_time += delta
		position = _at(_time)

	## Where the deck will be, for tests that plan a jump.
	func ahead(seconds: float) -> Vector2:
		return _at(_time + seconds)


## A lily pad that shakes underfoot, sinks, and floats back up a little later.
class SinkingPad:
	extends StaticBody2D

	const TILES: float = 2.0
	const HOLD: float = 0.65
	const AWAY: float = 2.2

	var _art: Sprite2D = null
	var _rest: Vector2 = Vector2.ZERO
	var _stood: float = -1.0

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		MapView._box(self, Rect2(-TILES * 0.5, 0, TILES, 0.25), true)
		_art = Course.standing("lily_float", Vector2(0, 16))
		_art.z_index = -4
		_rest = _art.position
		add_child(_art)

	func is_up() -> bool:
		return _stood < HOLD

	func restore() -> void:
		_stood = -1.0
		collision_layer = 2
		_art.position = _rest
		_art.modulate.a = 1.0

	func _physics_process(delta: float) -> void:
		var player: Player = Game.player
		if _stood < 0.0:
			if player != null and player.is_on_floor() and absf(player.global_position.y - global_position.y) < 3.0 \
					and absf(player.global_position.x - global_position.x) < TILES * MapData.TILE * 0.5 + 10.0:
				_stood = 0.0
				Sound.play("rustle")
			return
		_stood += delta
		if _stood < HOLD:
			_art.position = _rest + Vector2(sin(_stood * 60.0) * 1.8, _stood / HOLD * 3.0)
			return
		collision_layer = 0
		var gone: float = _stood - HOLD
		_art.position = _rest + Vector2(0, minf(gone * 90.0, 40.0))
		_art.modulate.a = clampf(1.0 - gone * 3.0, 0.0, 1.0)
		if gone > AWAY - 0.35:  # rises again, so its return can be seen coming
			_art.position = _rest + Vector2(0, (AWAY - gone) / 0.35 * 16.0)
			_art.modulate.a = 1.0 - clampf((AWAY - gone) / 0.35, 0.0, 1.0)
		if gone >= AWAY:
			restore()


## A jet of water on a steady beat. Bubbles warn before it rises; it knocks heroes back but does no harm.
class WaterSpout:
	extends Node2D

	const WARN: float = 0.7
	const BLOW: float = 0.7
	const SIZE: Vector2 = Vector2(26, 100)

	var every: float = 2.4
	var offset: float = 0.0
	var _time: float = 0.0
	var _jet: Sprite2D = Sprite2D.new()

	func _ready() -> void:
		z_index = 6
		_time = offset * every
		_jet.texture = load(Hazard.DIR + "hazard_geyser.png")
		_jet.visible = false
		add_child(_jet)

	## How high the water stands, 0 to 1.
	func rise() -> float:
		var into: float = _time - (every - BLOW)
		return clampf(into / 0.12, 0.0, 1.0) * clampf((BLOW - into) / 0.2, 0.0, 1.0)

	## Seconds until the next jet, or 0 while it blows.
	func wait() -> float:
		return maxf(0.0, every - BLOW - _time)

	func touches(body: Rect2) -> bool:
		var tall: float = SIZE.y * rise()
		return tall > 12.0 and Rect2(global_position + Vector2(-SIZE.x * 0.5, -tall), Vector2(SIZE.x, tall)).intersects(body)

	func _physics_process(delta: float) -> void:
		var before: bool = rise() > 0.0
		_time = fmod(_time + delta, every)
		var up: float = rise()
		if up > 0.0 and not before and Game.player != null and absf(Game.player.global_position.x - global_position.x) < 420.0:
			Sound.play("puff")
		_jet.visible = up > 0.0
		if up > 0.0:
			var factor: float = SIZE.y * 1.08 / _jet.texture.get_height()
			_jet.scale = Vector2(factor, factor * up)
			_jet.position.y = -SIZE.y * 0.54 * up
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 15.0, Color("3a5f6e"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 12.0, Color("8fdcec"), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		var left: float = every - BLOW - _time
		if left > 0.0 and left < WARN:
			var fill: float = 1.0 - left / WARN
			for i: int in 5:
				var climb: float = fmod(_time * 1.8 + i * 0.37, 1.0)
				draw_circle(Vector2(sin(i * 2.4) * 9.0, -climb * 30.0 * (0.5 + fill)), 2.0 + 2.5 * fill, Color(0.85, 0.97, 1.0, 1.0 - climb), true, -1.0, true)
