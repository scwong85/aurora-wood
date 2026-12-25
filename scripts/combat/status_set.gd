class_name StatusSet
extends RefCounted
## Timed status effects on the player or a monster: stun, slow, poison, burn, seal, darkness, weakness,
## chill (its power is the number of layers) and frozen.

var active: Dictionary = {}  # id -> {"time": float, "power": float, "tick": float}


func apply(id: String, duration: float, power: float = 0.0) -> void:
	var current: Dictionary = active.get(id, {"time": 0.0, "power": 0.0, "tick": 1.0})
	current["time"] = maxf(float(current["time"]), duration)
	current["power"] = maxf(float(current["power"]), power)
	active[id] = current


func has(id: String) -> bool:
	return active.has(id)


func cure(ids: Array) -> void:
	for id: String in ids:
		active.erase(id)


func clear() -> void:
	active.clear()


## Advances timers and returns poison and burn damage due this step.
func tick(delta: float) -> int:
	var damage: int = 0
	for id: String in active.keys():
		var state: Dictionary = active[id]
		state["time"] = float(state["time"]) - delta
		if id == "poison" or id == "burn":
			state["tick"] = float(state["tick"]) - delta
			if float(state["tick"]) <= 0.001:  # tolerate float drift so the last tick lands
				state["tick"] = float(state["tick"]) + 1.0
				# A friend's burn has no power here; their own game counts it.
				damage += maxi(1, int(state["power"])) if float(state["power"]) > 0.0 else 0
		if float(state["time"]) <= 0.0:
			active.erase(id)
	return damage


func speed_mult() -> float:
	if has("stun"):
		return 0.0
	var chill: float = 1.0 - 0.12 * float(active["chill"]["power"]) if has("chill") else 1.0
	return minf(chill, 0.5 if has("slow") else 1.0)


func accuracy_mult() -> float:
	return 0.5 if has("darkness") else 1.0


func attack_mult() -> float:
	return 0.7 if has("weakness") else 1.0
