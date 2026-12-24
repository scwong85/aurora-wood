class_name Pack
extends Node
## The beasts of the hunter line. Every learned skill with a `pet` entry keeps one animal at the hero's side.
## The pack follows an order, chases a marked enemy first, and can be driven into a frenzy.

const HUNT: String = "hunt"
const GUARD: String = "guard"

var player: Player = null
var order: String = HUNT
var mark_time: float = 0.0
var frenzy: float = 0.0
var pets: Dictionary = {}
var _mark: Variant = null
var _mark_bonus: float = 0.0
var _mark_sign: Variant = null
var _marking: bool = false
var _check: float = 0.0


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		sync()
	frenzy = maxf(0.0, frenzy - delta)
	mark_time = maxf(0.0, mark_time - delta)
	if _marking and marked() == null:
		clear_mark()


## Calls the animals the hero has learned, and sends home those that no longer belong.
func sync() -> void:
	for id: String in pets.keys():
		if not is_instance_valid(pets[id]) or Game.hero.skill_level(id) <= 0:
			if is_instance_valid(pets[id]):
				pets[id].queue_free()
			pets.erase(id)
	for id: String in Game.hero.skills:
		if DB.skills[id].has("pet") and not pets.has(id):
			var pet: Pet = Pet.create(DB.skills[id]["pet"])
			pet.id = id
			pet.pack = self
			pet.player = player
			pets[id] = pet
			Game.world.add_child(pet)


func pet(kind: String) -> Pet:
	for id: String in pets:
		if is_instance_valid(pets[id]) and pets[id].kind == kind:
			return pets[id]
	return null


# --- Orders -----------------------------------------------------------------------------------

func order_skill() -> String:
	for id: String in Game.hero.skills:
		if DB.skills[id]["type"] == "order":
			return id
	return ""


## What the current order gives: more pet damage while hunting, less damage taken while guarding.
func order_bonus(wanted: String) -> float:
	var id: String = order_skill()
	if id == "" or order != wanted or pets.is_empty():
		return 0.0
	return Scaling.value(DB.skills[id]["orders"][wanted], Game.hero.skill_level(id))


func change_order() -> void:
	order = GUARD if order == HUNT else HUNT
	Game.world.number(player.center() + Vector2(0, -34), "Hunt!" if order == HUNT else "Guard!", Color("c9f5a0"))


## Share of the hero's strength a pet fights with.
func strength() -> float:
	return 1.0 + (float(Game.stats()["pet_damage"]) + order_bonus(HUNT)) / 100.0


# --- The marked enemy ---------------------------------------------------------------------------

func marked() -> Monster:
	if mark_time <= 0.0 or not is_instance_valid(_mark):
		return null
	var monster: Monster = _mark
	return monster if monster.is_hittable() else null


func set_mark(monster: Monster, seconds: float, bonus: float) -> void:
	clear_mark()
	_marking = true
	_mark = monster
	_mark_bonus = bonus
	mark_time = seconds
	var recipe: Dictionary = DB.effects["mark_prey"]["sign"]
	var sign_layer: Fx = Fx.new()
	sign_layer.setup(recipe.merged({"loop": true}), Color(str(recipe["c"])))
	sign_layer.position.y = -monster.size().y - 34.0
	sign_layer.z_index = 6
	monster.add_child(sign_layer)
	_mark_sign = sign_layer


func clear_mark() -> void:
	if is_instance_valid(_mark_sign):
		_mark_sign.ending = true
	_marking = false
	_mark_sign = null
	_mark = null
	mark_time = 0.0


func damage_mult(monster: Monster) -> float:
	return 1.0 + _mark_bonus / 100.0 if mark_time > 0.0 and is_instance_valid(_mark) and _mark == monster else 1.0


# --- Skills the wolf carries out ------------------------------------------------------------------

## The wolf leaps onto the enemy ahead. Without a wolf the blow still lands there.
func pounce(spec: Dictionary) -> void:
	sync()
	var spot: Vector2 = player.global_position + Vector2(player.facing * 150.0, 0)
	var prey: Monster = _ahead(float(spec["range"]))
	if prey != null:
		spot = prey.global_position + Vector2(0, float(prey.def.get("altitude", 0.0)))
	spot.y = Game.world.map.floor_below(spot - Vector2(0, 8))
	var land: Callable = _land_pounce.bind(spot, spec)
	var wolf: Pet = pet("wolf")
	if wolf == null:
		land.call()
	else:
		wolf.leap(spot, 90.0, 0.3, land, 1.0)


func _land_pounce(spot: Vector2, spec: Dictionary) -> void:
	_blast(spot, spec)
	Game.world.shake(5.0)
	Sound.play("impact_heavy")


## The wolf throws its head back, and everything around it loses heart.
func howl(spec: Dictionary) -> void:
	sync()
	var wolf: Pet = pet("wolf")
	if wolf != null:
		wolf.pose_for(10, 0.8)
	_blast(wolf.global_position if wolf != null else player.global_position, spec)


func _blast(spot: Vector2, spec: Dictionary) -> void:
	var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
	Game.world.fx((spec["fx"] as Dictionary).get("land", []), spot, Color(str(spec["tint"])), player.facing)
	SkillCaster.hit_area(player, Rect2(spot - Vector2(size.x * 0.5, size.y - 10.0), size), spec)


func _ahead(reach: float) -> Monster:
	var prey: Monster = marked()
	if prey != null and prey.center().distance_to(player.center()) < reach * 1.4:
		return prey
	prey = null
	for monster: Monster in Game.world.monsters():
		var offset: Vector2 = monster.center() - player.center()
		if monster.is_hittable() and offset.x * player.facing > -20.0 and absf(offset.y) < 130.0 and offset.length() < reach:
			reach = offset.length()
			prey = monster
	return prey
