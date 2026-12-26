class_name EquipmentWindow
extends GameWindow
## Worn gear around a live paper-doll preview. Press a slot to take the item off. Costumes are put on over it.

const LEFT: Array[String] = ["hat", "earring", "pendant", "top", "bottom", "shoes"]
const RIGHT: Array[String] = ["weapon", "shield", "gloves", "cape", "ring1", "ring2"]

var _content: HBoxContainer = UiTheme.row(18)
var _sets: VBoxContainer = UiTheme.column(4)


func _build() -> void:
	set_title("Equipment")
	body.add_child(_content)
	body.add_child(_sets)
	var line: HBoxContainer = UiTheme.row(12)
	var hint: Label = UiTheme.label("Press a slot to take that item off.", 14, UiTheme.INK_SOFT)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(hint)
	line.add_child(UiTheme.button("Costumes", func() -> void: ui.open_wardrobe(), 140))
	body.add_child(line)


func refresh() -> void:
	rebuild(_content, _fill)


func _fill() -> void:
	_content.add_child(_slots(LEFT))
	var frame: PanelContainer = UiTheme.card()
	frame.custom_minimum_size = Vector2(190, 300)
	var holder: Control = Control.new()
	frame.add_child(holder)
	var doll: PaperDoll = PaperDoll.new()
	doll.dress_hero(Game.hero)
	doll.scale = Vector2(2.6, 2.6)
	doll.position = Vector2(85, 230)
	holder.add_child(doll)
	_content.add_child(frame)
	_content.add_child(_slots(RIGHT))
	_sets.visible = not Game.hero.set_counts().is_empty()
	UiTheme.clear(_sets)
	for id: String in Game.hero.set_counts():
		_sets.add_child(UiTheme.wrapped(ItemFactory.describe_set(id), 600, 14, UiTheme.good()))


func _slots(names: Array[String]) -> VBoxContainer:
	var column: VBoxContainer = UiTheme.column(6)
	for slot_name: String in names:
		var line: HBoxContainer = UiTheme.row()
		var slot: SlotButton = SlotButton.new()
		var item: Dictionary = Game.hero.equipment.get(slot_name, {})
		slot.show_item(item, false)
		slot.pressed.connect(_take_off.bind(slot_name))
		line.add_child(slot)
		var text: VBoxContainer = UiTheme.column(0)
		text.custom_minimum_size.x = 150
		text.add_child(UiTheme.label(slot_name.capitalize(), 13, UiTheme.INK_SOFT))
		text.add_child(UiTheme.label("Empty" if item.is_empty() else ItemFactory.display_name(item), 15,
			UiTheme.INK_SOFT if item.is_empty() else UiTheme.INK))
		var added: String = ItemFactory.describe_added(item)
		if added != "":
			var line_of_added: Label = UiTheme.label(added, 12, UiTheme.ADDED)
			line_of_added.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line_of_added.custom_minimum_size.x = UiTheme.wide(180)
			text.add_child(line_of_added)
		line.add_child(text)
		column.add_child(line)
	return column


func _take_off(slot_name: String) -> void:
	if not Game.hero.equipment.has(slot_name):
		return
	if Game.hero.unequip(slot_name):
		Sound.play("equip")
		Events.stats_changed.emit()
		Events.inventory_changed.emit()
	else:
		Game.toast("Your bag is full")
