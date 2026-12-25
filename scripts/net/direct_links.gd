class_name DirectLinks
extends Node
## Lines straight to friends (WebRTC), next to the relay. Friends still meet with a room code: the relay carries the
## few messages that two games need to find each other, and everything again when a direct line does not work.
## Each pair of games switches by itself. No message is lost or doubled by a switch: they are numbered, the other side
## says how far it has read, and what it has not read goes out again over the relay.

signal received(from: int, message: Array)
signal changed

enum Step { NONE, CALLING, OPEN }

const PATIENCE: float = 12.0  # to find a way
const SILENCE: float = 1.5  # shorter than SharedMap.SILENCE, so nobody loses a map over a broken line
const BEAT: float = 0.3
const PAUSE: float = 15.0  # before another try
const TRIES: int = 4
const MAX_SDP: int = 16000
const MAX_WAITING: int = 4000

## Sends over the relay: func(kind: String, parts: Array, target: int).
var relay: Callable
var me: int = 0
var _friends: Dictionary = {}  # number -> Friend


class Friend:
	var step: Step = Step.NONE
	var session: int = 0
	var line: WebRTCPeerConnection = null
	var sure: WebRTCDataChannel = null
	var fast: WebRTCDataChannel = null  # may lose messages, never holds up the next
	var time: float = 0.0
	var silent: float = 0.0
	var beat: float = 0.0
	var pause: float = 0.0
	var tries: int = 0
	var sent: int = 0
	var unread: Array = []  # [number, message] that they have not confirmed
	var heard: int = 0
	var last: Array = [0, 0]  # the session before this one, and how far it was read
	var cleared: bool = false  # everything they sent over the relay before the switch has arrived
	var held: Array = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Browsers bring it along. Elsewhere it needs addons/webrtc_native.
static func possible() -> bool:
	return OS.has_feature("web") or ClassDB.class_exists("WebRTCLibPeerConnection")


func is_open(id: int) -> bool:
	return _friends.has(id) and _friends[id].step == Step.OPEN


## Says which friends want direct lines. The one with the lower number calls.
func want(ids: Array) -> void:
	for id: int in _friends.keys():
		if not id in ids:
			forget(id)
	for id: int in ids:
		if not _friends.has(id):
			_friends[id] = Friend.new()


func forget(id: int) -> void:
	if _friends.has(id):
		_close(_friends[id])
		_friends.erase(id)
		changed.emit()


func _exit_tree() -> void:
	for friend: Friend in _friends.values():
		_close(friend)


# --- Finding each other -------------------------------------------------------------------------------

func _open(id: int, session: int) -> bool:
	var friend: Friend = _friends[id]
	_drop(id)
	friend.last = [friend.session, friend.heard]
	friend.session = session
	friend.time = 0.0
	friend.silent = 0.0
	friend.sent = 0
	friend.heard = 0
	friend.unread.clear()
	friend.held.clear()
	friend.cleared = false
	friend.line = WebRTCPeerConnection.new()
	var servers: Array = (DB.net.get("stun", []) as Array).map(func(url: String) -> Dictionary: return {"urls": [url]})
	if friend.line.initialize({"iceServers": servers}) != OK:
		friend.line = null
		friend.tries = TRIES
		return false
	friend.sure = friend.line.create_data_channel("sure", {"negotiated": true, "id": 1})
	friend.fast = friend.line.create_data_channel("fast", {"negotiated": true, "id": 2, "ordered": true, "maxRetransmits": 0})
	if friend.sure == null or friend.fast == null:
		_close(friend)
		return false
	friend.step = Step.CALLING
	friend.line.session_description_created.connect(func(type: String, sdp: String) -> void:
		if friend.session == session and friend.line != null:
			relay.call("rtc", [session, type, [sdp]], id)
			friend.line.set_local_description(type, sdp))
	friend.line.ice_candidate_created.connect(func(media: String, index: int, text: String) -> void:
		if friend.session == session:
			relay.call("rtc", [session, "way", [media, index, text]], id))
	return true


func _close(friend: Friend) -> void:
	if friend.line != null:
		friend.line.close()
	friend.line = null
	friend.sure = null
	friend.fast = null
	friend.step = Step.NONE


## A message about the line itself, which came over the relay.
func hear(from: int, session: int, what: String, parts: Array) -> void:
	if not _friends.has(from):
		return
	var friend: Friend = _friends[from]
	if what == "offer":
		if from < me and session > friend.session and _is_text(parts, 0) and _open(from, session):
			friend.line.set_remote_description("offer", parts[0])  # the answer follows by itself
		return
	if session != friend.session:
		return
	match what:
		"answer":
			if from > me and friend.step == Step.CALLING and _is_text(parts, 0):
				friend.line.set_remote_description("answer", parts[0])
		"way":
			if friend.line != null and parts.size() == 3 and parts[0] is String and parts[1] is int and _is_text(parts, 2):
				friend.line.add_ice_candidate(parts[0], parts[1], parts[2])
		"go":
			friend.cleared = true
			var held: Array = friend.held
			friend.held = []
			for entry: Array in held:
				_take(from, friend, entry[0], entry[1])
		"off":
			_drop(from)


static func _is_text(parts: Array, at: int) -> bool:
	return parts.size() > at and parts[at] is String and parts[at].length() < MAX_SDP


# --- Messages ----------------------------------------------------------------------------------------------

## False if it has to go over the relay. `lossy` is for what the next message replaces anyway.
func send(id: int, message: Array, lossy: bool) -> bool:
	if not is_open(id):
		return false
	var friend: Friend = _friends[id]
	if lossy:
		return friend.fast.get_ready_state() == WebRTCDataChannel.STATE_OPEN and friend.fast.put_packet(var_to_bytes(message)) == OK
	friend.sent += 1
	friend.unread.append([friend.sent, message])
	if friend.sure.get_ready_state() != WebRTCDataChannel.STATE_OPEN or friend.sure.put_packet(var_to_bytes([friend.sent, message])) != OK or friend.unread.size() > MAX_WAITING:
		_drop(id)  # sends this one again as well
	return true


## Something that was on its way when a direct line broke.
func hear_late(from: int, session: int, number: int, message: Array) -> void:
	if not _friends.has(from):
		return
	var friend: Friend = _friends[from]
	if friend.session == session:
		_drop(from)
		_read(from, friend, number, message)
	elif friend.last[0] == session and number > friend.last[1]:
		friend.last[1] = number
		received.emit(from, message)


func _take(from: int, friend: Friend, number: int, message: Array) -> void:
	if friend.cleared:
		_read(from, friend, number, message)
	elif friend.held.size() < MAX_WAITING:
		friend.held.append([number, message])


func _read(from: int, friend: Friend, number: int, message: Array) -> void:
	if number > friend.heard:
		friend.heard = number
		received.emit(from, message)


## Back to the relay, with everything they may not have read.
func _drop(id: int) -> void:
	var friend: Friend = _friends[id]
	if friend.step == Step.NONE:
		return
	var was_open: bool = friend.step == Step.OPEN
	_close(friend)
	friend.held.clear()
	friend.pause = PAUSE
	relay.call("rtc", [friend.session, "off", []], id)
	for entry: Array in friend.unread:
		relay.call("late", [friend.session, entry[0], entry[1]], id)
	friend.unread.clear()
	if was_open:
		changed.emit()


# --- Every frame -----------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	for id: int in _friends.keys():
		if _friends.has(id):
			_tick(id, _friends[id], delta)


func _tick(id: int, friend: Friend, delta: float) -> void:
	if friend.step == Step.NONE:
		friend.pause -= delta
		if me < id and friend.pause <= 0.0 and friend.tries < TRIES:
			friend.tries += 1
			friend.pause = PAUSE
			if _open(id, friend.session + 1):
				friend.line.create_offer()
		return
	friend.line.poll()
	friend.time += delta
	if friend.step == Step.CALLING:
		if friend.sure.get_ready_state() == WebRTCDataChannel.STATE_OPEN and friend.fast.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
			friend.step = Step.OPEN
			relay.call("rtc", [friend.session, "go", []], id)  # the last thing this way, so nothing overtakes it
			changed.emit()
		elif friend.time > PATIENCE:
			_drop(id)
		return
	if friend.time > 60.0:
		friend.tries = 0
	friend.silent += minf(delta, 0.25)  # a hiccup of this game says nothing about theirs
	var line: WebRTCPeerConnection = friend.line
	while friend.line == line and friend.sure.get_available_packet_count() > 0:
		var packet: Variant = bytes_to_var(friend.sure.get_packet())
		friend.silent = 0.0
		if packet is Array and packet.size() == 2 and packet[0] is int and packet[1] is Array:
			_take(id, friend, packet[0], packet[1])
	while friend.line == line and friend.fast.get_available_packet_count() > 0:
		var packet: Variant = bytes_to_var(friend.fast.get_packet())
		friend.silent = 0.0
		if packet is int:
			while not friend.unread.is_empty() and friend.unread[0][0] <= packet:
				friend.unread.pop_front()
		elif packet is Array and friend.cleared:
			received.emit(id, packet)
	if friend.line != line:
		return
	friend.beat -= delta
	if friend.beat <= 0.0:
		friend.beat = BEAT
		friend.fast.put_packet(var_to_bytes(friend.heard))
	if friend.silent > SILENCE or friend.sure.get_ready_state() != WebRTCDataChannel.STATE_OPEN \
			or line.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]:
		_drop(id)
