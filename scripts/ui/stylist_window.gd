class_name StylistWindow
extends GameWindow
## Try on skin, hair and hair colours for free, then pay to keep the look.

const COST_PER_LEVEL: int = 60
const PARTS: Array = [["Skin", "skin"], ["Hair", "hair"], ["Hair colour", "hair_color"]]

var _draft: Dictionary = {}
var _hat: bool = false
var _doll: PaperDoll = PaperDoll.new()
var _rows: VBoxContainer = UiTheme.column(10)
var _price: Label = UiTheme.label("", 16)
var _pay: Button = null


static func cost() -> int:
	return Game.hero.level * COST_PER_LEVEL


static func options(part: String) -> int:
	match part:
		"skin": return PaperDoll.SKINS.size()
		"hair": return PaperDoll.HAIR_STYLES
	return PaperDoll.HAIR_COLORS.size() - (0 if Game.hero.flags.get(PaperDoll.AURORA_FLAG, false) else 1)


func _build() -> void:
	set_title("Stylist")
	_draft = Game.hero.look.duplicate()
	var columns: HBoxContainer = UiTheme.row(20)
	body.add_child(columns)
	var frame: PanelContainer = UiTheme.card()
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(280, 300)
	holder.clip_contents = true
	_doll.scale = Vector2(3.6, 3.6)
	_doll.position = Vector2(135, 284)
	holder.add_child(_doll)
	frame.add_child(holder)
	columns.add_child(frame)
	var side: VBoxContainer = UiTheme.column(12)
	side.custom_minimum_size.x = 380
	columns.add_child(side)
	side.add_child(_rows)
	var hat: CheckButton = CheckButton.new()
	hat.text = "Show my hat"
	hat.toggled.connect(func(on: bool) -> void:
		_hat = on
		refresh())
	side.add_child(hat)
	if not Game.hero.flags.get(PaperDoll.AURORA_FLAG, false):
		side.add_child(UiTheme.wrapped("One colour is missing from the shelf. They say it is waiting at the Moonbell, for the quickest feet.", 370, 14, UiTheme.INK_SOFT))
	side.add_child(_price)
	_pay = UiTheme.button("Keep this look", _keep, 200)
	side.add_child(_pay)
	side.add_child(UiTheme.button("Costumes", func() -> void: ui.open_wardrobe(true), 200))


func refresh() -> void:
	var gear: Dictionary = {}
	for slot: String in Game.hero.equipment:
		gear[slot] = Game.hero.equipment[slot]["id"]
	var costume: Dictionary = Game.hero.costume.duplicate()
	if not _hat:
		costume["hat"] = Costumes.HIDDEN
	_doll.dress(_draft, gear, costume)
	rebuild(_rows, _fill)
	_price.text = "%d coins  ·  you have %d" % [cost(), Game.hero.coins]
	_pay.disabled = _draft == Game.hero.look or Game.hero.coins < cost()


func _fill() -> void:
	for part: Array in PARTS:
		var key: String = part[1]
		var line: HBoxContainer = UiTheme.row(8)
		var text: Label = UiTheme.label("%s  %d of %d" % [part[0], int(_draft[key]) + 1, options(key)], 17)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(text)
		if key != "hair":
			var swatch: ColorRect = ColorRect.new()
			swatch.custom_minimum_size = Vector2(34, 34)
			swatch.color = (PaperDoll.SKINS if key == "skin" else PaperDoll.HAIR_COLORS)[int(_draft[key])]
			line.add_child(swatch)
		line.add_child(UiTheme.button("<", _turn.bind(key, -1), 48))
		line.add_child(UiTheme.button(">", _turn.bind(key, 1), 48))
		_rows.add_child(line)


func _turn(key: String, step: int) -> void:
	_draft[key] = posmod(int(_draft[key]) + step, options(key))
	Sound.play("click")
	refresh()


func _keep() -> void:
	if Game.hero.coins < cost() or _draft == Game.hero.look:
		return
	Game.hero.coins -= cost()
	Game.hero.look = _draft.duplicate()
	Sound.play("equip")
	Game.toast("It suits you!", Color("ffd1ec"))
	Game.save()
	Events.inventory_changed.emit()
