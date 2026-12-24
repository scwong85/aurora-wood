class_name Gauge
extends RefCounted
## A small resource that belongs to one job line, such as the Edge of the sword line. The job's `gauge` entry in
## classes.json names it and sets its limit. It fills through play, not over time, and fades when nothing happens.

var value: int = 0
var _idle: float = 0.0


func rules() -> Dictionary:
	return Game.hero.class_def().get("gauge", {})


func most() -> int:
	return int(rules().get("max", 0))


func gain(amount: int) -> void:
	value = mini(value + amount, most())
	_idle = 0.0


## Empties the gauge and returns how much was in it.
func spend() -> int:
	var spent: int = value
	value = 0
	return spent


func tick(delta: float) -> void:
	value = mini(value, most())
	_idle += delta
	if value > 0 and _idle > float(rules().get("fade", 12.0)):
		value -= 1
		_idle -= 2.0
