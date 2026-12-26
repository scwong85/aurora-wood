class_name CraftWindow
extends GameWindow
## Brindle's workbench: recipes on the left, what one needs on the right, and a page to take old gear apart.

const PAGES: Dictionary = {"class": "Class set", "gear": "Gear", "scroll": "Scrolls", "potion": "Food and drink", "salvage": "Take apart"}

var _page: String = "gear"
var _picked: String = ""
var _sure: int = -1
var _tabs: HBoxContainer = UiTheme.row(6)
var _stock: Label = UiTheme.label("", 15, UiTheme.INK_SOFT)
var _content: HBoxContainer = UiTheme.row(14)


func _build() -> void:
	set_title("Workbench")
	if Game.hero.level >= 90 and Game.hero.class_set() != "":
		_page = "class"
	_tabs.add_to_group(PadMenu.TABS)
	body.add_child(_tabs)
	body.add_child(_stock)
	body.add_child(_content)


func refresh() -> void:
	_stock.text = "You have %d coins, %d Dream Dust, %d Dream Thread and %d Dream Hearts" % [Game.hero.coins,
		Game.hero.inventory.count("dream_dust"), Game.hero.inventory.count("dream_thread"), Game.hero.inventory.count("dream_heart")]
	rebuild(_tabs, _fill_tabs)
	rebuild(_content, _fill)


func _fill_tabs() -> void:
	for page: String in PAGES:
		var button: Button = UiTheme.button(PAGES[page], _open.bind(page))
		button.toggle_mode = true
		button.set_pressed_no_signal(page == _page)
		_tabs.add_child(button)


func _open(page: String) -> void:
	_page = page
	_picked = ""
	_sure = -1
	Sound.play("click")
	refresh()


func _fill() -> void:
	if _page == "salvage":
		_content.add_child(_salvage())
		return
	var list: VBoxContainer = UiTheme.column(4)
	var recipes: Array[String] = Crafting.for_hero(Game.hero, _page)
	if recipes.is_empty():
		list.add_child(UiTheme.wrapped("Your job line's own set can be made here from level 90. It also turns up in the Endless Wood." if _page == "class"
			else "Nothing here for you yet.", 320, 15, UiTheme.INK_SOFT))
	for id: String in recipes:
		if _picked == "":
			_picked = id
		var line: HBoxContainer = UiTheme.row()
		var slot: SlotButton = SlotButton.new(42)
		slot.show_item(ItemFactory.create(str(DB.recipes[id]["item"])))
		slot.focus_mode = FOCUS_NONE
		line.add_child(slot)
		var ready: bool = Crafting.problem(Game.hero, id) == ""
		var def: Dictionary = DB.item(str(DB.recipes[id]["item"]))
		var pick: Button = UiTheme.button("%s%s%s" % [def["name"], "" if int(def.get("level", 0)) == 0 else "  Lv %d" % int(def["level"]), "  (ready)" if ready else ""], _pick.bind(id))
		pick.toggle_mode = true
		pick.set_pressed_no_signal(id == _picked)
		pick.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(pick)
		list.add_child(line)
	_content.add_child(UiTheme.scroll(list, Vector2(390, 400)))
	_content.add_child(_details())


func _pick(id: String) -> void:
	_picked = id
	Sound.play("click")
	refresh()


func _details() -> Control:
	var side: VBoxContainer = UiTheme.column(6)
	side.custom_minimum_size.x = 420
	if _picked == "":
		return side
	var recipe: Dictionary = DB.recipes[_picked]
	var id: String = str(recipe["item"])
	var qty: int = int(recipe.get("qty", 1))
	side.add_child(UiTheme.label(DB.item_name(id) + ("" if qty == 1 else " x%d" % qty), 20))
	side.add_child(UiTheme.scroll(UiTheme.rich(ItemFactory.describe(ItemFactory.create(id), true, true), 390, 14), Vector2(410, 170)))
	if DB.item(id)["tab"] == "equip":
		side.add_child(UiTheme.wrapped("Each stat gets up to 20% on top, at random.", 400, 14, UiTheme.INK_SOFT))
	for need: String in recipe["needs"]:
		var have: int = Game.hero.inventory.count(need)
		var enough: bool = have >= int(recipe["needs"][need])
		side.add_child(UiTheme.label("%s  %d / %d%s" % [DB.item_name(need), have, int(recipe["needs"][need]), "" if enough else "  (missing)"], 15, UiTheme.good() if enough else UiTheme.bad()))
	var paid: bool = Game.hero.coins >= int(recipe["coins"])
	side.add_child(UiTheme.label("%d coins%s" % [int(recipe["coins"]), "" if paid else "  (missing)"], 15, UiTheme.good() if paid else UiTheme.bad()))
	var make: Button = UiTheme.button("Make it", _make)
	make.disabled = Crafting.problem(Game.hero, _picked) != ""
	side.add_child(make)
	return side


func _make() -> void:
	var made: Dictionary = Crafting.craft(Game.hero, _picked, Game.rng)
	if made.is_empty():
		return
	Sound.play("equip")
	Game.record_quest("do", "craft")
	Game.toast("Made " + ItemFactory.display_name(made), ItemFactory.rarity_color(str(made["id"])))
	Events.inventory_changed.emit()
	Game.save()


func _salvage() -> Control:
	var list: VBoxContainer = UiTheme.column(4)
	list.add_child(UiTheme.wrapped("Gear you no longer need becomes Dream Dust. Worn gear is not listed. This cannot be undone.", 780, 15, UiTheme.INK_SOFT))
	var slots: Array = Game.hero.inventory.slots("equip")
	for i: int in slots.size():
		if (slots[i] as Dictionary).is_empty():
			continue
		var line: HBoxContainer = UiTheme.row()
		var slot: SlotButton = SlotButton.new(42)
		slot.show_item(slots[i])
		slot.focus_mode = FOCUS_NONE
		line.add_child(slot)
		var name_label: Label = UiTheme.label("%s  Lv %d" % [ItemFactory.display_name(slots[i]), int(DB.item(slots[i]["id"]).get("level", 0))], 15)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(name_label)
		var parts: PackedStringArray = []
		var got: Dictionary = Crafting.scrap(slots[i])
		for id: String in got:
			parts.append("%d %s" % [int(got[id]), DB.item_name(id)])
		line.add_child(UiTheme.label(", ".join(parts), 14, UiTheme.INK_SOFT))
		line.add_child(UiTheme.button("Sure?" if i == _sure else "Take apart", _take_apart.bind(i)))
		list.add_child(line)
	return UiTheme.scroll(list, Vector2(824, 400))


## Good or improved gear asks a second time.
func _take_apart(index: int) -> void:
	var item: Dictionary = Game.hero.inventory.slots("equip")[index]
	if _sure != index and (DB.item(str(item["id"]))["rarity"] in ["rare", "unique"] or int(item.get("ups", 0)) > 0 or item.has("roll")):
		_sure = index
		refresh()
		return
	_sure = -1
	if Crafting.salvage(Game.hero, index).is_empty():
		Game.toast("Your bag is full")
		return
	Sound.play("glass_burst")
	Game.record_quest("do", "salvage")
	Events.inventory_changed.emit()
	Game.save()
