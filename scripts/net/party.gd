extends Node
## Friends playing together: who is in the party, and the messages between their games. What they do together on a
## map is looked after by SharedMap, and in a dungeon by SharedRun.

signal changed
signal ended(why: String)
## Asks the interface to close whatever is open, because a run begins.
signal run_starting
## A friend and this hero both want to trade.
signal trade_began

enum State { ALONE, CONNECTING, TOGETHER }

const HEROES: int = 4
## What heroes can call out: the words, and the face that goes with them.
const CALLS: Array = [["Hello!", "happy"], ["Follow me!", "fierce"], ["Wait for me!", "worried"], ["Help!", "hurt"],
	["Thank you!", "happy"], ["Well done!", "happy"], ["Let's go!", "fierce"], ["Sorry!", "hurt"]]
## Every message and the types of its parts. Whatever does not fit is dropped.
const SHAPES: Dictionary = {
	"who": [TYPE_DICTIONARY], "ready": [TYPE_BOOL], "start": [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY],
	"here": [TYPE_INT, TYPE_BOOL, TYPE_INT, TYPE_BOOL], "all": [TYPE_INT, TYPE_INT, TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY],
	"spawn": [TYPE_INT, TYPE_STRING, TYPE_VECTOR2, TYPE_BOOL, TYPE_INT],
	"snap": [TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_PACKED_BYTE_ARRAY, TYPE_ARRAY], "die": [TYPE_INT],
	"hit": [TYPE_INT, TYPE_FLOAT, TYPE_INT], "afflict": [TYPE_INT, TYPE_STRING, TYPE_FLOAT], "push": [TYPE_INT, TYPE_FLOAT],
	"daze": [TYPE_INT, TYPE_FLOAT, TYPE_INT],
	"shot": [TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT, TYPE_FLOAT],
	"hazard": [TYPE_INT, TYPE_STRING, TYPE_RECT2, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT],
	"task": [TYPE_INT, TYPE_STRING, TYPE_PACKED_INT32_ARRAY, TYPE_FLOAT],
	"move": [TYPE_INT, TYPE_PACKED_FLOAT32_ARRAY], "swing": [TYPE_STRING, TYPE_FLOAT],
	"look": [TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_VECTOR2, TYPE_INT], "fly": [TYPE_STRING, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT],
	"pillar": [TYPE_VECTOR2], "heal": [TYPE_FLOAT, TYPE_RECT2], "boon": [TYPE_STRING, TYPE_INT, TYPE_RECT2], "onward": [], "countdown": [TYPE_FLOAT], "area": [TYPE_INT],
	"rise": [], "risen": [TYPE_INT, TYPE_INT], "over": [], "left": [],
	"help": [], "call": [TYPE_INT], "trade": [TYPE_STRING, TYPE_ARRAY], "ping": [TYPE_INT], "pong": [TYPE_INT],
	"rtc": [TYPE_INT, TYPE_STRING, TYPE_ARRAY], "late": [TYPE_INT, TYPE_INT, TYPE_ARRAY],
}

var state: State = State.ALONE
var me: int = 0
## Chooses the way in the Shifting Wood. The next one leads when they leave.
var leader: int = 0
var room: String = ""
var last_room: String = ""  # to come back after a lost connection
## Addresses to tell friends when this game hosts on the local network.
var addresses: Array[String] = []
## Number -> {name, level, class, look, gear, map, ready, running}. Includes this game's own hero.
var members: Dictionary = {}
## Number -> which map a friend is on, as SharedMap.place.
var places: Dictionary = {}
## Number -> milliseconds there and back, over whichever line is in use.
var delays: Dictionary = {}
## The trade that is going on, friends who asked for one, and the friend this hero asked.
var trade: Trade = null
var invited: Dictionary = {}
var _wanted: int = 0
var _direct: DirectLinks = null
var _ping: float = 0.0
var _link: NetLink = null
var _lan: LanRelay = null
var _known: String = ""
var _check: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func together() -> bool:
	return state == State.TOGETHER


func leads() -> bool:
	return me == leader


## True if the party runs through this very game, on the local network.
func carries() -> bool:
	return _lan != null


func friends() -> Array:
	return members.keys().filter(func(id: int) -> bool: return id != me)


## Where a friend is, in words.
func where(id: int) -> String:
	var map: String = str((members.get(id, {}) as Dictionary).get("map", ""))
	return "the Shifting Wood" if map == "wood" else str(DB.maps[map]["name"]) if DB.maps.has(map) else "on the way"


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
	_link.led_by.connect(_on_led_by)
	_link.received.connect(_on_received)
	_link.closed.connect(_on_closed)
	add_child(_link)
	_link.open(url, code)
	changed.emit()


func leave() -> void:
	if _direct != null:
		remove_child(_direct)  # says goodbye
		_direct.queue_free()
		_direct = null
	delays.clear()
	invited.clear()
	_wanted = 0
	if trade != null:
		trade.lost()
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
	leader = 0
	members.clear()
	places.clear()
	_known = ""
	if Game.world != null:
		Game.world.party_over()
	changed.emit()


func _on_closed(why: String) -> void:
	leave()
	Game.toast(why, Color("ff9d8a"))
	ended.emit(why)


func _on_joined(id: int, code: String, peers: Array, led: int) -> void:
	state = State.TOGETHER
	me = id
	leader = led
	room = code
	last_room = code
	members = {me: _myself()}
	for peer: Variant in peers:
		if peer is float and int(peer) in range(1, HEROES + 1):
			members[int(peer)] = _stranger()
	if room != "" and DirectLinks.possible():
		_direct = DirectLinks.new()
		_direct.me = me
		_direct.relay = func(kind: String, parts: Array, target: int) -> void:
			if _link != null:
				_link.send(target, [kind] + parts)
		_direct.received.connect(_on_received)
		_direct.changed.connect(changed.emit)
		add_child(_direct)
	_introduce(0)
	if Game.world != null:
		Game.world.party_begins()
	changed.emit()


func _on_peer_joined(id: int) -> void:
	if not id in range(1, HEROES + 1):
		return
	members[id] = _stranger()
	_introduce(id)
	if _shared() != null:
		_shared()._announce(id)
	Sound.play("quest")
	changed.emit()


func _on_peer_left(id: int) -> void:
	if not members.has(id) or id == me:
		return
	Game.toast(str(members[id]["name"]) + " has left the party", Color("ffd9a0"))
	if trade != null and trade.friend == id:
		trade.lost()
	invited.erase(id)
	members.erase(id)
	places.erase(id)
	delays.erase(id)
	if _direct != null:
		_direct.forget(id)
	if _shared() != null:
		_shared().gone(id)
	changed.emit()


func _on_led_by(id: int) -> void:
	leader = id
	if members.has(id):
		Game.toast("You lead the party now" if id == me else "%s leads the party now" % members[id]["name"], Color("ffe07a"))
	changed.emit()


# --- Who is who -----------------------------------------------------------------------------------

func _stranger() -> Dictionary:
	return {"name": "Friend", "level": 1, "class": "novice", "title": "", "look": {}, "gear": {}, "costume": {}, "map": "", "ready": false, "running": false, "direct": false, "test": false}


func _myself() -> Dictionary:
	var gear: Dictionary = {}
	for slot: String in Game.hero.equipment:
		gear[slot] = str(Game.hero.equipment[slot]["id"])
	return {"name": Game.hero.name, "level": Game.hero.level, "class": Game.hero.class_id, "title": str(Game.hero.flags.get("title", "")), "look": Game.hero.look.duplicate(), "gear": gear, "costume": Game.hero.costume.duplicate(),
		"map": "wood" if Game.world != null and Game.world.run != null else str(Game.world.map.def["id"]) if Game.world != null and Game.world.map != null else Game.hero.map_id,
		"ready": bool((members.get(me, {}) as Dictionary).get("ready", false)), "running": Game.world != null and Game.world.run != null,
		"direct": wants_direct(), "test": TestBench.active(Game.hero)}


func _introduce(target: int) -> void:
	members[me] = _myself()
	_known = JSON.stringify(members[me])
	send("who", [members[me]], target)


static func _is_on(value: Variant) -> bool:
	return value is bool and value


## Takes only what fits from what a friend says about themselves.
static func tidy(info: Dictionary) -> Dictionary:
	var clean: Dictionary = {"name": str(info.get("name", "")).strip_escapes().strip_edges().left(16), "level": 1, "class": "novice", "title": "", "look": {}, "gear": {}, "costume": Costumes.tidy(info.get("costume")), "map": "",
		"ready": _is_on(info.get("ready")), "running": _is_on(info.get("running")), "direct": _is_on(info.get("direct")), "test": _is_on(info.get("test"))}
	if clean["name"] == "":
		clean["name"] = "Friend"
	if info.get("level") is int:
		clean["level"] = clampi(info["level"], 1, DB.level_cap())
	if info.get("class") is String and DB.classes.has(info["class"]):
		clean["class"] = info["class"]
	if Deeds.title_of(info.get("title")) != "":
		clean["title"] = info["title"]
	if info.get("map") is String and (info["map"] == "wood" or DB.maps.has(info["map"])):
		clean["map"] = info["map"]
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


## A direct line shows friends each other's internet address, so both have to want it.
func wants_direct() -> bool:
	return _direct != null and Settings.get_value("direct")


func is_direct(id: int) -> bool:
	return _direct != null and _direct.is_open(id)


func _choose_lines() -> void:
	if _direct != null:
		_direct.want(friends().filter(func(id: int) -> bool: return wants_direct() and members[id]["direct"]))


func set_ready(on: bool) -> void:
	if together():
		members[me]["ready"] = on and not TestBench.active(Game.hero)
		_introduce(0)
		changed.emit()


## Tells the others about new levels, clothes and so on, soon after they change.
func _process(delta: float) -> void:
	if trade != null:
		trade.tick(delta)
	_ping -= delta
	if _ping <= 0.0 and together():
		_ping = 4.0
		_choose_lines()
		send("ping", [Time.get_ticks_msec()])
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
		var message: Array = [kind] + parts
		if _direct == null:
			_link.send(target, message)
			return
		var lossy: bool = kind == "move" or kind == "snap" and not parts[2]
		var ids: Array = friends() if target == 0 else [target]
		var rest: Array = ids.filter(func(id: int) -> bool: return not _direct.send(id, message, lossy))
		if target == 0 and rest.size() == ids.size():
			_link.send(0, message)
			return
		for id: int in rest:
			_link.send(id, message)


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
	if not members.has(from) or from == me or not fits(message) or message[0] == "start" and from != leader:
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
			_choose_lines()
			if _shared() != null:
				_shared().dress(from)
			changed.emit()
		"here":
			places[from] = message[1]
			if _shared() != null:
				_shared().hear(from, message)
		"rtc":
			if _direct != null:
				_direct.hear(from, message[1], message[2], message[3])
		"late":
			if _direct != null and fits(message[3]) and not message[3][0] in ["rtc", "late"]:
				_direct.hear_late(from, message[1], message[2], message[3])
		"ping":
			send("pong", [message[1]], from)
		"pong":
			delays[from] = clampi(Time.get_ticks_msec() - message[1], 0, 9999)
		"call":
			_hear_call(from, message[1])
		"trade":
			_hear_trade(from, message[1], message[2])
		"start":
			_begin(from, message[1], message[2], message[3], message[4])
		_:
			if _shared() != null:
				_shared().hear(from, message)


## The other games see a gesture by themselves, because they are told the hero's pose.
func gesture(id: String) -> void:
	if Game.player != null:
		Game.player.gesture(id)


## Says one of the ready-made lines.
func call_out(which: int) -> void:
	send("call", [which])
	if Game.player != null:
		Game.player.doll.face.express(CALLS[which][1], 2.0)
		Game.world.bubble(Game.player, CALLS[which][0])


func _hear_call(from: int, which: int) -> void:
	if which < 0 or which >= CALLS.size() or _shared() == null:
		return
	var friend: Ally = _shared().ally(from)
	if friend == null:
		Game.toast("%s: %s" % [members[from]["name"], CALLS[which][0]], Color("bfe9ff"))
		return
	friend.doll.face.express(CALLS[which][1], 2.0)
	Game.world.bubble(friend, CALLS[which][0])


func _shared() -> SharedMap:
	return Game.world.shared if Game.world != null else null


# --- Trading -----------------------------------------------------------------------------------------

## Asks a friend, or says yes to one who asked.
func ask_to_trade(id: int) -> void:
	if trade != null or not id in friends():
		return
	if invited.has(id):
		send("trade", ["open", []], id)
		_open_trade(id)
		return
	_wanted = id
	send("trade", ["ask", [Storage.group_for(Game.hero)]], id)
	Game.toast("%s has been asked" % members[id]["name"], Color("c9f0a8"))


func _open_trade(id: int) -> void:
	invited.erase(id)
	_wanted = 0
	trade = Trade.new(id)
	trade_began.emit()
	changed.emit()


func _hear_trade(from: int, what: String, parts: Array) -> void:
	match what:
		"ask":
			if parts != [Storage.group_for(Game.hero)]:
				send("trade", ["no", []], from)
			elif _wanted == from and trade == null and me < from:
				ask_back(from)
			else:
				invited[from] = true
				Game.toast("%s wants to trade  ·  answer in %s" % [members[from]["name"], "Play with friends"], Color("ffe07a"))
				Sound.play("quest")
				changed.emit()
		"no":
			if _wanted == from:
				_wanted = 0
				Game.toast("Only heroes of the same difficulty can trade", Color("ff9d8a"))
		"open":
			if _wanted == from and trade == null:
				_open_trade(from)
			else:
				send("trade", ["close", []], from)
		_:
			if trade != null and trade.friend == from:
				trade.hear(what, parts)


## Both asked at the same time.
func ask_back(id: int) -> void:
	send("trade", ["open", []], id)
	_open_trade(id)


# --- Going into the wood together --------------------------------------------------------------------

## Friends who are ready and strong enough for a part of the wood. Test heroes stay outside.
func coming(step: Dictionary) -> Array:
	return friends().filter(func(id: int) -> bool:
		return members[id]["ready"] and not members[id]["test"] and not members[id]["running"] and int(members[id]["level"]) >= int(step["level"]))


func start(step_id: String, depth: int) -> void:
	if TestBench.active(Game.hero):
		Game.toast(TestBench.NO_WOOD, Color("ffd9a0"))
		return
	var step: Dictionary = DungeonRun.steps().filter(func(s: Dictionary) -> bool: return s["id"] == step_id)[0]
	var ids: Array = [me] + coming(step)
	var run_seed: int = randi()
	send("start", [step_id, depth, run_seed, ids])
	_begin(me, step_id, depth, run_seed, ids)


func _begin(starter: int, step_id: String, depth: int, run_seed: int, ids: Array) -> void:
	if not me in ids or Game.world == null or not DungeonRun.steps().any(func(s: Dictionary) -> bool: return s["id"] == step_id):
		return
	members[me]["ready"] = false
	if Game.player.dead or Game.world.run != null or TestBench.active(Game.hero):
		send("left")
		return
	var run: DungeonRun = DungeonRun.create(step_id, Game.hero.level, clampi(depth, 1, 9999), run_seed, clampi(ids.size(), 1, HEROES), true)
	run_starting.emit()
	Game.world.enter_dungeon(run, ids.filter(func(id: Variant) -> bool: return id is int and id != me and members.has(id)), starter)
