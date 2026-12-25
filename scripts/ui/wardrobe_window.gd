class_name WardrobeWindow
extends GameWindow
## Costumes: put on whole sets or single parts, try on the ones not owned yet, hide the hat or the cape.

const POSES: Array[String] = ["idle", "walk", "climb", "swing"]
const HEIGHT: float = 440.0
const ICONS: Dictionary = {"hat": "hat", "outfit": "top", "cape": "cape"}

## A stylist sells costumes. Elsewhere the window only says where they come from.
var at_stylist: bool = false
var _trying: Dictionary = {}
var _pose: int = 0
var _doll: PaperDoll = PaperDoll.new()
var _side: VBoxContainer = UiTheme.column(6)
var _note: Label = UiTheme.wrapped("", 230, 14, UiTheme.INK_SOFT)
var _list: VBoxContainer = UiTheme.column(6)
var _scroll: ScrollContainer = null


func _build() -> void:
	set_title("Costumes")
	var columns: HBoxContainer = UiTheme.row(16)
	body.add_child(columns)
	var left: VBoxContainer = UiTheme.column(6)
	columns.add_child(left)
	var frame: PanelContainer = UiTheme.card()
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(250, 210)
	holder.clip_contents = true
	_doll.scale = Vector2(2.35, 2.35)
	_doll.position = Vector2(125, 202)
	holder.resized.connect(func() -> void: _doll.position.x = holder.size.x * 0.5)
	holder.add_child(_doll)
	frame.add_child(holder)
	left.add_child(frame)
	left.add_child(_note)
	left.add_child(_side)
	_scroll = UiTheme.scroll(_list, Vector2(0, HEIGHT))
	columns.add_child(_scroll)


func refresh() -> void:
	_doll.dress(Game.hero.look, _gear(), _preview())
	_note.text = "Trying on. Wear or buy it to keep it." if not _trying.is_empty() else "For looks only. Your stats come from the gear underneath."
	var at: int = _scroll.scroll_vertical
	rebuild(_side, _fill_side)
	rebuild(_list, _fill_list)
	if at > 0:
		_scroll.set_deferred.call_deferred("scroll_vertical", at)


static func _gear() -> Dictionary:
	var gear: Dictionary = {}
	for slot: String in Game.hero.equipment:
		gear[slot] = Game.hero.equipment[slot]["id"]
	return gear


func _preview() -> Dictionary:
	return Game.hero.costume.merged(_trying, true)


func _fill_side() -> void:
	var first: HBoxContainer = UiTheme.row(6)
	first.add_child(UiTheme.button("Turn", _turn, 70))
	var off: Button = UiTheme.button("Take all off", _take_off, 130)
	off.disabled = Game.hero.costume.is_empty() and _trying.is_empty()
	first.add_child(off)
	_side.add_child(first)
	for part: String in Costumes.CAN_HIDE:
		var hide_it: CheckButton = CheckButton.new()
		hide_it.text = "Hide my " + part
		hide_it.button_pressed = Game.hero.costume.get(part, "") == Costumes.HIDDEN
		hide_it.toggled.connect(func(on: bool) -> void: _put_on(part, Costumes.HIDDEN if on else ""))
		_side.add_child(hide_it)
	_side.add_child(UiTheme.button("Back to the stylist" if at_stylist else "Back to equipment",
		func() -> void:
			if at_stylist:
				ui.open_stylist()
			else:
				ui.open_equipment(), 200))


func _fill_list() -> void:
	_list.add_child(UiTheme.label("You have %d of %d.  %s coins" % [DB.costumes.keys().filter(_owned).size(), DB.costumes.size(), Deeds.grouped(Game.hero.coins)], 15, UiTheme.INK_SOFT))
	for id: String in DB.costumes:
		_list.add_child(_card(id))


static func _owned(id: String) -> bool:
	return Costumes.owns(Game.hero, id)


func _card(id: String) -> PanelContainer:
	var def: Dictionary = DB.costumes[id]
	var card: PanelContainer = UiTheme.card()
	var row: HBoxContainer = UiTheme.row(10)
	card.add_child(row)
	var shown: Dictionary = _preview()
	for part: String in Costumes.PARTS:
		var on: bool = shown.get(part, "") == id
		var slot: SlotButton = SlotButton.new()
		slot.show_icon(str(def[ICONS[part]]), Color.WHITE if _owned(id) else Color(1, 1, 1, 0.55), "" if not on else "On" if _owned(id) else "Try", Color("a9e08a") if on else Color.WHITE)
		slot.tooltip_text = "%s: %s" % [def["name"], str(Costumes.PARTS[part]).to_lower()]
		slot.size_flags_vertical = SIZE_SHRINK_CENTER
		slot.pressed.connect(_press_part.bind(id, part))
		row.add_child(slot)
	var text: VBoxContainer = UiTheme.column(1)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(UiTheme.label(str(def["name"]), 17))
	text.add_child(UiTheme.label(str(def["style"]), 13, UiTheme.INK_SOFT))
	text.add_child(UiTheme.wrapped(str(def["desc"]), 230, 13))
	if not _owned(id):
		text.add_child(UiTheme.wrapped(origin(id), 230, 13, UiTheme.good()))
	row.add_child(text)
	var side: VBoxContainer = UiTheme.column(4)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	if _owned(id):
		var wears: bool = Costumes.wears_set(Game.hero, id)
		side.add_child(UiTheme.button("Take off" if wears else "Wear set", _take_off if wears else _wear_set.bind(id), 120))
	else:
		var tries: bool = Costumes.PARTS.keys().all(func(part: String) -> bool: return _trying.get(part, "") == id)
		side.add_child(UiTheme.button("Stop trying" if tries else "Try on", _try_set.bind("" if tries else id), 120))
		if at_stylist and Costumes.price(id) > 0:
			var buy: Button = UiTheme.button("Buy", _buy.bind(id), 120)
			buy.disabled = Game.hero.coins < Costumes.price(id)
			side.add_child(buy)
	row.add_child(side)
	return card


## Where a costume comes from.
static func origin(id: String) -> String:
	var def: Dictionary = DB.costumes[id]
	if def.has("deed"):
		return "Achievement \"%s\": %s" % [DB.deeds[def["deed"]]["name"], DB.deeds[def["deed"]]["desc"]]
	return "%s coins at the stylist" % Deeds.grouped(Costumes.price(id))


func _turn() -> void:
	_pose = (_pose + 1) % POSES.size()
	_doll.play(POSES[_pose], true)


## Attacks play once, so the preview repeats them.
func _process(_delta: float) -> void:
	if not PaperDoll.ANIMS[_doll.anim]["loop"] and _doll.done():
		_doll.play(_doll.anim, true)


func _press_part(id: String, part: String) -> void:
	if _owned(id):
		_put_on(part, "" if _preview().get(part, "") == id else id)
		return
	if _trying.get(part, "") == id:
		_trying.erase(part)
	else:
		_trying[part] = id
	Sound.play("click")
	refresh()


func _try_set(id: String) -> void:
	_trying.clear()
	if id != "":
		for part: String in Costumes.PARTS:
			_trying[part] = id
	refresh()


func _put_on(part: String, id: String) -> void:
	_trying.clear()
	if Costumes.wear(Game.hero, part, id):
		_changed()


func _wear_set(id: String) -> void:
	_trying.clear()
	if Costumes.wear_set(Game.hero, id):
		_changed()


func _take_off() -> void:
	_trying.clear()
	Game.hero.costume.clear()
	_changed()


func _buy(id: String) -> void:
	if at_stylist and Costumes.buy(Game.hero, id):
		Game.toast("New costume: " + str(DB.costumes[id]["name"]), Color("ffd1ec"))
		_wear_set(id)


## The player and this window redraw with the bag.
func _changed() -> void:
	Sound.play("equip")
	Game.save()
	Events.inventory_changed.emit()
