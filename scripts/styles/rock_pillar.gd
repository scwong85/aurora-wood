class_name RockPillar
extends Node2D
## A pillar of rock raised by the hammer line. Monsters cannot walk through it, and it stops their shots.

const LIFE: float = 14.0
const SIZE: Vector2 = Vector2(46, 92)

var broken: bool = false
var _time: float = 0.0
var _layers: Array[Fx] = []


func _ready() -> void:
	z_index = 1
	Game.world.pillars.append(self)
	Events.map_changed.connect(queue_free.unbind(1))
	for data: Dictionary in DB.effects["stone_garden"]["stand"]:
		var layer: Fx = Fx.new()
		layer.setup(data.merged({"loop": true}), Color("c9985a"))
		add_child(layer)
		_layers.append(layer)
	Game.world.fx(DB.effects["stone_garden"]["rise"], global_position, Color("c9985a"))


func _exit_tree() -> void:
	Game.world.pillars.erase(self)


func body() -> Rect2:
	return Rect2(global_position - Vector2(SIZE.x * 0.5, SIZE.y), SIZE)


func _physics_process(delta: float) -> void:
	_time += delta
	if _time > LIFE and not broken:
		crumble()


func crumble() -> void:
	broken = true
	Game.world.pillars.erase(self)
	for layer: Fx in _layers:
		layer.ending = true
	var tween: Tween = create_tween()
	tween.tween_interval(0.3)
	tween.tween_callback(queue_free)
