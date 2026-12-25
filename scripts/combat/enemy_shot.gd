class_name EnemyShot
extends Projectile
## A monster's shot. The `shot` block in monsters.json picks its art, its size and how it moves:
## straight, wave, homing, boomerang, lob, bounce, ground or drop. Every one keeps a dark red rim, so it reads as danger.

const RIM: String = "5a1426"
const GRAVITY: float = 760.0
const TURN: float = 1.35  # how fast a homing shot steers, in radians a second
const HOME_FOR: float = 1.9
const SPLASH: float = 34.0

var def: Dictionary = {}
var motion: String = "straight"
var inflicts: bool = true
var _age: float = 0.0
var _wait: float = 0.0
var _fall: Vector2 = Vector2.ZERO
var _origin: Vector2 = Vector2.ZERO
var _middle: Vector2 = Vector2.ZERO
var _side: float = 1.0
var _bounces: int = 0
var _goal: Vector2 = Vector2.INF
var _layer: Fx = null


## `goal` is where a lobbed shot comes down. `side` mirrors a waving shot.
func arm(shot_def: Dictionary, way: Vector2, goal: Vector2, side: float = 1.0) -> void:
	def = shot_def
	motion = str(def.get("motion", "straight"))
	direction = way
	speed = float(def["speed"])
	reach = float(def["range"]) * 1.4
	_side = side
	_wait = float(def.get("aim", 0.0))
	_bounces = int(def.get("bounces", 0))
	_goal = goal
	_layer = Fx.new()
	var size: float = float(def.get("size", 18.0))
	_layer.setup({"shape": "missile", "kind": str(def.get("art", "orb")), "len": size, "spin": float(def.get("spin", 0.0)),
		"loop": true, "edge": RIM, "core": str(def.get("core", "ffffff")), "z": 1}, Color(str(def["tint"])))
	add_child(_layer)


func _ready() -> void:
	_origin = global_position
	_middle = global_position
	if motion == "lob":
		var time: float = clampf(absf(_goal.x - _origin.x) / speed, 0.55, 1.25)
		_fall = Vector2((_goal.x - _origin.x) / time, (_goal.y - _origin.y) / time - 0.5 * GRAVITY * time)
	elif motion == "drop":
		_fall = Vector2(direction.x * speed * 0.35, 0.0)
	_turn()


func _turn() -> void:
	var way: Vector2 = _fall if motion in ["lob", "drop"] else direction
	if not def.has("spin") and not str(def.get("art", "orb")) in ["note", "bubble", "page", "flame", "glob"]:
		_layer.rotation = way.angle()
	elif way.x < 0.0 and str(def.get("art", "")) == "page":
		_layer.scale.x = -1.0


func _physics_process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		queue_redraw()
		if _wait <= 0.0:
			Sound.play("shoot")
		return
	_age += delta
	var from: Vector2 = global_position
	match motion:
		"wave":
			_middle += direction * speed * delta
			global_position = _middle + direction.orthogonal() * sin(_age * 7.0) * float(def.get("sway", 26.0)) * _side
		"homing":
			if _age < HOME_FOR and Game.player != null and not Game.player.style.hidden():
				direction = direction.rotated(clampf(direction.angle_to(global_position.direction_to(Game.player.center())), -TURN * delta, TURN * delta))
			global_position += direction * speed * delta
		"boomerang":
			# Slows down, hangs at the far end and comes back.
			var turn: float = float(def["range"]) / speed
			var pace: float = 1.6 * cos(clampf(_age / turn, 0.0, 2.0) * PI * 0.5)
			global_position += direction * speed * pace * delta + direction.orthogonal() * _side * 26.0 * delta * signf(pace)
			if _age > turn * 2.0:
				queue_free()
				return
		"lob", "drop":
			_fall.y += GRAVITY * delta * (0.6 if motion == "drop" else 1.0)
			global_position += _fall * delta
		"bounce":
			_bounce(delta)
		"ground":
			global_position.x += direction.x * speed * delta
			var floor_y: float = Game.world.map.floor_below(global_position - Vector2(0, 30))
			if floor_y - _origin.y > 40.0:
				_burst()
				return
			global_position.y = floor_y - float(def.get("size", 18.0)) * 0.5
		_:
			global_position += direction * speed * delta
	_travelled += from.distance_to(global_position)
	_turn()
	if motion in ["lob", "drop"]:
		queue_redraw()
	var path: Rect2 = Rect2(from, Vector2.ZERO).expand(global_position).grow(maxf(7.0, float(def.get("size", 18.0)) * 0.36))
	var player: Player = Game.player
	if player != null and path.intersects(player.hurt_rect()):
		player.hurt(source, attack, from.x - signf(direction.x) * 40.0, true, self)
		queue_free()
		return
	if not Game.world.pillars.is_empty() and Game.world.pillar_in(path) != null:
		_burst()
		return
	if motion in ["lob", "drop"] and _fall.y > 0.0:
		var ground: float = Game.world.map.floor_below(from - Vector2(0, 6))
		if global_position.y >= ground - 4.0:
			global_position.y = ground - 4.0
			_splash()
			return
	if motion != "ground" and motion != "bounce" and Game.world.map.is_solid(_cell(global_position)) \
			or motion == "ground" and Game.world.map.is_solid(_cell(global_position - Vector2(0, 8))):
		_burst()
	elif _travelled >= reach and motion not in ["lob", "drop", "boomerang"]:
		queue_free()


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / MapData.TILE).floor())


func _bounce(delta: float) -> void:
	var step: Vector2 = direction * speed * delta
	var map: MapData = Game.world.map
	var turned: bool = false
	if map.is_solid(_cell(global_position + Vector2(step.x, 0))):
		direction.x = -direction.x
		turned = true
	if map.is_solid(_cell(global_position + Vector2(0, step.y))):
		direction.y = -direction.y
		turned = true
	if turned:
		_bounces -= 1
		Game.world.vfx("hit", global_position, Color(str(def["tint"])), 1, 0.5)
		if _bounces < 0:
			queue_free()
		return
	global_position += step


## Where a lobbed shot bursts, everything close by is caught.
func _splash() -> void:
	var player: Player = Game.player
	var radius: float = float(def.get("splash", SPLASH))
	if player != null and Rect2(global_position - Vector2(radius, 26), Vector2(radius * 2.0, 30)).intersects(player.hurt_rect()):
		player.hurt(source, attack, global_position.x, true, self)
	_burst(radius / 40.0)


func _burst(size: float = 0.7) -> void:
	Game.world.vfx("impact" if motion == "lob" else "hit", global_position, Color(str(def["tint"])), 1, size)
	queue_free()


func _draw() -> void:
	var warn: Color = Color(1.0, 0.92, 0.2) if Settings.get_value("safe_colors") else Color(1.0, 0.35, 0.25)
	if _wait > 0.0:
		# The line of an aimed shot, thin at first and full just before it flies.
		var ready: float = 1.0 - _wait / float(def["aim"])
		draw_line(Vector2.ZERO, direction * reach, Color(warn, 0.45 + 0.4 * ready), 2.0 + 3.0 * ready)
	elif motion == "lob":
		var spot: Vector2 = _goal - global_position
		draw_set_transform(spot, 0.0, Vector2(1.0, 0.28))
		draw_arc(Vector2.ZERO, float(def.get("splash", SPLASH)), 0.0, TAU, 24, Color(warn, 0.85), 4.0)
		draw_set_transform(Vector2.ZERO)
