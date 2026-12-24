class_name Projectile
extends Sprite2D
## Straight-flying shot from the player (hits monsters) or a monster (hits the player).

const DIR: String = "res://assets/sprites/fx/"
const PLAYER_SPEED: float = 620.0
const AIM_ASSIST: float = 60.0

var direction: Vector2 = Vector2.RIGHT
var speed: float = PLAYER_SPEED
var reach: float = 300.0
var spec: Dictionary = {}
var shooter: Player = null
var source: Dictionary = {}
var attack: float = 0.0
var _travelled: float = 0.0
var _seen: Array[Monster] = []
var _spin: bool = false
var _returning: bool = false


func setup(art: String, tint: Color) -> void:
	var look: Dictionary = spec.get("fx", {})
	if look.has("shot"):
		scale.y = 1.0 if direction.x >= 0.0 else -1.0
		speed = float(look.get("speed", PLAYER_SPEED))
		for data: Dictionary in look["shot"]:
			var layer: Fx = Fx.new()
			layer.setup(data.merged({"loop": true}), tint)
			layer.position = Vector2(float(data.get("x", 0)), float(data.get("y", 0)))
			add_child(layer)
	else:
		texture = load(DIR + art + ".png")
		modulate = tint
	_spin = art == "star" and not look.has("shot")
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	var step: float = speed * delta
	var from: Vector2 = global_position
	global_position += direction * step
	_travelled += step
	if _spin:
		rotation += delta * 22.0
	if _returning:
		_fly_home()
	var path: Rect2 = Rect2(from, Vector2.ZERO).expand(global_position).grow(7.0)
	if shooter != null:
		_check_monsters(path)
	elif Game.player != null and path.intersects(Game.player.hurt_rect()):
		Game.player.hurt(source, attack, from.x - direction.x * 40.0, true, self)
		queue_free()
	elif not Game.world.pillars.is_empty() and Game.world.pillar_in(path) != null:
		Game.world.vfx("hit", global_position, Color("d9a86a"), 1, 0.7)
		queue_free()
	if _returning:
		if _travelled > reach * 3.0:
			queue_free()
	elif _travelled >= reach or Game.world.map.is_solid(Vector2i((global_position / MapData.TILE).floor())):
		_done()


## A star that is made to come back turns round here; every other shot ends.
func _done() -> void:
	if shooter == null or not (spec.get("skill", {}) as Dictionary).get("returns", false):
		queue_free()
		return
	_returning = true
	_seen.clear()
	_travelled = 0.0
	spec = spec.duplicate()
	spec["percent"] = float(spec["percent"]) * float(spec["skill"]["returns"])
	spec["follow_up"] = false


func _fly_home() -> void:
	if not is_instance_valid(shooter) or shooter.dead:
		queue_free()
		return
	direction = global_position.direction_to(shooter.center())
	speed += 14.0
	if not _spin:
		rotation = direction.angle()
		scale.y = 1.0 if direction.x >= 0.0 else -1.0
	if global_position.distance_to(shooter.center()) < 24.0:
		if shooter.style is MoonStyle:
			(shooter.style as MoonStyle).caught(spec)
		queue_free()


func _check_monsters(path: Rect2) -> void:
	for monster: Monster in Game.world.monsters():
		if monster in _seen or not monster.is_hittable() or not path.intersects(monster.hurt_rect()):
			continue
		_seen.append(monster)
		if not (spec.get("fx", {}) as Dictionary).has("impact"):
			Game.world.vfx(str(spec["vfx"]), monster.center(), modulate, 1 if direction.x > 0.0 else -1, 0.8)
		SkillCaster.hit_monster(shooter, monster, spec)
		if _seen.size() >= int(spec["targets"]) and not _returning:
			_done()
			return


## Tilts a player's shot toward the closest monster in front, so small height differences do not matter.
static func aim(from: Vector2, facing: int, max_range: float) -> Vector2:
	var best: Vector2 = Vector2(facing, 0)
	var best_distance: float = max_range
	for monster: Monster in Game.world.monsters():
		var offset: Vector2 = monster.center() - from
		var ahead: float = offset.x * facing
		if monster.is_hittable() and ahead > 0.0 and ahead < best_distance \
				and absf(offset.y) < AIM_ASSIST and absf(offset.y) < ahead + 20.0:
			best_distance = ahead
			best = offset.normalized()
	return best
