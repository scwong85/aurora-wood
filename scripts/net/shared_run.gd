class_name SharedRun
extends SharedMap
## A dungeon run with friends: a SharedMap that also shares the revives, the gate and the way from area to area.
## Whoever runs the area decides these.

const LEAVING: float = 5.0  # time to pick things up before the party moves on
const LOADING: float = 6.0  # the slowest game gets this long to build an area

var run: DungeonRun = null
var starter: int = 0  # who opened the gate runs the first area
var others: Array = []  # friends who are in this run
var countdown: float = -1.0
var _asked: Dictionary = {}
var _wanted: int = 0  # area the party is in, for a game that is still loading the last one


func arrived(begins: bool = false) -> void:
	_asked.clear()
	countdown = -1.0
	run.party = others.size() + 1
	super(begins)


func _place() -> int:
	return key_of("%s#%d" % [world.map.def["id"], run.seed_value])


## The same game goes on running the monsters from area to area.
func _is_first() -> bool:
	return others.is_empty() or (starter == Party.me if run.number == 0 else mine)


func _patience() -> float:
	return -LOADING


func company() -> int:
	return others.size()


func _may_be_here(id: int) -> bool:
	return id in others


func gone(id: int) -> void:
	others.erase(id)
	_asked.erase(id)
	super(id)
	if others.is_empty() and not mine:
		_take_over()


func alone() -> void:
	others.clear()
	super()


func leave() -> void:
	Party.send("left")


# --- Messages ---------------------------------------------------------------------------------------

## To everybody in the run, also to those who are an area behind.
func _shout(kind: String, parts: Array = []) -> void:
	for id: int in others:
		Party.send(kind, parts, id)


func hear(from: int, m: Array) -> void:
	if not from in others:
		return
	match str(m[0]):
		"left":
			gone(from)
		"onward":
			ask_onward(from)
		"rise":
			_raise(from)
		"countdown":
			_count(m[1])
		"area":
			_go(m[1])
		"risen":
			run.revives = m[2]
			if m[1] == Party.me:
				rise()
		"over":
			if run.revives <= 0:
				_lost()
		_:
			super(from, m)


func _extra() -> Array:
	return [world.area.left(), world.area.open, run.revives, roundi(run.time)]


func _hear_extra(parts: Array) -> void:
	if parts.size() == 4 and parts[0] is int and parts[1] is bool and parts[2] is int and parts[3] is int:
		run.revives = parts[2]
		if absf(run.time - parts[3]) > 1.5:
			run.time = parts[3]
		world.area.hear(parts[0], parts[1])


# --- Falling and getting up ---------------------------------------------------------------------------------

func ask_rise() -> void:
	if mine:
		_raise(Party.me)
	else:
		ask_owner("rise", [])


func _raise(id: int) -> void:
	if not mine or run.revives <= 0:
		return
	run.revives -= 1
	_shout("risen", [id, run.revives])
	if id == Party.me:
		rise()


func rise() -> void:
	if Game.player.dead:
		world.stand_up()
		Events.hero_rose.emit()


func _lost() -> void:
	if Game.player.dead:
		Game.toast("The wood sends the party home", Color("ffd9a0"))
		Events.hero_rose.emit()
		world.keep_drops()
		world.revive(false)


## With no revives left and nobody standing the run is over.
func _check_lost() -> void:
	if run.revives > 0 or not Game.player.dead or run.cleared:
		return
	for id: int in others:
		if ally(id) == null or not ally(id).dead:
			return
	_shout("over")
	_lost()


# --- Moving on ----------------------------------------------------------------------------------------------

## Somebody stands in the open gate. The party follows after a moment, or at once when everybody has asked.
func ask_onward(id: int) -> void:
	if not mine:
		if countdown < 0.0 and id == Party.me:
			ask_owner("onward", [])
		return
	if not world.area.open or run.number + 1 >= run.areas.size():
		return
	_asked[id] = true
	if countdown < 0.0:
		_shout("countdown", [LEAVING])
		_count(LEAVING)
	if _asked.size() > others.size():
		countdown = 0.0


func _count(seconds: float) -> void:
	countdown = clampf(seconds, 0.0, 30.0)
	Game.toast("The party moves on in %d seconds" % roundi(countdown), Color("ffe07a"))


func _go(number: int) -> void:
	_wanted = clampi(number, 0, run.areas.size() - 1)
	if number <= run.number or number >= run.areas.size() or world._travelling:
		return
	countdown = -1.0
	if mine:
		_shout("area", [number])
	if Game.player.dead:
		rise()
	world.keep_drops()
	Events.run_moves_on.emit()
	world.travel(run.map_id(number), "")


func _physics_process(delta: float) -> void:
	if world._travelling:
		return
	if _wanted > run.number:
		_go(_wanted)
		return
	if countdown >= 0.0:
		countdown = maxf(0.0, countdown - delta)
		if mine and countdown <= 0.0:
			_go(run.number + 1)
			return
	super(delta)
	if mine:
		_check_lost()
