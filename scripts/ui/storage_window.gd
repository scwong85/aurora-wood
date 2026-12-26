class_name StorageWindow
extends GameWindow
## The shared trunk on the left, the bag on the right. Picking a slot moves it across.

const COLUMNS: int = 8
const AMOUNTS: Array[int] = [1000, 100000, -1]  # -1 is everything

var trunk: Storage = null
var _tab: String = "equip"
var _trunk_grid: GridContainer = GridContainer.new()
var _bag_grid: GridContainer = GridContainer.new()
var _tabs: HBoxContainer = UiTheme.row(4)
var _trunk_label: Label = UiTheme.label("", 18)
var _trunk_coins: Label = UiTheme.label("", 16)
var _bag_coins: Label = UiTheme.label("", 16)
var _about: RichTextLabel = UiTheme.rich("", 880, 15, UiTheme.INK_SOFT)


func _build() -> void:
	trunk = Storage.open(Storage.group_for(Game.hero))
	set_title("Shared Storage")
	var sides: HBoxContainer = UiTheme.row(18)
	body.add_child(sides)
	var left: VBoxContainer = UiTheme.column(8)
	_trunk_label.custom_minimum_size.y = 38
	_trunk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var head: HBoxContainer = UiTheme.row(6)
	_trunk_label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_trunk_label)
	head.add_child(UiTheme.button("Sort", func() -> void: _finish(trunk.sort()), 70))
	left.add_child(head)
	var right: VBoxContainer = UiTheme.column(8)
	_tabs.add_to_group(PadMenu.TABS)
	right.add_child(_tabs)
	for tab: String in ["equip", "use", "misc"]:
		var button: Button = UiTheme.button(tab.capitalize(), _open_tab.bind(tab), 86)
		button.toggle_mode = true
		button.set_meta("tab", tab)
		_tabs.add_child(button)
	var tidy: Button = UiTheme.button("Sort", func() -> void:
		Game.hero.inventory.sort(_tab)
		_finish(""), 70)
	var gap: Control = Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	var top: HBoxContainer = UiTheme.row(4)
	right.remove_child(_tabs)
	for part: Control in [_tabs, gap, tidy]:
		top.add_child(part)
	right.add_child(top)
	for part: Array in [[left, _trunk_grid, _trunk_coins, "Take", -1], [right, _bag_grid, _bag_coins, "Store", 1]]:
		(part[1] as GridContainer).columns = COLUMNS
		part[0].add_child(UiTheme.scroll(part[1], Vector2(COLUMNS * (UiTheme.slot_side() + 6.0), 326)))
		part[0].add_child(part[2])
		var line: HBoxContainer = UiTheme.row(6)
		for amount: int in AMOUNTS:
			line.add_child(UiTheme.button("%s %s" % [part[3], "all" if amount < 0 else ("1,000" if amount == 1000 else "100,000")],
				_move_coins.bind(amount, int(part[4]))))
		part[0].add_child(line)
		sides.add_child(part[0])
	_about.custom_minimum_size.y = 44
	body.add_child(_about)
	_describe({})


func _open_tab(tab: String) -> void:
	_tab = tab
	refresh()


func refresh() -> void:
	for button: Button in _tabs.get_children():
		button.set_pressed_no_signal(button.get_meta("tab") == _tab)
	_trunk_label.text = "Trunk  ·  %d of %d" % [trunk.used(), Storage.SLOTS]
	_trunk_coins.text = "%d coins stored" % trunk.coins
	_bag_coins.text = "%d coins with you" % Game.hero.coins
	rebuild(_trunk_grid, func() -> void: _fill(_trunk_grid, trunk.slots, _take))
	rebuild(_bag_grid, func() -> void: _fill(_bag_grid, Game.hero.inventory.slots(_tab), _store))


func _fill(grid: GridContainer, slots: Array, on_press: Callable) -> void:
	for i: int in slots.size():
		var slot: SlotButton = SlotButton.new()
		slot.show_item(slots[i])
		slot.pressed.connect(on_press.bind(i))
		slot.focus_entered.connect(_describe.bind(slots[i]))
		slot.mouse_entered.connect(_describe.bind(slots[i]))
		grid.add_child(slot)


func _describe(item: Dictionary) -> void:
	_about.text = "Pick an item to move it across. Every %s shares this trunk." % ("test hero" if trunk.group == "test"
		else DifficultyRules.load_mode(trunk.group).display_name + " hero") if item.is_empty() \
		else ItemFactory.display_name(item) + "  ·  " + ItemFactory.describe(item, true, true).replace("\n", "  ·  ")


func _store(index: int) -> void:
	if not (Game.hero.inventory.slots(_tab)[index] as Dictionary).is_empty():
		_finish(trunk.put(Game.hero, _tab, index), true)


func _take(index: int) -> void:
	if not (trunk.slots[index] as Dictionary).is_empty():
		_finish(trunk.take(Game.hero, index))


func _finish(problem: String, stored: bool = false) -> void:
	if problem != "":
		Game.toast(problem, Color("ff9d8a"))
	else:
		Sound.play("equip")
		if stored:
			Game.record_quest("do", "store")
	Events.inventory_changed.emit()


func _move_coins(amount: int, way: int) -> void:
	var limit: int = Game.hero.coins if way > 0 else trunk.coins
	if trunk.move_coins(Game.hero, way * (limit if amount < 0 else mini(amount, limit))) != 0:
		Sound.play("coin")
		if way > 0:
			Game.record_quest("do", "store")
		Events.inventory_changed.emit()
