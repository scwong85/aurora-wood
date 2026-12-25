class_name TurnHint
extends CanvasLayer
## Asks for landscape when a phone is held upright, where the game would be tiny.

signal covered

var _cover: ColorRect = ColorRect.new()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover.color = Color("2a3f42")
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var text: Label = Label.new()
	text.text = "Please turn your\ndevice sideways"
	text.add_theme_font_override("font", load("res://assets/fonts/fredoka-600.woff2"))
	text.add_theme_font_size_override("font_size", 110)
	text.add_theme_color_override("font_color", UiTheme.CREAM)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(text)
	if WebApp.can_turn():
		var turn: Button = Button.new()
		turn.text = "Turn for me"
		turn.theme = UiTheme.shared()
		turn.add_theme_font_size_override("font_size", 72)
		turn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		turn.offset_top = -420.0
		turn.offset_bottom = -260.0
		turn.offset_left = -300.0
		turn.offset_right = 300.0
		turn.pressed.connect(func() -> void: WebApp.turn())
		_cover.add_child(turn)
	add_child(_cover)
	_cover.hide()
	get_viewport().size_changed.connect(_check)
	Events.input_device_changed.connect(_check.unbind(1))
	_check()


func _check() -> void:
	var room: Vector2 = get_viewport().get_visible_rect().size
	var hide_game: bool = Settings.using_touch and room.y > room.x * 1.05
	if hide_game and not _cover.visible:
		covered.emit()
	_cover.visible = hide_game
