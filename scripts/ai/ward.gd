class_name Ward
extends Monster
## Something in a boss fight that friends have to break together: a heart lantern that keeps the boss safe, or roots
## that hold one of the heroes. It stands still, harms nobody by itself, and has only so much time.

const LANTERN_TIME: float = 14.0
const SNARE_TIME: float = 9.0

var holds: int = 0  # number of the hero in these roots
var _age: float = 0.0


func _ready() -> void:
	super()
	if not shields():
		z_index = 6  # around the hero, not behind


func shields() -> bool:
	return def["ward"] == "lantern"


func time_left() -> float:
	return (LANTERN_TIME if shields() else SNARE_TIME) - _age


func is_dangerous() -> bool:
	return false


func _stagger(_direction: int) -> void:
	set_state(State.HIT)


func shove(_speed: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	super(delta)


func _think(_delta: float) -> void:
	_moving = false
	if state == State.HIT and state_time > 0.2:
		set_state(State.ROAM)
	if time_left() < 1.5 and state == State.ROAM:
		set_state(State.WINDUP)
	if time_left() <= 0.0:
		var boss: Monster = Game.world.party_boss()
		if boss != null:
			boss.tasks.ran_out(self)
		_die()


func _draw() -> void:
	super()
	if state == State.DEAD:
		return
	var share: float = clampf(time_left() / (LANTERN_TIME if shields() else SNARE_TIME), 0.0, 1.0)
	var spot: Vector2 = Vector2(0, -size().y - 26.0)
	draw_circle(spot, 9.0, Color("3a2a22"))
	draw_arc(spot, 6.5, -PI / 2.0, -PI / 2.0 + TAU * share, 20, Color("ffd257") if share > 0.3 else Color("ff7a5c"), 4.0)
