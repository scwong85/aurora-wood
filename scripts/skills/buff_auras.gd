class_name BuffAuras
extends Node2D
## Keeps each active buff's small aura on the hero, and lets it fade when the buff ends.

var _shown: Dictionary = {}


func _process(_delta: float) -> void:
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
