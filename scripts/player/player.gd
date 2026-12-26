class_name Player
extends CharacterBody2D
## Hero controller. The node origin is the point between the hero's feet.

const GRAVITY: float = 1800.0
const MAX_FALL: float = 900.0
const GROUND_ACCEL: float = 1400.0
const AIR_ACCEL: float = 650.0
const CLIMB_SPEED: float = 100.0
const COYOTE_TIME: float = 0.08
const JUMP_BUFFER: float = 0.1
const DROP_TIME: float = 0.18
const LONG_SAFE: float = 1.5  # protection as after getting up, longer than any dodge
const ASKED_TIME: float = 1.2  # how long a skill chosen in the skills window waits for its turn
const HURT_INVULNERABLE: float = 1.2
const LENT_SHIELD_TIME: float = 12.0  # how long a shield from a friend holds
const REGEN_INTERVAL: float = 4.0
const LAYER_ONE_WAY: int = 2
const HURT_FACE: float = 0.55
const LOW_HEALTH: float = 0.25
const MOUNT_ITEM: String = "strider_whistle"
const SEA_MOUNT_ITEM: String = "pearl_bridle"
## Under water everything sinks slowly, and each jump is a stroke that can follow the last.
const WATER_GRAVITY: float = 760.0
const WATER_FALL: float = 230.0
const WATER_PACE: float = 0.88
const STROKE: float = 0.66
const STROKE_WAIT: float = 0.26
const STROKE_HELD: float = 0.42
const MOUNT_SPEED: float = 1.65
const SHOOTING_PACE: float = 0.7
const SADDLE: float = 30.0
const BODY: Vector2 = Vector2(20, 48)

var status: StatusSet = StatusSet.new()
var facing: int = 1
var invulnerable: float = 0.0
var dead: bool = false
var cooldowns: Dictionary = {}
var attack_lock: float = 0.0
## Counts attacks, so a pending hit can tell that its own swing was given up.
var swings: int = 0
var gauge: Gauge = Gauge.new()
var guard: Guard = Guard.new()
var pack: Pack = Pack.new()
var style: Playstyle = Playstyle.new()
var _combo: int = 0
var _combo_time: float = 0.0
var mounted: bool = false
var _early: String = ""  # a skill pressed just before the last attack was over
var _early_time: float = 0.0
## Roots that hold the hero until friends cut them. Nothing else can hurt the hero in there.
var _held: Ward = null
var _gesture: String = ""

var _rope: Dictionary = {}
var _rope_block: float = 0.0
var _coyote: float = 0.0
var _buffer: float = 0.0
var _drop: float = 0.0
var _hurt: float = 0.0
var _dash: float = 0.0
var _dashed: bool = false
var _regen: float = REGEN_INTERVAL
var _auto_potion: float = 0.0
var _safe_spot: Vector2 = Vector2.ZERO
var _strider: Sprite2D = null
var _stroke: float = 0.0
var _bubbles: CPUParticles2D = null
var _stride: float = 0.0
var _rest: float = 0.0

@onready var doll: PaperDoll = $Doll
@onready var camera: Camera2D = $Camera


func _ready() -> void:
	refresh_look()
	add_child(BuffAuras.new())
	guard.player = self
	style = Playstyle.create(self)
	pack.player = self
	add_child(pack)
	Events.inventory_changed.connect(refresh_look)
	Events.level_up.connect(_on_level_up)


func refresh_look() -> void:
	doll.dress_hero(Game.hero)


func center() -> Vector2:
	return global_position + Vector2(0, -BODY.y * 0.5)


## Monsters cannot see the hero.
func unseen() -> bool:
	return style.hidden()


func hurt_rect() -> Rect2:
	var height: float = BODY.y * (0.6 if doll.anim == "crouch" else 1.0)
	return Rect2(global_position + Vector2(-BODY.x * 0.5, -height), Vector2(BODY.x, height))


func place(point: Vector2) -> void:
	global_position = point
	velocity = Vector2.ZERO
	_rope = {}
	_drop = 0.0
	fall_through(false)  # climbing and dropping switch platforms off
	_safe_spot = point
	camera.reset_smoothing()
	reset_physics_interpolation()


func is_climbing() -> bool:
	return not _rope.is_empty()


func is_staggered() -> bool:
	return dead or _hurt > 0.0


func catch(roots: Ward) -> void:
	if dead:
		return
	dismount()
	_release_rope()
	guard.drop()
	style.clear()
	_held = roots
	place(roots.global_position)


func is_held() -> bool:
	return is_instance_valid(_held) and _held.is_hittable()


## Uses a skill without its button, as soon as the hero is free to act.
func use_soon(id: String) -> void:
	_early = id
	_early_time = ASKED_TIME


func can_act() -> bool:
	return not dead and not is_held() and not status.has("stun") and _hurt <= 0.0 and not Game.world.input_locked()


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		move_and_slide()
		return
	var act: bool = can_act()
	var direction: float = Input.get_axis("move_left", "move_right") if act else 0.0
	var vertical: float = Input.get_axis("move_up", "move_down") if act else 0.0
	if is_held():
		guard.safe = 0.1
		velocity.x = 0.0
	if act:
		_handle_actions(vertical)
	if is_climbing():
		_climb(direction, vertical)
	else:
		_move(delta, direction, vertical, act)
	_animate(direction, vertical)
	_update_mood(delta)
	_check_contact()
	_keep_in_bounds()


func _tick_timers(delta: float) -> void:
	invulnerable = maxf(0.0, invulnerable - delta)
	attack_lock = maxf(0.0, attack_lock - delta)
	gauge.tick(delta)
	guard.tick(delta)
	_rope_block = maxf(0.0, _rope_block - delta)
	_hurt = maxf(0.0, _hurt - delta)
	_dash = maxf(0.0, _dash - delta)
	_buffer = maxf(0.0, _buffer - delta)
	_early_time = maxf(0.0, _early_time - delta)
	_auto_potion = maxf(0.0, _auto_potion - delta)
	if _drop > 0.0:
		_drop -= delta
		if _drop <= 0.0 and not is_climbing():
			set_collision_mask_value(LAYER_ONE_WAY, true)
	for id: String in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if float(cooldowns[id]) <= 0.0:
			cooldowns.erase(id)
	var blink: bool = fmod(invulnerable, 0.16) > 0.08 or Settings.get_value("fewer_flashes")
	doll.modulate.a = (0.7 if Settings.get_value("fewer_flashes") else 0.45) if invulnerable > 0.0 and not dead and blink else 1.0
	if dead:
		return
	if style.job != Game.hero.class_id:
		style.clear()
		gauge.spend()
		style = Playstyle.create(self)
	style.tick(delta)
	if style.hidden():
		doll.modulate.a = 0.35
	_tick_buffs(delta)
	var poison: int = status.tick(delta)
	if poison > 0:
		_lose_hp(mini(poison, Game.hero.hp - 1), Color("a6e05a"))
	_regen -= delta
	if _regen <= 0.0:
		_regen = REGEN_INTERVAL
		var resting: float = 0.01 if Game.world.is_town() else 0.0
		var total: Dictionary = Game.stats()
		restore(int(total["hp_regen"]) + ceili(resting * 5.0 * float(total["max_hp"])),
			int(total["mp_regen"]) + ceili((resting * 5.0 + 0.01) * float(total["max_mp"])), false)
	_try_auto_potion()


## A friend's buff or shield reaches this hero, at the share the skill names. The same buff never counts twice: the
## hero's own stays, and of two friends' the better one.
func receive(id: String, level: int) -> void:
	var skill: Dictionary = DB.skills.get(id, {})
	if dead or not skill.has("party"):
		return
	level = clampi(level, 1, int(skill["maxLevel"]))
	var share: float = float(skill["party"])
	var buffs: Dictionary = Game.hero.buffs
	var next: Dictionary = {"time": 0.0, "stats": {}, "lent": level}
	if skill.has("shield_pct"):
		status.clear()
		var guarded: int = int(Scaling.value(skill["shield_pct"], level) / 100.0 * share * float(Game.stats()["max_hp"]))
		if style is LightStyle:
			style.overheal(guarded)
		else:
			next["time"] = LENT_SHIELD_TIME
			next["shield"] = guarded
	else:
		if buffs.has(id) and int(buffs[id].get("lent", 999)) > level:
			return
		next["time"] = Scaling.value(skill["duration"], level)
		var stats: Dictionary = CharacterData.scaled_stats(skill, level)
		for key: String in stats:
			next["stats"][key] = ceilf(float(stats[key]) * share)
		# A battle cry helps those who cast spells just as much.
		if stats.has("wa") and not stats.has("ma"):
			next["stats"]["ma"] = next["stats"]["wa"]
	if float(next["time"]) > 0.0:
		buffs[id] = next
	Game.world.vfx(str(skill["vfx"]), center(), Color(str(skill["tint"])), 1, 1.0)
	Game.world.number(center() - Vector2(0, 40), str(skill["name"]), Color(str(skill["tint"])))
	Sound.play("buff")
	Events.stats_changed.emit()


## Shields from friends take the blow first.
func _spend_lent_shield(damage: int) -> int:
	for id: String in Game.hero.buffs.keys():
		var left: int = int(Game.hero.buffs[id].get("shield", 0))
		if left <= 0 or damage <= 0:
			continue
		var taken: int = mini(damage, left)
		damage -= taken
		Game.hero.buffs[id]["shield"] = left - taken
		Sound.play("guard")
		Game.world.fx(DB.effects["mend"]["shield"], center(), Color("fff0b8"))
		if left <= taken:
			Game.hero.buffs.erase(id)
	return damage


func _tick_buffs(delta: float) -> void:
	var expired: bool = false
	for id: String in Game.hero.buffs.keys():
		Game.hero.buffs[id]["time"] = float(Game.hero.buffs[id]["time"]) - delta
		if float(Game.hero.buffs[id]["time"]) <= 0.0:
			Game.hero.buffs.erase(id)
			expired = true
	if expired:
		Game.hero.clamp_vitals()
		Events.stats_changed.emit()


func _try_auto_potion() -> void:
	if _auto_potion > 0.0 or Game.world.is_town():
		return
	var total: Dictionary = Game.stats()
	for kind: String in ["hp", "mp"]:
		var threshold: float = float(Settings.get_value("auto_" + kind))
		var current: int = Game.hero.hp if kind == "hp" else Game.hero.mp
		if threshold > 0.0 and current < float(total["max_" + kind]) * threshold:
			for id: String in Game.hero.item_keys:
				if id != "" and DB.item(id).get("use", {}).has(kind) and Game.use_item(id):
					_auto_potion = 0.8
					return


# --- Input ------------------------------------------------------------------------

func _handle_actions(vertical: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_buffer = JUMP_BUFFER
	if Input.is_action_just_pressed("move_up") and not is_climbing() and Game.world.interact(self):
		return
	if vertical != 0.0 and not is_climbing() and attack_lock <= 0.0:
		_try_grab_rope(vertical)
	if Input.is_action_just_pressed("mount") and Game.world.course == null and Game.hero.inventory.count(mount_item()) > 0:
		toggle_mount()
	if Input.is_action_just_pressed("pickup"):
		Game.world.pickup_near(self)
	for i: int in CharacterData.ITEM_SLOTS:
		if Input.is_action_just_pressed("item_%d" % (i + 1)) and Game.hero.item_keys[i] != "":
			Game.use_item(Game.hero.item_keys[i])
	if Game.world.course != null:
		if Input.is_action_just_pressed("attack"):
			Game.toast("Only running and jumping count here")
		return
	if is_climbing() or style.busy() or _raise_guard() or attack_lock > 0.0:
		_remember_press()
		return
	if _early_time > 0.0:
		_early_time = 0.0
		dismount()
		SkillCaster.cast(self, _early)
		return
	if Input.is_action_pressed("attack"):
		dismount()
		SkillCaster.basic_attack(self)
		return
	for i: int in CharacterData.SKILL_SLOTS:
		var id: String = Game.hero.skill_keys[i]
		if id != "" and Input.is_action_pressed("skill_%d" % (i + 1)):
			dismount()
			if style.press(id, "skill_%d" % (i + 1)):
				return
			SkillCaster.cast(self, id, Input.is_action_just_pressed("skill_%d" % (i + 1)))
			return


func _remember_press() -> void:
	for i: int in CharacterData.SKILL_SLOTS:
		if style.early() > 0.0 and Game.hero.skill_keys[i] != "" and Input.is_action_just_pressed("skill_%d" % (i + 1)):
			_early = Game.hero.skill_keys[i]
			_early_time = style.early()


## A guard may cut a swing short, and wins over a held attack key.
func _raise_guard() -> bool:
	if guard.is_up():
		return true
	for i: int in CharacterData.SKILL_SLOTS:
		var id: String = Game.hero.skill_keys[i]
		if id != "" and DB.skills[id]["type"] == "guard" and Input.is_action_just_pressed("skill_%d" % (i + 1)):
			dismount()
			return SkillCaster.cast(self, id)
	return false


# --- Movement -----------------------------------------------------------------------

func _move(delta: float, direction: float, vertical: float, act: bool) -> void:
	var total: Dictionary = Game.stats()
	var grounded: bool = is_on_floor()
	if grounded:
		_coyote = COYOTE_TIME
		if attack_lock <= 0.0 and _drop <= 0.0 and Game.world.course == null:
			_safe_spot = global_position
	else:
		_coyote = maxf(0.0, _coyote - delta)
		if swims():
			_swim(delta, act)
		else:
			velocity.y = minf(velocity.y + GRAVITY * delta, maxf(MAX_FALL, velocity.y))
	if direction != 0.0 and attack_lock <= 0.0:
		facing = 1 if direction > 0.0 else -1
	var crouching: bool = grounded and vertical > 0.5 and act
	if _dash > 0.0:
		_dashed = true
	elif _dashed:
		# The push ends with the dash. Without this its speed carries on as a long slide.
		_dashed = false
		velocity.x = clampf(velocity.x, -60.0, 60.0)
	elif grounded and (crouching or (attack_lock > 0.0 and not _shoots_on_the_move())):
		velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
	elif _hurt <= 0.0:
		var target: float = direction * _pace(total) * status.speed_mult() * (MOUNT_SPEED if mounted else 1.0)
		if grounded and attack_lock > 0.0:
			target *= SHOOTING_PACE
		velocity.x = move_toward(velocity.x, target, (GROUND_ACCEL if grounded else AIR_ACCEL) * delta)
	if _buffer > 0.0 and _coyote > 0.0 and act:
		_buffer = 0.0
		_coyote = 0.0
		if crouching and _standing_on_platform():
			_drop = DROP_TIME
			set_collision_mask_value(LAYER_ONE_WAY, false)
			velocity.y = 60.0
		else:
			velocity.y = -(float(total["jump_velocity"]) if Game.world.course == null else Game.world.course.jump)
			Sound.play("jump")
	elif _buffer > 0.0 and act and not grounded and style.hop():
		_buffer = 0.0
	move_and_slide()


func swims() -> bool:
	return Game.world.map.def.get("water", false)


## Sinking, and strokes: one for each press, or one after the other while the key is held.
func _swim(delta: float, act: bool) -> void:
	# A dive comes in faster than anything sinks, and the water takes only a little of that.
	var most: float = WATER_FALL if velocity.y <= WATER_FALL or attack_lock <= 0.0 else velocity.y
	velocity.y = minf(velocity.y + WATER_GRAVITY * delta, maxf(most, velocity.y - 1400.0 * delta))
	_stroke += delta
	if act and _coyote <= 0.0 and _dash <= 0.0 and (_buffer > 0.0 and _stroke >= STROKE_WAIT or Input.is_action_pressed("jump") and _stroke >= STROKE_HELD):
		_buffer = 0.0
		_stroke = 0.0
		velocity.y = -float(Game.stats()["jump_velocity"]) * STROKE
		Sound.play("jump")
		_blow_bubbles()


func _blow_bubbles() -> void:
	if _bubbles == null:
		_bubbles = CPUParticles2D.new()
		_bubbles.texture = load("res://assets/sprites/fx/hazard_bubble.png")
		_bubbles.amount = 7
		_bubbles.lifetime = 1.1
		_bubbles.one_shot = true
		_bubbles.explosiveness = 0.8
		_bubbles.local_coords = false
		_bubbles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_bubbles.emission_rect_extents = Vector2(12, 16)
		_bubbles.position.y = -22.0
		_bubbles.gravity = Vector2(0, -90)
		_bubbles.scale_amount_min = 0.05
		_bubbles.scale_amount_max = 0.16
		_bubbles.color = Color(1, 1, 1, 0.75)
		add_child(_bubbles)
	_bubbles.restart()


func _pace(total: Dictionary) -> float:
	if swims():
		return float(total["walk"]) * WATER_PACE
	return float(total["walk"]) * style.pace() if Game.world.course == null else Game.world.course.walk


## Where the hero comes back after falling off the map.
func set_return(point: Vector2) -> void:
	_safe_spot = point


## A knock from harmless water: it costs footing, not health.
func splash(from_x: float) -> void:
	if dead or invulnerable > 0.0:
		return
	invulnerable = 1.0
	_hurt = 0.3
	velocity = Vector2(190.0 if global_position.x >= from_x else -190.0, -220.0)
	Sound.play("hurt")
	doll.face.express("hurt", HURT_FACE)


## Archers with a pack keep walking while they shoot.
func _shoots_on_the_move() -> bool:
	return Game.hero.class_def().get("mobile", false) and Game.hero.weapon_type()["kind"] != "melee"


func _standing_on_platform() -> bool:
	for i: int in get_slide_collision_count():
		var body: Object = get_slide_collision(i).get_collider()
		if body is CollisionObject2D and (body as CollisionObject2D).get_collision_layer_value(LAYER_ONE_WAY):
			return true
	return false


func _try_grab_rope(vertical: float) -> void:
	if _rope_block > 0.0:
		return
	var rope: Dictionary = Game.world.rope_at(global_position, vertical > 0.0)
	if rope.is_empty() or (vertical > 0.0 and is_on_floor() and global_position.y > float(rope["top"]) + 4.0):
		return
	dismount()
	_rope = rope
	velocity = Vector2.ZERO
	global_position.x = float(rope["x"])
	if vertical > 0.0:
		global_position.y = maxf(global_position.y, float(rope["top"]) + 6.0)
	set_collision_mask_value(LAYER_ONE_WAY, false)


func _climb(direction: float, vertical: float) -> void:
	velocity = Vector2(0, vertical * CLIMB_SPEED * status.speed_mult())
	if _buffer > 0.0 and direction != 0.0:
		_buffer = 0.0
		facing = 1 if direction > 0.0 else -1
		_release_rope()
		velocity = Vector2(direction * float(Game.stats()["walk"]), -float(Game.stats()["jump_velocity"]) * 0.75)
		Sound.play("jump")
		return
	move_and_slide()
	if global_position.y <= float(_rope["top"]):
		global_position.y = float(_rope["top"]) - 0.5
		_release_rope()
		velocity = Vector2.ZERO
	elif global_position.y >= float(_rope["bottom"]):
		_release_rope()


func _release_rope() -> void:
	_rope = {}
	_rope_block = 0.25
	set_collision_mask_value(LAYER_ONE_WAY, true)


## Lets the hero drop past wooden platforms, for a dive.
func fall_through(on: bool) -> void:
	set_collision_mask_value(LAYER_ONE_WAY, not on)


## Quick horizontal burst used by movement skills. `lift` turns it into a leap.
func dash(distance: float, iframes: float, lift: float = 0.0) -> void:
	dismount()
	_dash = 0.18
	velocity = Vector2(facing * distance / 0.18, minf(velocity.y, -lift))
	invulnerable = maxf(invulnerable, iframes)


func _keep_in_bounds() -> void:
	var bounds: Rect2 = Game.world.map.bounds()
	global_position.x = clampf(global_position.x, bounds.position.x + 12.0, bounds.end.x - 12.0)
	if swims() and global_position.y < 56.0:  # the surface
		global_position.y = 56.0
		velocity.y = maxf(velocity.y, 0.0)
	if global_position.y > bounds.end.y + 40.0:
		place(_safe_spot)
		if Game.world.course != null:
			Game.world.course.fell()


## Low health shows all the time. Standing about in a town brings a smile now and then.
func _update_mood(delta: float) -> void:
	doll.face.mood = "worried" if Game.hero.hp < float(Game.stats()["max_hp"]) * LOW_HEALTH else "calm"
	_rest = _rest + delta if doll.anim == "idle" and Game.world.is_town() else 0.0
	if _rest > 7.0:
		_rest = randf_range(-6.0, 0.0)
		doll.face.express("happy", 1.8)


## A pose for friends, held until the hero does something else.
func gesture(id: String) -> void:
	if can_act_soon() and is_on_floor() and attack_lock <= 0.0:
		dismount()
		_gesture = id
		doll.play(id, true)
		Game.record_quest("do", "gesture")


func can_act_soon() -> bool:
	return not dead and not is_held() and _hurt <= 0.0


func _animate(direction: float, vertical: float) -> void:
	if _gesture != "":
		if direction == 0.0 and vertical == 0.0 and attack_lock <= 0.0 and _hurt <= 0.0 and is_on_floor() and not mounted and not is_held():
			doll.scale.x = facing
			doll.playing = true
			doll.stride = 0.0
			return
		_gesture = ""
	doll.scale.x = facing
	doll.playing = true
	doll.stride = absf(velocity.x) / 140.0 if attack_lock > 0.0 and is_on_floor() and direction != 0.0 and _shoots_on_the_move() else 0.0
	if mounted:
		_animate_mount()
		return
	if is_climbing():
		doll.play("climb")
		doll.playing = vertical != 0.0
	elif _hurt > 0.0 or status.has("stun") or is_held():
		doll.play("hit")
	elif attack_lock > 0.0:
		pass
	elif not is_on_floor():
		doll.play("jump")
	elif vertical > 0.5:
		doll.play("crouch")
	elif direction != 0.0:
		doll.play("walk", false, absf(velocity.x) / 140.0)
	else:
		doll.play("idle")


# --- Mount ------------------------------------------------------------------------------

func toggle_mount() -> bool:
	if mounted:
		dismount()
		return true
	if is_climbing() or attack_lock > 0.0 or not can_act():
		return false
	if Game.hero.inventory.count(mount_item()) == 0:
		Game.toast("The strider will not go into the water" if swims() else "The seahorse only comes under water")
		return false
	_strider = call_mount(self, _strider, swims())  # after the doll, so the saddle covers the rider's legs
	mounted = true
	_strider.visible = true
	doll.position.y = -SADDLE
	Sound.play("buff")
	Game.world.vfx("aura", center(), Color("ffe3a0"), 1, 0.9)
	return true


static func mount_item() -> String:
	return SEA_MOUNT_ITEM if Game.world != null and Game.world.map != null and Game.world.map.def.get("water", false) else MOUNT_ITEM


## The animal for this place: the one the rider has, or a new one instead of it.
static func call_mount(rider: Node2D, now: Sprite2D, sea: bool) -> Sprite2D:
	var kind: String = "tide_seahorse" if sea else "sand_strider"
	if now != null and now.get_meta("kind") == kind:
		return now
	if now != null:
		now.queue_free()
	var fresh: Sprite2D = make_strider(kind)
	rider.add_child(fresh)
	return fresh


static func make_strider(kind: String = "sand_strider") -> Sprite2D:
	var strider: Sprite2D = Sprite2D.new()
	strider.set_meta("kind", kind)
	strider.texture = load(Monster.DIR + kind + ".png")
	strider.hframes = 6
	strider.vframes = 2
	var frame: float = strider.texture.get_width() / 6.0
	var factor: float = float(DB.read_json(Monster.DIR + "manifest.json")[kind]["world"]) / frame
	strider.scale = Vector2(factor, factor)
	strider.position.y = -frame * factor * 0.422
	return strider


func dismount() -> void:
	if not mounted:
		return
	mounted = false
	_strider.visible = false
	doll.position.y = 0.0


func _animate_mount() -> void:
	doll.play("idle")
	_strider.flip_h = facing < 0
	_strider.modulate = doll.modulate
	_stride += get_physics_process_delta_time() * maxf(absf(velocity.x) / 22.0, 4.0)
	if not is_on_floor() and not swims():
		_strider.frame = 9
	else:
		_strider.frame = (4 if absf(velocity.x) > 10.0 else 0) + floori(_stride) % 4


## Plays an attack animation stretched to `duration` and locks further attacks until it ends.
## Which step of the basic attack comes next. A pause starts the combo over.
func combo_step(steps: int) -> int:
	var now: float = Time.get_ticks_msec() / 1000.0
	_combo = (_combo + 1) % steps if now - _combo_time < 1.1 else 0
	_combo_time = now
	return _combo


func swing(anim: String, duration: float) -> void:
	swings += 1
	attack_lock = duration
	doll.play(anim, true, doll.length(anim) / duration)
	doll.face.express("fierce", duration + 0.3)
	if Game.world.shared != null:
		Game.world.shared.swing(anim, duration)


# --- Health ---------------------------------------------------------------------------

func restore(hp_gain: int, mp_gain: int, show_numbers: bool = true) -> void:
	var total: Dictionary = Game.stats()
	var hp_before: int = Game.hero.hp
	if hp_before + hp_gain > int(total["max_hp"]):
		style.overheal(hp_before + hp_gain - int(total["max_hp"]))
	Game.hero.hp = clampi(Game.hero.hp + hp_gain, 0, int(total["max_hp"]))
	Game.hero.mp = clampi(Game.hero.mp + mp_gain, 0, int(total["max_mp"]))
	if show_numbers and Game.hero.hp > hp_before:
		Game.world.number(center(), str(Game.hero.hp - hp_before), Color("8ff08a"))


func _check_contact() -> void:
	if style.hidden() or guard.safe > 0.0 or (invulnerable > 0.0 and not guard.is_up()):
		return
	var mine: Rect2 = hurt_rect()
	for monster: Monster in Game.world.monsters():
		if monster.is_dangerous() and mine.intersects(monster.contact_rect()):
			hurt(monster.def, float(monster.def["attack"]) * monster.status.attack_mult(), monster.global_position.x, false, monster)
			return


## Resolves an incoming hit from a monster, projectile or hazard. Returns true if it connected.
## `attacker` is the monster or shot itself; hazards have none.
func hurt(source: Dictionary, attack: float, from_x: float, magical: bool = false, attacker: Node2D = null) -> bool:
	if dead or guard.safe > 0.0 or style.hidden() or Game.world.is_safe():
		return false
	if guard.is_up():
		guard.parry(from_x, attacker)
		return false
	if invulnerable > 0.0:
		return false
	var total: Dictionary = Game.stats()
	if Game.rng.randf() > Formulas.hit_chance(float(source["accuracy"]), float(total["avd"])):
		invulnerable = 0.6
		Game.world.number(center(), "MISS", Color("cfd8e6"))
		return false
	_suffer(Formulas.contact_damage(attack, float(total["mdef" if magical else "def"])), from_x, attacker)
	if not dead and source.has("inflict"):
		var inflict: Dictionary = source["inflict"]
		if Game.rng.randf() * 100.0 < float(inflict["chance"]):
			status.apply(str(inflict["id"]), float(inflict["duration"]), float(inflict.get("power", 0)))
			Game.toast(str(DB.statuses[inflict["id"]]["name"]) + "!", Color(str(DB.statuses[inflict["id"]]["color"])))
	return true


## A blow meant for the whole party takes a share of the health, whatever the armour. Luck and the moment after another
## hit do not help, a parry does.
func party_blow(share: float, from_x: float) -> void:
	if dead or guard.safe > 0.0 or invulnerable > LONG_SAFE or style.hidden() or Game.world.is_safe():
		return
	if guard.is_up():
		guard.parry(from_x, null)
		return
	_suffer(ceili(share * float(Game.stats()["max_hp"])), from_x, null)


func _suffer(damage: int, from_x: float, attacker: Node2D) -> void:
	var total: Dictionary = Game.stats()
	var barrier: float = clampf(float(total["barrier"]) / 100.0, 0.0, 0.8)
	if barrier > 0.0:
		var absorbed: int = mini(floori(damage * barrier), Game.hero.mp)
		Game.hero.mp -= absorbed
		damage -= absorbed
	damage = ceili(damage * (1.0 - clampf(pack.order_bonus(Pack.GUARD), 0.0, 60.0) / 100.0))
	damage = style.soften(_spend_lent_shield(damage), attacker)
	invulnerable = HURT_INVULNERABLE
	if style.steady():
		pass
	elif is_climbing():
		attack_lock = 0.0
	else:
		_hurt = 0.22
		attack_lock = 0.0
		velocity = Vector2(120.0 if global_position.x >= from_x else -120.0, -180.0)
	Sound.play("hurt")
	Settings.rumble(0.7, 0.16)
	dismount()
	doll.face.express("hurt", HURT_FACE)
	_lose_hp(damage, Color("ff6f61"))


## The price of a spell; it never knocks the hero out.
func scorch(amount: int) -> void:
	_lose_hp(mini(amount, Game.hero.hp - 1), Color("ff9a5c"))


func _lose_hp(amount: int, color: Color) -> void:
	if amount <= 0:
		return
	var lowest: int = 1 if TestBench.active(Game.hero) and Game.hero.flags.get(TestBench.NO_FAINT, false) else 0
	Game.hero.hp = maxi(lowest, Game.hero.hp - amount)
	Game.world.number(center(), str(amount), color)
	if Game.hero.hp <= 0:
		_die()


func _die() -> void:
	dead = true
	guard.drop()
	gauge.spend()
	style.clear()
	status.clear()
	dismount()
	_release_rope()
	doll.play("death", true)
	Sound.play("death")
	Game.handle_death()
	Events.stats_changed.emit()


func _on_level_up(_level: int) -> void:
	doll.face.express("happy", 2.5)
	Sound.play("level_up")
	Game.world.vfx("levelup", global_position + Vector2(0, -40), Color("ffe58a"), 1, 1.3)
	Game.world.number(center() + Vector2(0, -24), "LEVEL UP!", Color("ffe07a"), true)


## Accuracy and attack penalties from ailments, applied on top of derived stats.
func combat_stats() -> Dictionary:
	var total: Dictionary = Game.stats().duplicate()
	total["acc"] = float(total["acc"]) * status.accuracy_mult()
	var power: float = status.attack_mult() * (1.0 + gauge.value * float(total["edge_power"]) / 100.0)
	total["dmg_min"] = float(total["dmg_min"]) * power
	total["dmg_max"] = float(total["dmg_max"]) * power
	return total
