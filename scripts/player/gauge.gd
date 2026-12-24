class_name Gauge
extends RefCounted
## A small resource that belongs to one job line, such as the Edge of the sword line. The job's `gauge` entry in
## classes.json names it and sets its limit. It fills through play and fades
## when nothing happens, unless `fade` is 0 because the job's Playstyle keeps it up to date.

var value: int = 0
var _idle: float = 0.0


func rules() -> Dictionary:
	return Game.hero.class_def().get("gauge", {})


func most() -> int:
	var base: int = int(rules().get("max", 0))
	return base + floori(float(Game.stats()["gauge_bonus"]) + 0.01) if base > 0 else 0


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
	if float(rules().get("fade", 12.0)) <= 0.0:
		return
	_idle += delta
	if value > 0 and _idle > float(rules().get("fade", 12.0)):
		value -= 1
		_idle -= 2.0
