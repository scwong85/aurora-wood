class_name NetLink
extends Node
## One line to a relay: our own server for friends far away, or the LanRelay inside a friend's game. Both speak the
## same language, see docs/coop.md. Text frames manage the room, binary frames carry the game.

signal joined(id: int, room: String, peers: Array, leader: int)
signal peer_joined(id: int)
signal peer_left(id: int)
signal led_by(id: int)
signal received(from: int, message: Array)
signal closed(why: String)

const PING: float = 15.0
const RETRY: float = 3.0
const ANSWER: float = 12.0

## A free server that sleeps needs up to a minute to wake.
var patience: float = 80.0
var waited: float = 0.0
var _socket: WebSocketPeer = null
var _url: String = ""
var _hello: Dictionary = {}
var _greeted: bool = false
var _in_room: bool = false
var _try: float = 0.0
var _ping: float = 0.0
var _over: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## `room` is empty for the hero who opens the party.
func open(url: String, room: String) -> void:
	_url = url
	_hello = {"t": "create" if room == "" else "join", "room": room, "v": version()}
	_connect()


## Everybody in a party needs the same game, since each one builds the maps for themselves.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _connect() -> void:
	_try = 0.0
	_greeted = false
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = 1 << 20
	_socket.outbound_buffer_size = 1 << 18
	_socket.connect_to_url(_url)


## `target` 0 is everybody else.
func send(target: int, message: Array) -> void:
	if not _in_room or _over or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var frame: PackedByteArray = [target]
	frame.append_array(var_to_bytes(message))
	_socket.send(frame, WebSocketPeer.WRITE_MODE_BINARY)


func hang_up() -> void:
	_over = true
	if _socket != null:
		_socket.close()


func _process(delta: float) -> void:
	if _over or _socket == null:
		return
	_socket.poll()
	var now: WebSocketPeer.State = _socket.get_ready_state()
	if now == WebSocketPeer.STATE_OPEN:
		if not _greeted:
			_greeted = true
			_socket.send_text(JSON.stringify(_hello))
		_ping += delta
		if _ping > PING:
			_ping = 0.0
			_socket.send_text("{\"t\":\"ping\"}")
	# Also while it closes: the last words say why.
	while not _over and _socket.get_available_packet_count() > 0:
		_read(_socket.get_packet(), _socket.was_string_packet())
	if now == WebSocketPeer.STATE_CLOSED and not _over:
		if _in_room:
			_end("The connection was lost")
		elif _try > RETRY:
			_connect()
	if _over or _in_room:
		return
	waited += delta
	_try += delta
	if waited > patience:
		_end("Nobody answers at this address")
	elif _try > ANSWER:
		_connect()


func _read(frame: PackedByteArray, is_text: bool) -> void:
	if is_text:
		_control(frame.get_string_from_utf8())
	elif frame.size() > 1:
		# Objects are never decoded, so a frame can hold nothing but plain values.
		var message: Variant = bytes_to_var(frame.slice(1))
		if message is Array:
			received.emit(frame[0], message)


func _control(text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary:
		return
	match str(message.get("t", "")):
		"room":
			_in_room = true
			joined.emit(int(message.get("id", 0)), str(message.get("room", "")).left(8), message.get("peers", []) if message.get("peers", []) is Array else [],
				int(message.get("lead", 1)))
		"peer":
			peer_joined.emit(int(message.get("id", 0)))
		"gone":
			peer_left.emit(int(message.get("id", 0)))
		"lead":
			led_by.emit(int(message.get("id", 0)))
		"closed":
			_end("The host has left the party")
		"error":
			_end(str(message.get("why", "")).left(120))


func _end(why: String) -> void:
	_over = true
	_socket.close()
	closed.emit(why)
