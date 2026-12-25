class_name Monster
extends Node2D
## Data-driven enemy. Ground monsters live on the surface span they spawned on, so they
## need no physics body. The `behavior` field in monsters.json picks the movement logic.

signal died(monster: Monster)

enum State { ROAM, WINDUP, CHARGE, RECOVER, HIT, DEAD }

const DIR: String = "res://assets/sprites/monsters/"
const FRAMES: Dictionary = {"idle": [0, 1, 2, 3], "move": [4, 5, 6, 7], "windup": [8], "attack": [9], "hit": [10], "dead": [11]}
const LEASH: float = 260.0

static var _manifest: Dictionary = {}

var id: String = ""
var def: Dictionary = {}
var hp: int = 1
var status: StatusSet = StatusSet.new()
var facing: int = -1
var state: State = State.ROAM
var state_time: float = 0.0
var aggro: float = 0.0
var span: Vector2 = Vector2.ZERO
var home: Vector2 = Vector2.ZERO
var cooldown: float = 0.0
var summon_timer: float = 6.0
var minions: Array[Monster] = []
var moves: MonsterMoves = null
var tasks: BossTasks = null  # bosses have something to do for a party
## With friends: its number for all games, and whether a friend's game moves it.
var number: int = 0
var puppet: bool = false
var slot: int = -1  # its place on the map, or -1 for helpers and pieces of others
var _goal: Vector2 = Vector2.INF

var _roam_timer: float = 0.0
var _moving: bool = true
var _clock: float = 0.0
var _flash: float = 0.0
var _knock: float = 0.0
var _bar_time: float = 0.0
var _daze: float = 0.0
var _daze_facing: int = 1
var sprite: Sprite2D = Sprite2D.new()


static func create(monster_id: String) -> Monster:
	var monster: Monster = Boss.new() if DB.monsters[monster_id]["behavior"] == "boss" else Ward.new() if DB.monsters[monster_id].has("ward") else Monster.new()
	monster.id = monster_id
	monster.def = DB.monsters[monster_id]
	monster.hp = int(monster.def["hp"])
	if monster.def.has("move"):
		monster.moves = MonsterMoves.new(monster)
	if monster.def.has("boss"):
		monster.tasks = BossTasks.new(monster)
	return monster


func place(feet: Vector2, surface: Vector2) -> void:
	home = feet
	span = surface
	position = feet - Vector2(0, float(def.get("altitude", 0)))


func _ready() -> void:
	if _manifest.is_empty():
		_manifest = DB.read_json(DIR + "manifest.json")
	var look: String = str(def.get("sprite", id))
	sprite.texture = load(DIR + look + ".png")
	sprite.hframes = 6
	sprite.vframes = 2
	var frame_size: float = sprite.texture.get_width() / 6.0
	var factor: float = float(_manifest[look]["world"]) / frame_size * float(def.get("scale", 1.0))
	sprite.scale = Vector2(factor, factor)
	sprite.position.y = -frame_size * factor * 0.422  # feet line matches the hero rig
	sprite.self_modulate = Color(str(def.get("tint", "ffffff")))
	add_child(sprite)
	facing = -1 if Game.rng.randf() < 0.5 else 1
	_clock = Game.rng.randf() * 6.0
	cooldown = Game.rng.randf_range(0.5, 1.5)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func size() -> Vector2:
	return Vector2(float(def["size"][0]), float(def["size"][1])) * float(1.0 if def.has("summoned") else def.get("scale", 1.0))


func hurt_rect() -> Rect2:
	return Rect2(global_position - Vector2(size().x * 0.5, size().y), size())


func contact_rect() -> Rect2:
	return hurt_rect().grow_individual(-size().x * 0.12, -size().y * 0.18, -size().x * 0.12, 0)


func center() -> Vector2:
	return global_position - Vector2(0, size().y * 0.5)


func is_hittable() -> bool:
	return state != State.DEAD and is_inside_tree()


func is_dangerous() -> bool:
	return state != State.DEAD and modulate.a > 0.9 and not status.has("stun")


func is_flying() -> bool:
	return def.has("altitude")


# --- Per-frame ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock += delta
	state_time += delta
	cooldown -= delta
	aggro = maxf(0.0, aggro - delta)
	_flash = maxf(0.0, _flash - delta * 5.0)
	if _bar_time > 0.0:
		_bar_time -= delta
		queue_redraw()
	elif tasks != null and Game.world.run != null:
		queue_redraw()
	if state == State.DEAD:
		return
	var poison: int = status.tick(delta)
	if poison > 0:
		_damage(poison, Color("a6e05a") if status.has("poison") else Color("ff9a5c"))
		if state == State.DEAD:
			return
	if _knock != 0.0:
		_shift(_knock * delta)
		_knock = move_toward(_knock, 0.0, 500.0 * delta)
	if puppet:
		if _goal != Vector2.INF:
			position = position.lerp(_goal, 1.0 - exp(-14.0 * delta))
	elif status.speed_mult() > 0.0:
		if tasks != null:
			tasks.tick(delta)
		_think(delta * status.speed_mult())
	if _daze > 0.0 and state != State.CHARGE:
		_daze -= delta
		facing = _daze_facing
	_show()


func _think(delta: float) -> void:
	var player: Node2D = Game.world.prey(self)
	var alive: bool = player != null and not player.dead and not player.unseen()
	if alive and def.has("aggro") and global_position.distance_to(player.global_position) < float(def["aggro"]):
		aggro = maxf(aggro, 2.0)
	if state == State.HIT:
		if state_time > 0.25:
			set_state(State.ROAM)
		return
	var hunting: bool = alive and aggro > 0.0
	if moves != null and moves.tick(delta, player, hunting):
		return
	match str(def["behavior"]):
		"hop", "patrol", "splitter":
			_roam(delta)
		"chase":
			if hunting and _same_level(player):
				_walk_to(player.global_position.x, delta)
			else:
				_roam(delta)
		"charger":
			_charger(delta, player, hunting)
		"summoner":
			_summon(delta, hunting)
			_charger(delta, player, hunting)
		"flyer":
			_fly(delta, player, hunting)
		"ranged":
			_ranged(delta, player, hunting)


## Takes over what a friend's game says about this monster. See SharedMap for the numbers.
func follow(row: PackedFloat32Array) -> void:
	var spot: Vector2 = Vector2(row[1], row[2])
	if _goal == Vector2.INF or position.distance_to(spot) > 160.0:
		position = spot
	_goal = spot
	_moving = row[3] >= 10.0
	var next: State = clampi(int(row[3]) % 10, 0, State.HIT) as State
	if next != state:
		set_state(next)
		if next == State.WINDUP and not def.has("boss"):
			Game.world.number(center() - Vector2(0, size().y * 0.5), "!", Color("ffd257"), true)
	facing = 1 if row[4] > 0.0 else -1
	var left: int = clampi(ceili(row[5] * float(def["hp"])), 1, int(def["hp"]))
	if left != hp:
		hp = left
		aggro = 8.0
		_bar_time = 4.0
	if state_time > 0.4:
		modulate.a = clampf(row[7], 0.0, 1.0)


## This game moves it from now on, from where it stands.
func come_alive() -> void:
	puppet = false
	if tasks != null:
		tasks.wait = maxf(tasks.wait, 5.0)
	_goal = Vector2.INF
	cooldown = maxf(cooldown, 0.8)
	if not is_flying():
		position.y = home.y
	set_state(State.ROAM)
	if def.has("summon"):
		minions.assign(Game.world.monsters().filter(func(m: Monster) -> bool: return m.id == def["summon"]["monster"] and m.slot < 0 and m.is_hittable()))


## Becomes stronger or weaker and keeps the same share of its health.
func rescale(next: Dictionary) -> void:
	if is_same(def, next):
		return
	hp = clampi(ceili(hp / float(def["hp"]) * float(next["hp"])), 1, int(next["hp"]))
	def = next


## A friend's hit, as a share of the health.
func struck_from_afar(share: float, direction: int) -> void:
	aggro = 8.0
	_flash = 0.35 if Settings.get_value("fewer_flashes") else 1.0
	_bar_time = 4.0
	if tasks != null and tasks.is_warded():
		return
	hp = maxi(0, hp - maxi(1, roundi(share * float(def["hp"]))))
	if hp <= 0:
		_die()
	elif not def.has("boss"):
		_stagger(direction)


func _stagger(direction: int) -> void:
	_knock = direction * 110.0
	if state != State.CHARGE:
		set_state(State.HIT)


func _same_level(player: Node2D) -> bool:
	return absf(player.global_position.y - global_position.y) < 90.0


func set_state(next: State) -> void:
	state = next
	state_time = 0.0


func _shift(dx: float) -> void:
	var half: float = minf(size().x * 0.5, (span.y - span.x) * 0.5)
	var next: float = clampf(position.x + dx, span.x + half, span.y - half)
	if not Game.world.pillars.is_empty() and not def.has("boss"):
		next = Game.world.walk_until_pillar(position.x, next, position.y, size().x * 0.4)
	position.x = next


func _roam(delta: float) -> void:
	_roam_timer -= delta
	if _roam_timer <= 0.0:
		_roam_timer = Game.rng.randf_range(1.2, 3.2)
		_moving = Game.rng.randf() < 0.75
		if Game.rng.randf() < 0.35:
			facing = -facing
	if not _moving:
		return
	var before: float = position.x
	_shift(facing * float(def["speed"]) * delta)
	if is_equal_approx(before, position.x):
		facing = -facing


func _walk_to(target_x: float, delta: float) -> void:
	_moving = absf(target_x - global_position.x) > 8.0
	if _moving:
		facing = 1 if target_x > global_position.x else -1
		_shift(facing * float(def["speed"]) * 1.25 * delta)


func _charger(delta: float, player: Node2D, hunting: bool) -> void:
	match state:
		State.WINDUP:
			if state_time > 0.65:
				set_state(State.CHARGE)
				Sound.play("dash")
		State.CHARGE:
			var before: float = position.x
			_shift(facing * float(def["charge_speed"]) * delta)
			if def.has("bound"):  # leaps instead of running
				position.y = home.y - absf(sin(state_time * TAU)) * float(def["bound"])
			if state_time > 0.95 or is_equal_approx(before, position.x):
				position.y = home.y
				set_state(State.RECOVER)
		State.RECOVER:
			if state_time > 0.7:
				cooldown = Game.rng.randf_range(1.4, 2.6)
				set_state(State.ROAM)
		_:
			if hunting and cooldown <= 0.0 and _same_level(player):
				facing = 1 if player.global_position.x > global_position.x else -1
				set_state(State.WINDUP)
				Game.world.number(center() - Vector2(0, size().y * 0.5), "!", Color("ffd257"), true)
			elif hunting and _same_level(player):
				_walk_to(player.global_position.x, delta)
			else:
				_roam(delta)


func _fly(delta: float, player: Node2D, hunting: bool) -> void:
	var bob: float = sin(_clock * 3.0) * 14.0
	var target: Vector2 = home + Vector2(sin(_clock * 0.7) * 90.0, -float(def["altitude"]) + bob)
	var pace: float = float(def["speed"])
	if hunting and home.distance_to(player.global_position) < LEASH:
		target = player.center() + Vector2(0, 14.0 + bob)
	var step: Vector2 = target - position
	if absf(step.x) > 4.0:
		facing = 1 if step.x > 0.0 else -1
	position += step.limit_length(pace * delta)


func _ranged(delta: float, player: Node2D, hunting: bool) -> void:
	var shot: Dictionary = def["shot"]
	if is_flying():
		position.y = home.y - float(def["altitude"]) + sin(_clock * 2.0) * 6.0
	if state == State.WINDUP:
		if state_time > float(shot.get("windup", 0.55)):
			MonsterMoves.fire(self, player, shot)
			cooldown = float(shot["cooldown"]) * Game.rng.randf_range(0.85, 1.2)
			set_state(State.ROAM)
		return
	if hunting and center().distance_to(player.center()) < float(shot["range"]):
		facing = 1 if player.global_position.x > global_position.x else -1
		if cooldown <= 0.0:
			set_state(State.WINDUP)
	else:
		_roam(delta)


func _summon(delta: float, hunting: bool) -> void:
	summon_timer -= delta
	var spec: Dictionary = def["summon"]
	minions = minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.is_hittable())
	if not hunting or summon_timer > 0.0 or minions.size() >= int(spec["max"]):
		return
	summon_timer = float(spec["cooldown"])
	Sound.play("roar")
	for i: int in int(spec["count"]):
		var x: float = clampf(global_position.x + (i * 2 - 1) * 90.0, span.x + 24.0, span.y - 24.0)
		var minion: Monster = Game.world.spawn_monster(str(spec["monster"]), Vector2(x, home.y))
		minion.aggro = 20.0
		minions.append(minion)


# --- Damage -----------------------------------------------------------------------------

func take_hit(result: Dictionary, direction: int, index: int = 0) -> void:
	aggro = 8.0
	var spot: Vector2 = center() - Vector2(0, size().y * 0.4 + index * 16.0)
	if result["miss"]:
		Game.world.number(spot, "MISS", Color("cfd8e6"))
		return
	if result.has("fx"):
		Game.world.fx(result["fx"], center(), Color(str(result["tint"])), direction)
	else:
		Game.world.vfx("hit", center(), Color("fff2c0"), direction, 0.6)
	Sound.play("crit" if result["crit"] else str(result.get("sound", "hit")))
	_damage(int(result["damage"]), Color("ffd84d") if result["crit"] else Color.WHITE, spot, result["crit"])
	if state != State.DEAD and not def.has("boss") and not puppet:
		_stagger(direction)


## Loses sight of the hero, and looks the given way for a moment.
func daze(seconds: float, way: int) -> void:
	if state == State.DEAD:
		return
	if puppet:
		Game.world.shared.ask_owner("daze", [number, seconds, way])
	_daze = seconds
	_daze_facing = way
	facing = way


## Pushes it away; it slides to a stop. Bosses stand firm.
func shove(speed: float) -> void:
	if state == State.DEAD or def.has("boss"):
		return
	if puppet:
		Game.world.shared.ask_owner("push", [number, speed])
	else:
		_knock = speed


func _damage(amount: int, color: Color, spot: Vector2 = Vector2.INF, big: bool = false) -> void:
	if tasks != null and tasks.is_warded():
		Game.world.number(spot if spot != Vector2.INF else center(), "SAFE", Color("ff9fb4"))
		return
	if puppet:
		Game.world.shared.hurt(self, amount, 1 if Game.player.global_position.x <= global_position.x else -1)
	else:
		hp = maxi(0, hp - amount)
	_flash = 0.35 if Settings.get_value("fewer_flashes") else 1.0
	_bar_time = 4.0
	Game.world.number(spot if spot != Vector2.INF else center(), str(amount), color, big)
	if hp <= 0:
		_die()


func inflict(effect: String, duration: float, power: float) -> void:
	var resisted: float = 0.4 if def.has("boss") else 1.0
	if def.has("boss") and effect == "stun":
		return
	status.apply(effect, duration * resisted, power)
	if puppet:
		Game.world.shared.ask_owner("afflict", [number, effect, duration])


func _die() -> void:
	set_state(State.DEAD)
	Sound.play("monster_die")
	_show()
	queue_redraw()
	if def.has("split") and not puppet:
		for i: int in int(def["split"]["count"]):
			var x: float = clampf(global_position.x + (i * 2 - 1) * 20.0, span.x + 12.0, span.y - 12.0)
			Game.world.spawn_monster.call_deferred(str(def["split"]["monster"]), Vector2(x, home.y))
	died.emit(self)
	var tween: Tween = create_tween()
	tween.tween_interval(0.25)
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	tween.tween_callback(queue_free)


# --- Drawing ------------------------------------------------------------------------------

func _show() -> void:
	var pose: String = "move" if _moving or is_flying() else "idle"
	match state:
		State.WINDUP: pose = "windup"
		State.CHARGE: pose = "attack"
		State.RECOVER: pose = "idle"
		State.HIT: pose = "hit"
		State.DEAD: pose = "dead"
	var frames: Array = FRAMES[pose]
	sprite.frame = frames[floori(_clock * 7.0) % frames.size()]
	sprite.flip_h = facing < 0
	var glow: float = 1.0 + _flash * 0.8
	sprite.modulate = Color(glow, glow, glow)
	for effect: String in status.active:
		sprite.modulate = sprite.modulate.lerp(Color(str(DB.statuses[effect]["color"])), 0.4)
	if def["behavior"] == "hop" and state == State.ROAM and _moving:
		sprite.offset.y = -absf(sin(_clock * 6.0)) * 9.0 / sprite.scale.y


func _draw() -> void:
	if tasks != null and state != State.DEAD and tasks.is_warded():
		var middle: Vector2 = Vector2(0, -size().y * 0.5)
		draw_circle(middle, size().length() * 0.55, Color("ff9fb4", 0.13))
		draw_arc(middle, size().length() * 0.55, 0.0, TAU, 48, Color("ff9fb4", 0.75), 4.0, true)
	if _bar_time <= 0.0 or state == State.DEAD or def.has("boss"):
		return
	var width: float = maxf(36.0, size().x)
	var origin: Vector2 = Vector2(-width * 0.5, -size().y - 12.0)
	draw_rect(Rect2(origin - Vector2.ONE, Vector2(width + 2, 6)), Color("3a2a22"))
	draw_rect(Rect2(origin, Vector2(width * hp / float(def["hp"]), 4)), Color("f2705c"))
