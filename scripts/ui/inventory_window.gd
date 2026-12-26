class_name InventoryWindow
extends GameWindow
## Bag with four tabs. Selecting an item shows its details and actions.

const COLUMNS: int = 8

var _tab: String = "equip"
var _index: int = -1
var _tabs: HBoxContainer = UiTheme.row(6)
var _grid: GridContainer = GridContainer.new()
var _detail: VBoxContainer = UiTheme.column(6)
var _coins: Label = UiTheme.label("", 17)
var _sorts: HBoxContainer = UiTheme.row(6)


func _build() -> void:
	set_title("Bag")
	_tabs.add_to_group(PadMenu.TABS)
	body.add_child(_tabs)
	for tab: String in Inventory.TABS:
		var button: Button = UiTheme.button(tab.capitalize(), _open_tab.bind(tab), 86)
		button.toggle_mode = true
		_tabs.add_child(button)
	_grid.columns = COLUMNS
	body.add_child(UiTheme.scroll(_grid, Vector2(COLUMNS * (UiTheme.slot_side() + 6.0), 222)))
	var frame: PanelContainer = UiTheme.card()
	frame.custom_minimum_size = Vector2(COLUMNS * (UiTheme.slot_side() + 6.0), 176)
	frame.add_child(_detail)
	body.add_child(frame)
	var foot: HBoxContainer = UiTheme.row(6)
	_coins.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(_coins)
	foot.add_child(_sorts)
	body.add_child(foot)
	_sorts.add_child(UiTheme.label("Sort by", 15, UiTheme.INK_SOFT))
	for order: String in BagSorter.ORDERS:
		var button: Button = UiTheme.button(order.capitalize(), _sort.bind(order))
		button.set_meta("order", order)
		_sorts.add_child(button)


func _open_tab(tab: String) -> void:
	_tab = tab
	_index = -1
	refresh()


func refresh() -> void:
	for i: int in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).set_pressed_no_signal(Inventory.TABS[i] == _tab)
	_coins.text = "%d coins" % Game.hero.coins
	for button: Node in _sorts.get_children():
		if button.get_meta("order", "") == "level":
			(button as Button).visible = _tab == "equip"  # nothing else has one
	rebuild(_grid, _fill_grid)
	rebuild(_detail, _fill_detail)


func _fill_grid() -> void:
	var slots: Array = Game.hero.inventory.slots(_tab)
	for i: int in slots.size():
		var slot: SlotButton = SlotButton.new()
		slot.show_item(slots[i])
		if i == _index:
			slot.self_modulate = Color("ffcf6b")
		if not (slots[i] as Dictionary).is_empty() and DB.item(slots[i]["id"]).has("use"):
			slot.payload = {"kind": "item", "id": slots[i]["id"]}
		slot.pressed.connect(_select.bind(i))
		_grid.add_child(slot)


func _sort(order: String) -> void:
	Game.hero.inventory.sort(_tab, order)
	_index = -1
	Sound.play("equip")
	Events.inventory_changed.emit()


func _select(index: int) -> void:
	if _index == index and not _item().is_empty():
		_primary()
		return
	_index = index
	Sound.play("click")
	refresh()


func _item() -> Dictionary:
	var slots: Array = Game.hero.inventory.slots(_tab)
	return slots[_index] if _index >= 0 and _index < slots.size() else {}


func _fill_detail() -> void:
	var item: Dictionary = _item()
	if item.is_empty():
		_detail.add_child(UiTheme.wrapped("Select an item to see what it does. Select it again to use or equip it.", 400, 15, UiTheme.INK_SOFT))
		return
	var id: String = str(item["id"])
	var def: Dictionary = DB.item(id)
	_detail.add_child(UiTheme.label(ItemFactory.display_name(item), 18))
	var text: String = ItemFactory.describe(item, true, true).replace("\n", "  ·  ")
	_detail.add_child(UiTheme.rich(text, 400, 14))
	var problem: String = Game.hero.equip_problem(id) if _tab == "equip" else ""
	if problem != "":
		_detail.add_child(UiTheme.label(problem, 14, UiTheme.bad()))
	var actions: HBoxContainer = UiTheme.row()
	if _tab == "equip":
		var equip: Button = UiTheme.button("Equip", _primary)
		equip.disabled = problem != ""
		actions.add_child(equip)
	elif def.has("scroll"):
		actions.add_child(UiTheme.button("Use on gear", _primary))
	elif def.has("use"):
		actions.add_child(UiTheme.button("Use", _primary))
		for i: int in CharacterData.ITEM_SLOTS:
			var assign: Button = UiTheme.button("Key %s" % Settings.glyph("item_%d" % (i + 1)) if Settings.glyph("item_%d" % (i + 1)) != "" else "Slot %d" % (i + 1), _assign.bind(i, id))
			actions.add_child(assign)
	_detail.add_child(actions)


func _assign(slot: int, id: String) -> void:
	Game.hero.item_keys[slot] = id
	Events.hotkeys_changed.emit()


func _primary() -> void:
	var item: Dictionary = _item()
	if item.is_empty():
		return
	var def: Dictionary = DB.item(str(item["id"]))
	if _tab == "equip":
		var problem: String = Game.hero.equip_from(_index)
		if problem != "":
			Game.toast(problem, Color("ff9d8a"))
			return
		Sound.play("equip")
		Events.stats_changed.emit()
		Events.inventory_changed.emit()
	elif def.has("scroll"):
		ui.open_upgrade(str(item["id"]))
	elif def.has("use"):
		var travels: bool = def["use"].has("town")
		if Game.use_item(str(item["id"])) and travels:
			ui.close_all()
