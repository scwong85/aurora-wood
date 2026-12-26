class_name Ally
extends Node2D
## A friend's hero in a shared run, drawn from what their game reports. It never deals or takes damage here.

const SMOOTH: float = 16.0
const FAR: float = 220.0
enum Part { X, Y, FACING, ANIM, SPEED, STRIDE, HEALTH, FLAGS, PETS }
enum Flag { DEAD = 1, HIDDEN = 2, STILL = 4, MOUNTED = 8, HOVER = 16, BOTH = 32 }
const QUIVER: int = 64  # everything above the flags says how the arrows of a Fletcher float

var id: int = 0
var health: float = 1.0
var dead: bool = false
var facing: int = 1
var level: int = 1
var hero_name: String = ""
var doll: PaperDoll = PaperDoll.new()
var _goal: Vector2 = Vector2.INF
var _hidden: bool = false
var _acting: float = 0.0
var _job: String = "novice"
var _weapon: String = ""
var _pets: Array[Sprite2D] = []
var _strider: Sprite2D = null
var _quiver: Quiver = null
var _plate: Label = Label.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = 4
	add_child(doll)
	_plate.add_theme_font_size_override("font_size", UiTheme.sized(12))
	_plate.add_theme_color_override("font_color", Color("bfe9ff"))
	_plate.add_theme_color_override("font_outline_color", Color("3a2a22"))
	_plate.add_theme_constant_override("outline_size", 5)
	_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate.size = Vector2(160, 16)
	_plate.position = Vector2(-80, 3)
	_plate.z_index = 9
	add_child(_plate)
	dress(Party.members.get(id, {}))


func dress(info: Dictionary) -> void:
	if info.is_empty():
		return
	hero_name = str(info["name"])
	level = int(info["level"])
	_plate.text = hero_name + ("" if str(info["title"]) == "" else "\n" + Deeds.title_of(info["title"]))
	doll.dress(info["look"], info["gear"], info["costume"])
	_job = info["class"]
	_weapon = info["gear"].get("weapon", "")
	_stand(0)


func center() -> Vector2:
	return global_position - Vector2(0, 28)


func hurt_rect() -> Rect2:
	return Rect2(global_position - Vector2(10, 48), Vector2(20, 48))


func unseen() -> bool:
	return _hidden


# --- What their game says ------------------------------------------------------------------------

## The other end of `hear_move`.
static func report(player: Player) -> PackedFloat32Array:
	var doll_now: PaperDoll = player.doll
	var parts: PackedFloat32Array = [player.global_position.x, player.global_position.y, player.facing, PaperDoll.ANIMS.keys().find(doll_now.anim), doll_now.speed,
		doll_now.stride, Game.hero.hp / maxf(1.0, float(Game.stats()["max_hp"])),
		Flag.DEAD * int(player.dead) + Flag.HIDDEN * int(player.unseen()) + Flag.STILL * int(not doll_now.playing) + Flag.MOUNTED * int(player.mounted) + _stance(player.style)]
	for key: String in player.pack.pets:
		var pet: Pet = player.pack.pets[key]
		if is_instance_valid(pet):
			parts.append_array(pet.report())
	return parts


func hear_move(parts: PackedFloat32Array) -> void:
	if parts.size() < Part.PETS or not Array(parts).all(func(n: float) -> bool: return is_finite(n)):
		return
	var spot: Vector2 = Vector2(parts[Part.X], parts[Part.Y])
	if _goal == Vector2.INF or position.distance_to(spot) > FAR:
		position = spot
	_goal = spot
	facing = 1 if parts[Part.FACING] >= 0.0 else -1
	health = clampf(parts[Part.HEALTH], 0.0, 1.0)
	var flags: int = int(parts[Part.FLAGS])
	var was_dead: bool = dead
	dead = flags & Flag.DEAD
	_hidden = flags & Flag.HIDDEN
	doll.playing = not flags & Flag.STILL
	doll.scale.x = facing
	doll.stride = clampf(parts[Part.STRIDE], 0.0, 4.0)
	doll.modulate.a = 0.35 if _hidden else 1.0
	var anim: String = PaperDoll.ANIMS.keys()[clampi(int(parts[Part.ANIM]), 0, PaperDoll.ANIMS.size() - 1)]
	if dead:
		doll.play("death", not was_dead)
	elif _acting <= 0.0:
		doll.play(anim, false, clampf(parts[Part.SPEED], 0.0, 8.0))
	_ride(flags & Flag.MOUNTED)
	_stand(flags)
	_show_pets(parts.slice(Part.PETS))


static func _stance(style: Playstyle) -> int:
	if style is FeatherStyle:
		return (style as FeatherStyle).code() * QUIVER
	var wind: WindStyle = style as WindStyle
	return 0 if wind == null else Flag.HOVER * int(wind.open) + Flag.BOTH * int(wind.both > 0.0)


## The stance of a friend from the Windhover line, or the arrows around one from the Fletcher line.
func _stand(flags: int) -> void:
	FxBase.for_friend = true
	WindStyle.show_stance(doll, _job, DB.item(_weapon), flags & Flag.HOVER, flags & Flag.BOTH)
	FxBase.for_friend = false
	if DB.classes[_job].get("style", "") != "feather":
		if _quiver != null:
			_quiver.queue_free()
			_quiver = null
		return
	if _quiver == null:
		_quiver = Quiver.new()
		add_child(_quiver)
	_quiver.rank = int(DB.classes[_job]["tier"])
	_quiver.facing = facing
	_quiver.read(flags / QUIVER)
	_quiver.modulate.a = doll.modulate.a


func swing(anim: String, duration: float) -> void:
	if PaperDoll.ANIMS.has(anim) and not dead:
		_acting = clampf(duration, 0.05, 3.0)
		doll.play(anim, true, doll.length(anim) / _acting)


func _ride(on: bool) -> void:
	if on:
		_strider = Player.call_mount(self, _strider, Game.world.map.def.get("water", false))
	if _strider != null:
		_strider.visible = on
		_strider.flip_h = facing < 0
		_strider.frame = 4 + floori(Time.get_ticks_msec() / 90.0) % 4 if position.distance_to(_goal) > 3.0 else 0
	doll.position.y = -Player.SADDLE if on else 0.0


## Four numbers for each animal: which one, x, y, and its picture (negative when it looks left).
func _show_pets(parts: PackedFloat32Array) -> void:
	var amount: int = mini(parts.size() / 4, 3)
	while _pets.size() < amount:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.hframes = 6
		sprite.vframes = 2
		sprite.top_level = true
		sprite.z_index = 4
		add_child(sprite)
		_pets.append(sprite)
	for i: int in _pets.size():
		_pets[i].visible = i < amount
		if i >= amount:
			continue
		var ids: Array[String] = Pet.kinds()
		var def: Dictionary = DB.skills[ids[clampi(int(parts[i * 4]), 0, ids.size() - 1)]]["pet"]
		Pet.picture(_pets[i], def)
		var spot: Vector2 = Vector2(parts[i * 4 + 1], parts[i * 4 + 2])
		_pets[i].global_position = spot if _pets[i].global_position.distance_to(spot) > FAR else _pets[i].global_position.lerp(spot, 0.6)
		_pets[i].frame = clampi(absi(int(parts[i * 4 + 3])) - 1, 0, 11)
		_pets[i].flip_h = parts[i * 4 + 3] < 0.0


# --- Every frame ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_acting = maxf(0.0, _acting - delta)
	if _goal != Vector2.INF:
		position = position.lerp(_goal, 1.0 - exp(-SMOOTH * delta))
	queue_redraw()


func _draw() -> void:
	if health >= 1.0 and not dead:
		return
	draw_rect(Rect2(-21, -84, 42, 6), Color("3a2a22"))
	draw_rect(Rect2(-20, -83, 40.0 * health, 4), Color("8ff08a") if health > Player.LOW_HEALTH else Color("ff8a5c"))
