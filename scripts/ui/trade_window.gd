class_name TradeWindow
extends GameWindow
## Both offers above, the bag below. Picking something in the bag offers it, picking it above takes it back.

const COLUMNS: int = 12
const AMOUNTS: Array[int] = [1, 10, -1]  # -1 is all of it

var trade: Trade = null
var _tab: String = "equip"
var _amount: int = 1
var _tabs: HBoxContainer = UiTheme.row(4)
var _amounts: HBoxContainer = UiTheme.row(4)
var _mine: HBoxContainer = UiTheme.row(4)
var _theirs: HBoxContainer = UiTheme.row(4)
var _my_coins: Label = UiTheme.label("", 16)
var _their_coins: Label = UiTheme.label("", 16)
var _their_word: Label = UiTheme.label("", 16)
var _bag: GridContainer = GridContainer.new()
var _agree: Button = null
var _about: RichTextLabel = UiTheme.rich("", 760, 14, UiTheme.INK_SOFT)


func _build() -> void:
	trade = Party.trade
	trade.changed.connect(refresh)
	trade.ended.connect(func(_why: String) -> void: closed.emit())
	var them: String = Party.members[trade.friend]["name"]
	set_title("Trade with " + them)
	var sides: HBoxContainer = UiTheme.row(14)
	body.add_child(sides)
	for part: Array in [["You give", _mine, _my_coins], [them + " gives", _theirs, _their_coins]]:
		var card: PanelContainer = UiTheme.card()
		var column: VBoxContainer = UiTheme.column(4)
		card.add_child(column)
		var head: HBoxContainer = UiTheme.row(10)
		var title: Label = UiTheme.label(part[0], 17)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(title)
		head.add_child(part[2])
		column.add_child(head)
		(part[1] as HBoxContainer).custom_minimum_size = Vector2(Trade.MOST * (UiTheme.slot_side() * 0.78 + 4.0), UiTheme.slot_side() * 0.78)
		column.add_child(part[1])
		sides.add_child(card)
	var money: HBoxContainer = UiTheme.row(6)
	money.add_child(UiTheme.label("Coins", 16))
	for step: int in [100, 10000, 1000000]:
		money.add_child(UiTheme.button("+" + _short(step), _more_coins.bind(step), 70))
	money.add_child(UiTheme.button("None", _more_coins.bind(0), 70))
	money.add_child(_their_word)
	body.add_child(money)
	var line: HBoxContainer = UiTheme.row(4)
	body.add_child(line)
	_tabs.add_to_group(PadMenu.TABS)
	line.add_child(_tabs)
	for tab: String in ["equip", "use", "misc"]:
		var button: Button = UiTheme.button(tab.capitalize(), _open_tab.bind(tab), 86)
		button.toggle_mode = true
		button.set_meta("tab", tab)
		_tabs.add_child(button)
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = 30
	line.add_child(gap)
	line.add_child(_amounts)
	for amount: int in AMOUNTS:
		var button: Button = UiTheme.button("All" if amount < 0 else "%d at once" % amount, _set_amount.bind(amount), 90)
		button.toggle_mode = true
		button.set_meta("amount", amount)
		_amounts.add_child(button)
	_bag.columns = COLUMNS
	body.add_child(UiTheme.scroll(_bag, Vector2(COLUMNS * (UiTheme.slot_side() + 6.0), 150)))
	_about.custom_minimum_size.y = 40
	body.add_child(_about)
	_agree = UiTheme.button("", func() -> void: trade.agree(not trade.agreed), 260)
	_agree.size_flags_horizontal = SIZE_SHRINK_CENTER
	body.add_child(_agree)
	_describe({})


static func _short(amount: int) -> String:
	return "%d M" % (amount / 1000000) if amount >= 1000000 else "%d k" % (amount / 1000) if amount >= 1000 else str(amount)


func _open_tab(tab: String) -> void:
	_tab = tab
	refresh()


func _set_amount(amount: int) -> void:
	_amount = amount
	refresh()


func refresh() -> void:
	if trade.done:
		return
	for button: Button in _tabs.get_children():
		button.set_pressed_no_signal(button.get_meta("tab") == _tab)
	for button: Button in _amounts.get_children():
		button.set_pressed_no_signal(button.get_meta("amount") == _amount)
	_amounts.visible = _tab != "equip"
	_my_coins.text = "%d of %d coins" % [trade.coins, Game.hero.coins]
	_their_coins.text = "%d coins" % trade.their_coins
	_their_word.text = "   %s agrees" % Party.members[trade.friend]["name"] if trade.they_agree else ""
	rebuild(_mine, func() -> void: _fill(_mine, trade.items.map(func(entry: Dictionary) -> Dictionary: return entry["item"]), _take_back))
	rebuild(_theirs, func() -> void: _fill(_theirs, trade.their_items, func(_i: int) -> void: pass))
	rebuild(_bag, _fill_bag)
	var problem: String = trade.problem()
	_agree.disabled = trade.sealing or problem != "" and not trade.agreed
	_agree.text = "Changing hands..." if trade.sealing else "Wait, not yet" if trade.agreed else problem if problem != "" else "I agree"


func _fill(row: Control, list: Array, on_press: Callable) -> void:
	for i: int in list.size():
		var slot: SlotButton = _slot(list[i], on_press.bind(i))
		slot.custom_minimum_size = Vector2.ONE * UiTheme.slot_side() * 0.78
		row.add_child(slot)


func _fill_bag() -> void:
	var slots: Array = Game.hero.inventory.slots(_tab)
	for i: int in slots.size():
		if (slots[i] as Dictionary).is_empty():
			continue
		var slot: SlotButton = _slot(slots[i], _give.bind(i))
		slot.modulate.a = 1.0 if trade.offers(_tab, i).is_empty() else 0.45
		_bag.add_child(slot)
	if _bag.get_child_count() == 0:
		_bag.add_child(UiTheme.label("Nothing here", 15, UiTheme.INK_SOFT))


func _slot(item: Dictionary, on_press: Callable) -> SlotButton:
	var slot: SlotButton = SlotButton.new()
	slot.show_item(item)
	slot.pressed.connect(on_press)
	slot.focus_entered.connect(_describe.bind(item))
	slot.mouse_entered.connect(_describe.bind(item))
	return slot


func _describe(item: Dictionary) -> void:
	_about.text = "Pick something in your bag to offer it. It changes hands when both of you agree. Every change asks both of you again." if item.is_empty() \
		else ItemFactory.display_name(item) + "  ·  " + ItemFactory.describe(item, true, true).replace("\n", "  ·  ")


func _give(index: int) -> void:
	var problem: String = trade.add(_tab, index, _amount)
	if problem != "":
		Game.toast(problem, Color("ff9d8a"))
	else:
		Sound.play("equip")


func _take_back(at: int) -> void:
	Sound.play("click")
	trade.take_back(at)


func _more_coins(step: int) -> void:
	Sound.play("coin")
	trade.set_coins(trade.coins + step if step > 0 else 0)
