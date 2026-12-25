class_name PartyWindow
extends GameWindow
## Playing with friends: open a party, join one, and see who is ready.

const CODE_LENGTH: int = 6

var _code: String = ""
var _address: String = ""
var _server: String = ""
var _typing: String = "code"  # what the number keys fill in
var _note: String = ""
var _content: VBoxContainer = UiTheme.column(8)
var _wait: Label = null
var _speeds: Dictionary = {}  # friend -> Label


func _build() -> void:
	set_title("Play with friends")
	body.add_child(_content)
	_code = Party.last_room  # to come back after a lost connection
	Party.changed.connect(refresh)
	Party.ended.connect(func(why: String) -> void:
		_note = why
		refresh())


func refresh() -> void:
	_wait = null
	_speeds.clear()
	rebuild(_content, _fill)


func _process(_delta: float) -> void:
	for id: int in _speeds:
		_speeds[id].text = ("%d ms%s" % [Party.delays[id], ", direct" if Party.is_direct(id) else ""]) if Party.delays.has(id) else ""
	if _wait != null:
		var seconds: int = int(Party.waited())
		_wait.text = "Connecting..." if seconds < 4 else "Still connecting, %d s. A server that sleeps can need a minute to wake up." % seconds


func _fill() -> void:
	match Party.state:
		Party.State.ALONE: _fill_alone()
		Party.State.CONNECTING:
			_wait = UiTheme.wrapped("Connecting...", 560, 16)
			_content.add_child(_wait)
			_content.add_child(UiTheme.button("Stop", Party.leave))
		_: _fill_party()


func _fill_alone() -> void:
	_content.add_child(UiTheme.wrapped("Up to four heroes can share the whole world. Levels may differ: monsters are never weaker than you, and everybody finds their own loot.", 680, 15, UiTheme.INK_SOFT))
	if _note != "":
		_content.add_child(UiTheme.wrapped(_note, 680, 15, UiTheme.bad()))
	var columns: HBoxContainer = UiTheme.row(14)
	_content.add_child(columns)
	columns.add_child(_online())
	if not OS.has_feature("web"):
		columns.add_child(_nearby())
	columns.add_child(_keypad())


func _online() -> Control:
	var card: PanelContainer = UiTheme.card()
	var column: VBoxContainer = UiTheme.column(6)
	card.add_child(column)
	column.add_child(UiTheme.label("Over the internet", 18))
	if Party.relay_url() == "":
		column.add_child(UiTheme.wrapped("Enter the address of your server. docs/coop.md in the project shows how to get one for free.", 230, 14, UiTheme.INK_SOFT))
		column.add_child(_edit(_server, "server address", func(text: String) -> void: _server = text, 120))
		column.add_child(UiTheme.button("Use this server", func() -> void:
			_note = ""
			Settings.set_value("relay", _server.strip_edges())
			refresh()))
		return card
	column.add_child(UiTheme.button("Open a party", _host_online, 230))
	column.add_child(_edit(_code, "6-digit code", func(text: String) -> void: _code = text, CODE_LENGTH, "code"))
	column.add_child(UiTheme.button("Join with the code", _join_online, 230))
	if str(Settings.get_value("relay")) != "":
		column.add_child(UiTheme.button("Change server", func() -> void:
			_server = str(Settings.get_value("relay"))
			Settings.set_value("relay", "")
			refresh(), 230))
	return card


func _nearby() -> Control:
	var card: PanelContainer = UiTheme.card()
	var column: VBoxContainer = UiTheme.column(6)
	card.add_child(column)
	column.add_child(UiTheme.label("On the same Wi-Fi", 18))
	column.add_child(UiTheme.button("Open a party here", _host_nearby, 230))
	column.add_child(_edit(_address, "address, like 192.168.0.12", func(text: String) -> void: _address = text, 60, "address"))
	column.add_child(UiTheme.button("Join this address", _join_nearby, 230))
	return card


func _edit(text: String, hint: String, on_change: Callable, most: int, kind: String = "") -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.text = text
	edit.placeholder_text = hint
	edit.max_length = most
	edit.custom_minimum_size = Vector2(230, 40)
	edit.text_changed.connect(on_change)
	if kind != "":
		edit.name = kind
		edit.focus_entered.connect(func() -> void: _typing = kind)
	return edit


## Numbers to press, for controllers and touch screens.
func _keypad() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "<"]:
		grid.add_child(UiTheme.button(key, _press.bind(key), 48))
	return grid


func _press(key: String) -> void:
	Sound.play("click")
	var text: String = _code if _typing == "code" else _address
	text = text.left(-1) if key == "<" else text + key
	if _typing == "code":
		_code = text.replace(".", "").left(CODE_LENGTH)
	else:
		_address = text.left(60)
	var edit: LineEdit = _content.find_child(_typing, true, false) as LineEdit
	if edit != null:
		edit.text = _code if _typing == "code" else _address


func _host_online() -> void:
	_note = ""
	Party.host_online()


func _join_online() -> void:
	if _code.strip_edges().length() != CODE_LENGTH or not _code.strip_edges().is_valid_int():
		_note = "The code has six digits"
		refresh()
		return
	_note = ""
	Party.join_online(_code.strip_edges())


func _host_nearby() -> void:
	_note = ""
	if not Party.host_nearby():
		_note = "Another program uses this connection. Is the game running twice?"
		refresh()


func _join_nearby() -> void:
	if _address.strip_edges() == "":
		_note = "Type the address your friend sees"
		refresh()
		return
	_note = ""
	Party.join_nearby(_address)


func _fill_party() -> void:
	if Party.room != "":
		var line: HBoxContainer = UiTheme.row(10)
		line.add_child(UiTheme.label("Code  %s %s" % [Party.room.left(3), Party.room.substr(3)], 30))
		line.add_child(UiTheme.button("Copy", func() -> void:
			DisplayServer.clipboard_set(Party.room)
			Game.toast("Copied")))
		_content.add_child(line)
		_content.add_child(UiTheme.label("Friends type this code to join.", 15, UiTheme.INK_SOFT))
	elif Party.carries():
		_content.add_child(UiTheme.label("Friends on this Wi-Fi join", 15, UiTheme.INK_SOFT))
		_content.add_child(UiTheme.label("  or  ".join(Party.addresses) if not Party.addresses.is_empty() else "No network found", 24))
	for id: int in Party.members:
		var info: Dictionary = Party.members[id]
		var card: PanelContainer = UiTheme.card()
		var line: HBoxContainer = UiTheme.row(10)
		card.add_child(line)
		var text: Label = UiTheme.label("%s%s  ·  Lv %d %s" % [info["name"], " (you)" if id == Party.me else "", int(info["level"]), DB.classes[info["class"]]["name"]], 17)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(text)
		line.add_child(UiTheme.label(("test hero, leads" if id == Party.leader else "test hero") if info["test"] else "leads" if id == Party.leader else "ready" if info["ready"] else "", 15, UiTheme.good()))
		if id != Party.me:
			line.add_child(UiTheme.label(Party.where(id), 15, UiTheme.INK_SOFT))
			var speed: Label = UiTheme.label("", 14, UiTheme.INK_SOFT)
			_speeds[id] = speed
			line.add_child(speed)
			var swap: Button = UiTheme.button("Trade!" if Party.invited.has(id) else "Trade", Party.ask_to_trade.bind(id), 80)
			line.add_child(swap)
			line.add_child(travel_button(ui, id))
		_content.add_child(card)
	var ready: bool = Party.members[Party.me]["ready"]
	var barred: bool = TestBench.active(Game.hero)
	var about_wood: String = "For the Shifting Wood: when your friends are ready, choose a way." if Party.leads() \
		else "For the Shifting Wood: say that you are ready, and %s opens the gate." % Party.members.get(Party.leader, info_of_nobody())["name"]
	if barred:
		about_wood = TestBench.NO_WOOD + "." + (" For your friends to go, one of them has to open the party." if Party.leads() else "")
	elif Party.members.get(Party.leader, info_of_nobody())["test"]:
		about_wood = "A test hero leads, so the party cannot enter the Shifting Wood. Let somebody else open the party."
	_content.add_child(UiTheme.wrapped(about_wood, 640, 15, UiTheme.INK_SOFT))
	var buttons: HBoxContainer = UiTheme.row(10)
	_content.add_child(buttons)
	if barred:
		pass
	elif Party.leads():
		if ui.world.run == null:
			buttons.add_child(UiTheme.button("Choose a way", ui.open_dungeon, 200))
	elif ui.world.run == null:
		buttons.add_child(UiTheme.button("Not ready yet" if ready else "I am ready", Party.set_ready.bind(not ready), 200))
	if Party.room != "" and DirectLinks.possible():
		var on: bool = Settings.get_value("direct")
		var row: HBoxContainer = UiTheme.row(10)
		row.add_child(UiTheme.button("Direct lines: %s" % ("on" if on else "off"), func() -> void:
			Settings.set_value("direct", not on)
			refresh(), 200))
		var about: Label = UiTheme.wrapped("Faster, if both of you turn it on. You then see each other's internet address, so only use it with people you trust.", 430, 14, UiTheme.INK_SOFT)
		row.add_child(about)
		_content.add_child(row)
	buttons.add_child(UiTheme.button("Call out", ui.open_calls, 130))
	buttons.add_child(UiTheme.button("Leave the party", Party.leave, 200))


static func info_of_nobody() -> Dictionary:
	return {"name": "a friend", "test": false}


## Goes to a friend, or says why that is not possible.
static func travel_button(game_ui: GameUi, id: int) -> Button:
	var problem: String = game_ui.world.why_not_to(id)
	var button: Button = UiTheme.button("Go there" if problem == "" else problem, func() -> void:
		game_ui.close_all()
		game_ui.world.go_to(id), 130)
	button.disabled = problem != ""
	return button
