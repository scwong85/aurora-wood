class_name Pet
extends Node2D
## An animal that stays with the hero. Wolves run and leap over the ground; owls fly, shoot feathers and fetch loot.
## The origin is between the feet. Orders, marks and strength come from the Pack.

const SHEETS: Dictionary = {"wolf": "grey_wolf", "owl": "glacier_owl"}
const TOO_FAR: float = 620.0
const RUN: float = 330.0
const SIGHT: float = 400.0  # how far from the hero a pet looks for prey
const GUARD_SIGHT: float = 170.0
const REST: int = 11

var id: String = ""
var kind: String = "wolf"
var def: Dictionary = {}
var player: Player = null
var pack: Pack = null
var facing: int = 1
var _wait: float = 0.5
var _clock: float = 0.0
var _pose: int = -1
var _pose_time: float = 0.0
var _placed: bool = false
var _sprite: Sprite2D = Sprite2D.new()


static func create(look: Dictionary) -> Pet:
	var pet: Pet = PetOwl.new() if look["kind"] == "owl" else PetWolf.new()
	pet.kind = look["kind"]
	pet.def = look
	return pet


func _ready() -> void:
	_sprite.texture = load(Monster.DIR + SHEETS[kind] + ".png")
	_sprite.hframes = 6
	_sprite.vframes = 2
	_sprite.self_modulate = Color(str(def.get("tint", "ffffff"))) * float(def.get("bright", 1.0))
	_sprite.self_modulate.a = 1.0
	var frame: float = _sprite.texture.get_width() / 6.0
	var factor: float = float(def["size"]) / frame
	_sprite.scale = Vector2(factor, factor)
	_sprite.position.y = -frame * factor * 0.422
	add_child(_sprite)
	z_index = 4
	Events.map_changed.connect(_on_map_changed)
	_come_home()


func _physics_process(delta: float) -> void:
	_clock += delta
	_wait -= delta * (2.0 if pack.frenzy > 0.0 else 1.0)
	_pose_time = maxf(0.0, _pose_time - delta)
	if not _placed or position.distance_to(player.global_position) > TOO_FAR:
		_come_home()
	_live(delta)
	_sprite.flip_h = facing < 0
	var glow: float = 1.0 + (0.25 + 0.15 * sin(_clock * 12.0) if pack.frenzy > 0.0 else 0.0)
	_sprite.modulate = Color(glow, glow * 1.05, glow)


func _on_map_changed(_map: String) -> void:
	_placed = false


## Overridden by each kind.
func _live(_delta: float) -> void:
	pass


func _home() -> Vector2:
	return player.global_position


## Appears next to the hero, for a new map or when left far behind.
func _come_home() -> void:
	_placed = true
	position = _home()
	reset_physics_interpolation()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func pose_for(frame: int, seconds: float) -> void:
	_pose = frame
	_pose_time = seconds


func leap(_to: Vector2, _height: float, _seconds: float, _hit: Callable, _hit_at: float) -> void:
	pass


## Power, reach and look of this pet's own bite or shot.
func _spec(extra: Dictionary = {}) -> Dictionary:
	var spec: Dictionary = SkillCaster.spec_for(DB.skills[id], maxi(1, Game.hero.skill_level(id)))
	spec["percent"] = float(spec["percent"]) * pack.strength()
	spec["follow_up"] = false
	spec.merge(extra, true)
	return spec


func every() -> float:
	return float(def["every"]) / (1.0 + float(Game.stats()["pet_speed"]) / 100.0)


func _prey() -> Monster:
	if player.dead or Game.world.is_town():
		return null
	var marked: Monster = pack.marked()
	if marked != null and marked.center().distance_to(player.center()) < TOO_FAR:
		return marked
	var best: Monster = null
	var reach: float = SIGHT if pack.order == Pack.HUNT else GUARD_SIGHT
	for monster: Monster in Game.world.monsters():
		var offset: Vector2 = monster.center() - player.center()
		if monster.is_hittable() and absf(offset.y) < 220.0 and offset.length() < reach:
			reach = offset.length()
			best = monster
	return best
