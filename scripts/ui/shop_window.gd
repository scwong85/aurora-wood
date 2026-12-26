class_name ShopWindow
extends GameWindow

var npc_id: String = ""
var _content: HBoxContainer = UiTheme.row(14)
var _coins: Label = UiTheme.label("", 17)
var _tab: String = "equip"
var _about: RichTextLabel = UiTheme.rich("", 870, 14, UiTheme.INK_SOFT)


func _build() -> void:
	set_title(str(DB.npcs[npc_id]["name"]) + "'s Shop")
	body.add_child(_coins)
	body.add_child(_content)
	_about.custom_minimum_size.y = 62
	body.add_child(_about)
	_describe({})


func refresh() -> void:
	_coins.text = "You have %d coins" % Game.hero.coins
	rebuild(_content, _fill)


func _fill() -> void:
	var stock: VBoxContainer = UiTheme.column(4)
	for id: String in DB.shops[DB.npcs[npc_id]["shop"]]:
		var def: Dictionary = DB.item(id)
		var line: HBoxContainer = UiTheme.row()
		line.add_child(_slot(ItemFactory.create(id)))
		var text: VBoxContainer = UiTheme.column(0)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(UiTheme.label(str(def["name"]), 15))
		var problem: String = Game.hero.equip_problem(id) if def["tab"] == "equip" else ""
		text.add_child(UiTheme.label("%d coins%s" % [int(def["price"]), "" if problem == "" else "  ·  " + problem], 13,
			UiTheme.INK_SOFT if problem == "" else UiTheme.bad()))
		line.add_child(text)
		line.add_child(_buy_button(id, 1))
		if def["tab"] != "equip":
			line.add_child(_buy_button(id, 10))
		stock.add_child(line)
	_content.add_child(_side("Buy", stock))
	var bag: VBoxContainer = UiTheme.column(4)
	var tabs: HBoxContainer = UiTheme.row(4)
	for tab: String in ["equip", "use", "misc"]:
		var button: Button = UiTheme.button(tab.capitalize(), _open_tab.bind(tab))
		button.toggle_mode = true
		button.set_pressed_no_signal(tab == _tab)
		tabs.add_child(button)
	tabs.add_to_group(PadMenu.TABS)
	bag.add_child(tabs)
	var slots: Array = Game.hero.inventory.slots(_tab)
	for i: int in slots.size():
		var item: Dictionary = slots[i]
		if item.is_empty() or int(DB.item(str(item["id"])).get("price", 0)) <= 0:
			continue
		var line: HBoxContainer = UiTheme.row()
		line.add_child(_slot(item))
		var text: Label = UiTheme.label(ItemFactory.display_name(item), 15)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.clip_text = true
		line.add_child(text)
		var each: int = ItemFactory.sell_price(str(item["id"]))
		var sell: Button = UiTheme.button("Sell %d" % (each * int(item["qty"])), _sell.bind(i))
		sell.tooltip_text = ItemFactory.display_name(item) + "\n" + ItemFactory.describe(item, true)
		sell.focus_entered.connect(_describe.bind(item))
		sell.mouse_entered.connect(_describe.bind(item))
		line.add_child(sell)
		bag.add_child(line)
	_content.add_child(_side("Sell", bag))


func _slot(item: Dictionary) -> SlotButton:
	var slot: SlotButton = SlotButton.new(42)
	slot.show_item(item)
	slot.focus_mode = FOCUS_NONE
	slot.pressed.connect(_describe.bind(item))
	slot.mouse_entered.connect(_describe.bind(item))
	return slot


func _describe(item: Dictionary) -> void:
	_about.text = "Point at something, or tap its picture, to read about it here. Gear is compared with what you wear." if item.is_empty() \
		else ItemFactory.display_name(item) + "  ·  " + ItemFactory.describe(item, true, true).replace("\n", "  ·  ")


func _side(text: String, content: Control) -> VBoxContainer:
	var side: VBoxContainer = UiTheme.column(6)
	side.add_child(UiTheme.label(text, 19))
	side.add_child(UiTheme.scroll(content, Vector2(430, 340)))
	return side


func _buy_button(id: String, qty: int) -> Button:
	var cost: int = int(DB.item(id)["price"]) * qty
	var button: Button = UiTheme.button("Buy" if qty == 1 else "x%d" % qty, _buy.bind(id, qty, cost))
	button.disabled = Game.hero.coins < cost
	button.tooltip_text = DB.item_name(id) + "\n" + ItemFactory.describe(ItemFactory.create(id), true)
	button.focus_entered.connect(_describe.bind(ItemFactory.create(id)))
	button.mouse_entered.connect(_describe.bind(ItemFactory.create(id)))
	return button


func _open_tab(tab: String) -> void:
	_tab = tab
	refresh()


func _buy(id: String, qty: int, cost: int) -> void:
	if Game.hero.coins < cost:
		return
	if not Game.hero.inventory.add_id(id, qty):
		Game.toast("Your bag is full")
		return
	Game.hero.coins -= cost
	Sound.play("coin")
	Events.inventory_changed.emit()


func _sell(index: int) -> void:
	var item: Dictionary = Game.hero.inventory.take_slot(_tab, index)
	Game.hero.coins += ItemFactory.sell_price(str(item["id"])) * int(item["qty"])
	Sound.play("coin")
	Events.inventory_changed.emit()
