class_name DungeonArea
extends Node2D
## Runs one area of the Shifting Wood: counts what is left, opens the gate, and brings out the chest.

var run: DungeonRun = null
var open: bool = false
var chest: DungeonChest = null
var _left: int = 0
var _check: float = 0.0


func _ready() -> void:
	_left = Game.world.map.def["spawns"].size()
	var kind: String = run.kinds[run.number]
	Game.toast({"hunt": "Clear the area to open the gate", "champion": "A champion guards the gate", "vault": "Clear the area to open the vault",
		"boss": "Something old is waiting here"}[kind], Color("ffe07a"))


func left() -> int:
	return _left


## A friend's game counts the monsters, this one only listens.
func hear(amount: int, is_open: bool) -> void:
	_left = amount
	if is_open and not open:
		_finish()


func _physics_process(delta: float) -> void:
	if Game.world.follows():
		if not run.cleared:
			run.time += delta
		return
	if not run.cleared:
		run.time += delta
	_check -= delta
	if open or _check > 0.0:
		return
	_check = 0.25
	_left = Game.world.waiting()
	if _left == 0:
		_finish()


func _finish() -> void:
	open = true
	var kind: String = run.kinds[run.number]
	var gate: Array = Game.world.map.def["gate"]
	var spot: Vector2 = MapData.feet(float(gate[0]), float(gate[1]))
	Sound.play("quest")
	if Game.world.shared_run() != null:
		Game.world.shared_run().rise()
	if kind == "boss":
		run.finish(Game.hero)
		spot = MapData.feet(float(gate[0]) + 7.0, float(gate[1]))
		_place_chest(spot, true)
		Game.toast("%s cleared in %s!%s" % [run.title(), run.clock(), "  Your best time!" if run.record else ""], Color("ffe07a"))
		_gate(MapData.feet(float(gate[0]) + 2.0, float(gate[1])), "Leave the wood", Game.hero.town_id)
		Game.save()
		return
	Game.toast("The gate is open", Color("c9f0a8"))
	if kind == "vault":
		_place_chest(spot - Vector2(5.0 * MapData.TILE, 0), false)
	_gate(spot, "Onward", run.map_id(run.number + 1))


func _place_chest(spot: Vector2, last: bool) -> void:
	chest = DungeonChest.new()
	chest.run = run
	chest.last = last
	chest.position = Vector2(spot.x, Game.world.map.floor_below(spot - Vector2(0, 70)))
	Game.world.add_actor(chest)


func _gate(spot: Vector2, text: String, target: String) -> void:
	var portal: Portal = Portal.new()
	portal.def = {"id": "gate", "map": target, "portal": "", "label": text}
	portal.position = spot
	Game.world.add_actor(portal)
	Events.map_changed.emit(Game.hero.map_id)
