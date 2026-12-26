class_name BuffAuras
extends Node2D
## Keeps each active buff's small aura on the hero, and lets it fade when the buff ends.

## Shapes with a front and a back. They turn with the hero. Everything else would only jump.
const TURNING: PackedStringArray = ["beast", "wind"]

var _shown: Dictionary = {}
var _turning: Array[Fx] = []
var _gauge: Fx = null
var _level: int = 0


func _process(_delta: float) -> void:
	_show_gauge()
	_turn()
	var buffs: Dictionary = Game.hero.buffs if Game.hero != null else {}
	for id: String in _shown.keys():
		if not buffs.has(id) or not Fx.full():
			for layer: Fx in _shown[id]:
				if is_instance_valid(layer):
					layer.ending = true
			_shown.erase(id)
	if not Fx.full():
		return
	for id: String in buffs:
		var recipe: Dictionary = DB.effects.get(id, {})
		if _shown.has(id) or not recipe.has("aura"):
			continue
		_shown[id] = []
		for data: Dictionary in recipe["aura"]:
			var layer: Fx = Fx.new()
			layer.setup(data.merged({"loop": true}), Color(str(DB.skills[id]["tint"])))
			layer.position = Vector2(float(data.get("x", 0)), float(data.get("y", -30)))
			layer.show_behind_parent = bool(data.get("behind", false))
			add_child(layer)
			_shown[id].append(layer)
			if str(data["shape"]) in TURNING or float(data.get("x", 0)) != 0.0:
				_turning.append(layer)
				_turn()


func _turn() -> void:
	var facing: int = (get_parent() as Player).facing
	for i: int in range(_turning.size() - 1, -1, -1):
		var layer: Fx = _turning[i]
		if not is_instance_valid(layer):
			_turning.remove_at(i)
		elif signf(layer.scale.x) != facing:
			layer.scale.x *= -1.0
			layer.position.x *= -1.0


## Whatever fills the job's gauge also circles the hero, so nobody has to look away from the fight.
func _show_gauge() -> void:
	var gauge: Gauge = (get_parent() as Player).gauge
	if gauge.value == _level:
		return
	_level = gauge.value
	if _gauge != null:
		_gauge.queue_free()
		_gauge = null
	if _level == 0 or not gauge.rules().has("aura"):
		return
	var recipe: Dictionary = gauge.rules()["aura"]
	_gauge = Fx.new()
	_gauge.setup(recipe.merged({"n": _level, "loop": true}), Color(str(recipe["c"])))
	_gauge.position.y = float(recipe.get("y", -30))
	add_child(_gauge)
