class_name LanRelay
extends Node
## The relay from server/relay, inside the game of the hero who hosts, for friends on the same network.
## It has a single room without a code, and ends with the game that carries it.

const HEROES: int = 4
const SILENCE: float = 60.0
const MAX_WAITING: int = 8

var port: int = 0
var _server: TCPServer = TCPServer.new()
var _guests: Array[Dictionary] = []  # {socket, id, heard, bye}
var _version: String = ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(at: int) -> bool:
	if _server.listen(at) != OK:
		return false
	port = _server.get_local_port()
	return true


func _exit_tree() -> void:
	for guest: Dictionary in _guests:
		guest["socket"].close()
	_server.stop()


## Addresses of this machine that friends on the same network can use.
static func addresses() -> Array[String]:
	var found: Array[String] = []
	for address: String in IP.get_local_addresses():
		var parts: PackedStringArray = address.split(".")
		if parts.size() == 4 and (parts[0] == "10" or address.begins_with("192.168.") or (parts[0] == "172" and int(parts[1]) in range(16, 32))):
			found.append(address)
	found.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return found


func _process(delta: float) -> void:
	while _server.is_connection_available():
		var line: StreamPeerTCP = _server.take_connection()
		if _guests.size() >= HEROES + MAX_WAITING:
			line.disconnect_from_host()
			continue
		line.set_no_delay(true)
		var socket: WebSocketPeer = WebSocketPeer.new()
		socket.inbound_buffer_size = 1 << 18
		socket.outbound_buffer_size = 1 << 18
		socket.accept_stream(line)
		_guests.append({"socket": socket, "id": 0, "heard": 0.0, "bye": INF})
	for guest: Dictionary in _guests.duplicate():
		var socket: WebSocketPeer = guest["socket"]
		socket.poll()
		guest["heard"] = float(guest["heard"]) + delta
		while socket.get_ready_state() == WebSocketPeer.STATE_OPEN and socket.get_available_packet_count() > 0:
			var frame: PackedByteArray = socket.get_packet()
			guest["heard"] = 0.0
			if socket.was_string_packet():
				_control(guest, frame.get_string_from_utf8())
			elif int(guest["id"]) > 0 and frame.size() > 1:
				_pass(guest, frame)
		guest["bye"] = float(guest["bye"]) - delta
		if float(guest["bye"]) <= 0.0:
			guest["bye"] = INF
			socket.close()
		if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or float(guest["heard"]) > SILENCE:
			_leave(guest)


func _control(guest: Dictionary, text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary or int(guest["id"]) > 0 or guest["bye"] != INF:
		return
	var taken: Array = _guests.map(func(g: Dictionary) -> int: return g["id"]).filter(func(id: int) -> bool: return id > 0)
	match str(message.get("t", "")):
		"create":
			if taken.is_empty():
				_version = str(message.get("v", ""))
				guest["id"] = 1
				_tell(guest, {"t": "room", "room": "", "id": 1, "peers": [], "lead": 1})
		"join":
			if not 1 in taken:
				_refuse(guest, "There is no party here")
			elif str(message.get("v", "")) != _version:
				_refuse(guest, "The party plays version %s, you have %s" % [_version, str(message.get("v", "")).left(20)])
			elif taken.size() >= HEROES:
				_refuse(guest, "The party is full")
			else:
				var id: int = 2
				while id in taken:
					id += 1
				guest["id"] = id
				_tell(guest, {"t": "room", "room": "", "id": id, "peers": taken, "lead": 1})
				for other: Dictionary in _guests:
					if int(other["id"]) in taken:
						_tell(other, {"t": "peer", "id": id})


func _pass(guest: Dictionary, frame: PackedByteArray) -> void:
	var target: int = frame[0]
	frame[0] = int(guest["id"])
	for other: Dictionary in _guests:
		if other != guest and int(other["id"]) > 0 and target in [0, int(other["id"])]:
			(other["socket"] as WebSocketPeer).send(frame, WebSocketPeer.WRITE_MODE_BINARY)


func _leave(guest: Dictionary) -> void:
	_guests.erase(guest)
	guest["socket"].close()
	if int(guest["id"]) > 0:
		for other: Dictionary in _guests:
			if int(other["id"]) > 0:
				_tell(other, {"t": "gone", "id": guest["id"]} if int(guest["id"]) != 1 else {"t": "closed"})


func _refuse(guest: Dictionary, why: String) -> void:
	# Godot loses a message that arrives together with the end of the connection, so the end comes a moment later.
	_tell(guest, {"t": "error", "why": why})
	guest["bye"] = 0.4


func _tell(guest: Dictionary, message: Dictionary) -> void:
	(guest["socket"] as WebSocketPeer).send_text(JSON.stringify(message))
