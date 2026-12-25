extends Node
## Friends playing together: who is in the party, and the messages between their games. A shared dungeon run is looked
## after by SharedRun; everything outside a dungeon stays every hero's own.

signal changed
signal ended(why: String)
## Asks the interface to close whatever is open, because a run begins.
signal run_starting

enum State { ALONE, CONNECTING, TOGETHER }

const HEROES: int = 4
const HOST: int = 1
## Every message and the types of its parts. Whatever does not fit is dropped.
const SHAPES: Dictionary = {
	"who": [TYPE_DICTIONARY], "ready": [TYPE_BOOL], "start": [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY],
	"here": [TYPE_INT], "all": [TYPE_INT, TYPE_ARRAY], "spawn": [TYPE_INT, TYPE_STRING, TYPE_VECTOR2, TYPE_BOOL],
	"snap": [TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_PACKED_FLOAT32_ARRAY], "die": [TYPE_INT],
	"hit": [TYPE_INT, TYPE_FLOAT, TYPE_INT], "afflict": [TYPE_INT, TYPE_STRING, TYPE_FLOAT], "push": [TYPE_INT, TYPE_FLOAT],
	"daze": [TYPE_INT, TYPE_FLOAT, TYPE_INT],
	"shot": [TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT, TYPE_FLOAT],
	"hazard": [TYPE_INT, TYPE_STRING, TYPE_RECT2, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT],
	"move": [TYPE_INT, TYPE_PACKED_FLOAT32_ARRAY], "swing": [TYPE_STRING, TYPE_FLOAT],
	"look": [TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_VECTOR2, TYPE_INT], "fly": [TYPE_STRING, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT],
	"pillar": [TYPE_VECTOR2], "heal": [TYPE_FLOAT, TYPE_RECT2], "onward": [], "countdown": [TYPE_FLOAT], "area": [TYPE_INT],
	"rise": [], "risen": [TYPE_INT, TYPE_INT], "over": [], "left": [],
}
const FROM_HOST: Array[String] = ["start", "all", "spawn", "snap", "die", "shot", "hazard", "countdown", "area", "risen", "over"]

var state: State = State.ALONE
var me: int = 0
var room: String = ""
## Addresses to tell friends when this game hosts on the local network.
var addresses: Array[String] = []
## Number -> {name, level, class, look, gear, ready, running}. Includes this game's own hero.
var members: Dictionary = {}
var _link: NetLink = null
var _lan: LanRelay = null
var _known: String = ""
var _check: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func together() -> bool:
	return state == State.TOGETHER


func hosting() -> bool:
	return me == HOST


func friends() -> Array:
	return members.keys().filter(func(id: int) -> bool: return id != me)


func waited() -> float:
	return _link.waited if _link != null else 0.0


# --- Coming together ------------------------------------------------------------------------------

static func relay_url() -> String:
	var own: String = str(Settings.get_value("relay")).strip_edges()
	return tidy_url(own if own != "" else str(DB.net.get("relay", "")))


## Accepts what people type: an address with or without a scheme. Names get a safe line, bare numbers a plain one.
static func tidy_url(text: String) -> String:
	text = text.strip_edges().trim_suffix("/")
	if text == "" or text.begins_with("ws://") or text.begins_with("wss://"):
		return text
	if text.begins_with("https://"):
		return "wss://" + text.trim_prefix("https://")
	if text.begins_with("http://"):
		return "ws://" + text.trim_prefix("http://")
	var local: bool = text.get_slice(":", 0).is_valid_ip_address() or text.begins_with("localhost")
	return ("ws://" if local else "wss://") + text


func host_online() -> void:
	_call(relay_url(), "", 80.0)


func join_online(code: String) -> void:
	_call(relay_url(), code, 80.0)


func host_nearby() -> bool:
	leave()
	_lan = LanRelay.new()
	if not _lan.open(int(DB.net["lan_port"])):
		_lan.free()
		_lan = null
		return false
	add_child(_lan)
	addresses = LanRelay.addresses()
	_call("ws://127.0.0.1:%d" % _lan.port, "", 6.0, true)
	return true


func join_nearby(address: String) -> void:
	address = address.strip_edges()
	if not ":" in address:
		address += ":%d" % int(DB.net["lan_port"])
	_call("ws://" + address, "-", 12.0)


func _call(url: String, code: String, patience: float, keep: bool = false) -> void:
	if not keep:
		leave()
	state = State.CONNECTING
	_link = NetLink.new()
	_link.patience = patience
	_link.joined.connect(_on_joined)
	_link.peer_joined.connect(_on_peer_joined)
	_link.peer_left.connect(_on_peer_left)
	_link.received.connect(_on_received)
	_link.closed.connect(_on_closed)
	add_child(_link)
	_link.open(url, code)
	changed.emit()


func leave() -> void:
	if _link != null:
		_link.hang_up()
		_link.queue_free()
		_link = null
	if _lan != null:
		_lan.queue_free()
		remove_child(_lan)
		_lan = null
	if state == State.ALONE:
		return
	state = State.ALONE
	me = 0
	room = ""
	addresses.clear()
	members.clear()
	_known = ""
	changed.emit()
	if _shared() != null:
		_shared().alone()


func _on_closed(why: String) -> void:
	leave()
	Game.toast(why, Color("ff9d8a"))
	ended.emit(why)


func _on_joined(id: int, code: String, peers: Array) -> void:
	state = State.TOGETHER
	me = id
	room = code
	members = {me: _myself()}
	for peer: Variant in peers:
		if peer is float and int(peer) in range(1, HEROES + 1):
			members[int(peer)] = _stranger()
	_introduce(0)
	changed.emit()


func _on_peer_joined(id: int) -> void:
	if not id in range(1, HEROES + 1):
		return
	members[id] = _stranger()
	_introduce(id)
	Sound.play("quest")
	changed.emit()


func _on_peer_left(id: int) -> void:
	if not members.has(id) or id == me:
		return
	Game.toast(str(members[id]["name"]) + " has left the party", Color("ffd9a0"))
	members.erase(id)
	if _shared() != null:
		_shared().gone(id)
	changed.emit()


# --- Who is who -----------------------------------------------------------------------------------

func _stranger() -> Dictionary:
	return {"name": "Friend", "level": 1, "class": "novice", "look": {}, "gear": {}, "ready": false, "running": false}


func _myself() -> Dictionary:
	var gear: Dictionary = {}
	for slot: String in Game.hero.equipment:
		gear[slot] = str(Game.hero.equipment[slot]["id"])
	return {"name": Game.hero.name, "level": Game.hero.level, "class": Game.hero.class_id, "look": Game.hero.look.duplicate(), "gear": gear,
		"ready": bool((members.get(me, {}) as Dictionary).get("ready", false)), "running": _shared() != null}


func _introduce(target: int) -> void:
	members[me] = _myself()
	_known = JSON.stringify(members[me])
	send("who", [members[me]], target)


static func _is_on(value: Variant) -> bool:
	return value is bool and value


## Takes only what fits from what a friend says about themselves.
static func tidy(info: Dictionary) -> Dictionary:
	var clean: Dictionary = {"name": str(info.get("name", "")).strip_escapes().strip_edges().left(16), "level": 1, "class": "novice", "look": {}, "gear": {},
		"ready": _is_on(info.get("ready")), "running": _is_on(info.get("running"))}
	if clean["name"] == "":
		clean["name"] = "Friend"
	if info.get("level") is int:
		clean["level"] = clampi(info["level"], 1, DB.level_cap())
	if info.get("class") is String and DB.classes.has(info["class"]):
		clean["class"] = info["class"]
	if info.get("look") is Dictionary:
		for part: String in ["skin", "hair", "hair_color"]:
			var value: Variant = info["look"].get(part, 0)
			clean["look"][part] = clampi(int(value), 0, 99) if value is int or value is float and is_finite(value) else 0
	if info.get("gear") is Dictionary:
		for slot: String in CharacterData.EQUIP_SLOTS:
			var id: Variant = info["gear"].get(slot)
			if id is String and DB.items.has(id) and DB.item(id).get("tab", "") == "equip":
				clean["gear"][slot] = id
	return clean


func set_ready(on: bool) -> void:
	if together():
		members[me]["ready"] = on
		_introduce(0)
		changed.emit()


## Tells the others about new levels, clothes and so on, soon after they change.
func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or not together() or Game.hero == null:
		return
	_check = 0.6
	if JSON.stringify(_myself()) != _known:
		_introduce(0)
		changed.emit()


# --- Messages -------------------------------------------------------------------------------------

func send(kind: String, parts: Array = [], target: int = 0) -> void:
	if _link != null and state == State.TOGETHER and members.size() > 1:
		_link.send(target, [kind] + parts)


static func fits(message: Array) -> bool:
	if message.is_empty() or not message[0] is String or not SHAPES.has(message[0]):
		return false
	var shape: Array = SHAPES[message[0]]
	if message.size() != shape.size() + 1:
		return false
	for i: int in shape.size():
		var part: Variant = message[i + 1]
		if typeof(part) != shape[i]:
			return false
		if part is float and not is_finite(part) or part is Vector2 and not part.is_finite() or part is Rect2 and not part.is_finite():
			return false
	return true


func _on_received(from: int, message: Array) -> void:
	if not members.has(from) or from == me or not fits(message) or (message[0] in FROM_HOST and from != HOST):
		return
	match str(message[0]):
		"who":
			var first: bool = members[from]["name"] == "Friend"
			var was_ready: bool = members[from]["ready"]
			members[from] = tidy(message[1])
			if first:
				Game.toast("%s is in the party" % members[from]["name"], Color("c9f0a8"))
			elif members[from]["ready"] and not was_ready:
				Game.toast("%s is ready" % members[from]["name"], Color("c9f0a8"))
			if _shared() != null:
				_shared().dress(from)
			changed.emit()
		"start":
			_begin(message[1], message[2], message[3], message[4])
		_:
			if _shared() != null:
				_shared().hear(from, message)


func _shared() -> SharedRun:
	return Game.world.shared if Game.world != null else null


# --- Going into the wood together --------------------------------------------------------------------

## Friends who are ready and strong enough for a part of the wood.
func coming(step: Dictionary) -> Array:
	return friends().filter(func(id: int) -> bool:
		return members[id]["ready"] and not members[id]["running"] and int(members[id]["level"]) >= int(step["level"]))


func start(step_id: String, depth: int) -> void:
	var step: Dictionary = DungeonRun.steps().filter(func(s: Dictionary) -> bool: return s["id"] == step_id)[0]
	var ids: Array = [me] + coming(step)
	var run_seed: int = randi()
	send("start", [step_id, depth, run_seed, ids])
	_begin(step_id, depth, run_seed, ids)


func _begin(step_id: String, depth: int, run_seed: int, ids: Array) -> void:
	if not me in ids or Game.world == null or not DungeonRun.steps().any(func(s: Dictionary) -> bool: return s["id"] == step_id):
		return
	members[me]["ready"] = false
	if Game.player.dead or Game.world.run != null:
		send("left")
		return
	var run: DungeonRun = DungeonRun.create(step_id, Game.hero.level, clampi(depth, 1, 9999), run_seed, clampi(ids.size(), 1, HEROES), true)
	run_starting.emit()
	Game.world.enter_dungeon(run, ids.filter(func(id: Variant) -> bool: return id is int and id != me and members.has(id)))
