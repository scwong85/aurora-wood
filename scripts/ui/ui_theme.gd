class_name UiTheme
extends RefCounted
## Builds the wood-and-parchment theme once and offers small widget helpers.

const INK: Color = Color("4a3324")
const INK_SOFT: Color = Color("8a6b4f")
const CREAM: Color = Color("fff3d6")
const GOOD: Color = Color("3f8a3a")
const BAD: Color = Color("c0392b")
const DIR: String = "res://assets/ui/"

static var _theme: Theme = null


static func shared() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func box(art: String, margin: int, padding: int) -> StyleBoxTexture:
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = load(DIR + art + ".png")
	style.set_texture_margin_all(margin)
	style.set_content_margin_all(padding)
	return style


static func _build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font = load("res://assets/fonts/fredoka-500.woff2")
	theme.default_font_size = 16
	theme.set_stylebox("panel", "PanelContainer", box("panel", 28, 22))
	theme.set_stylebox("panel", "TooltipPanel", box("card", 12, 10))
	theme.set_color("font_color", "TooltipLabel", INK)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxTexture = box("button_" + state, 14, 8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		theme.set_stylebox(state, "Button", style)
	theme.set_stylebox("focus", "Button", box("focus", 14, 8))
	theme.set_color("font_color", "Button", CREAM)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color("ffe6a8"))
	theme.set_color("font_disabled_color", "Button", Color("d8c9b0"))
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "CheckButton", INK)
	for state: String in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "CheckButton", INK)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "CheckButton", box("focus", 14, 4))
	theme.set_stylebox("normal", "LineEdit", box("card", 12, 8))
	theme.set_stylebox("focus", "LineEdit", box("focus", 14, 8))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", INK_SOFT)
	theme.set_color("caret_color", "LineEdit", INK)
	return theme


static func label(text: String, size: int = 16, color: Color = INK, outline: bool = false) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	if size >= 20:
		node.add_theme_font_override("font", load("res://assets/fonts/fredoka-600.woff2"))
	if outline:
		node.add_theme_color_override("font_outline_color", Color("3a2a22"))
		node.add_theme_constant_override("outline_size", 6)
	return node


static func wrapped(text: String, width: float, size: int = 15, color: Color = INK) -> Label:
	var node: Label = label(text, size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = width
	return node


static func button(text: String, action: Callable, min_width: float = 0.0) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(min_width, 38)
	node.pressed.connect(func() -> void:
		Sound.play("click")
		action.call())
	return node


static func row(gap: int = 8) -> HBoxContainer:
	var node: HBoxContainer = HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node


static func column(gap: int = 8) -> VBoxContainer:
	var node: VBoxContainer = VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node


static func card() -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", box("card", 12, 10))
	return node


static func scroll(content: Control, size: Vector2) -> ScrollContainer:
	var node: ScrollContainer = ScrollContainer.new()
	node.custom_minimum_size = size
	node.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	node.follow_focus = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_child(content)
	return node


static func icon(art: String, tint: Color, size: float = 40.0) -> TextureRect:
	var node: TextureRect = TextureRect.new()
	node.texture = load("res://assets/ui/icons/%s.png" % art)
	node.modulate = tint
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(size, size)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Focuses the first usable button so keyboard and gamepad users can start navigating.
static func focus_first(root: Node) -> bool:
	for child: Node in root.get_children():
		if child is BaseButton and (child as BaseButton).is_visible_in_tree() and not (child as BaseButton).disabled \
				and (child as BaseButton).focus_mode == Control.FOCUS_ALL:
			(child as BaseButton).grab_focus()
			return true
		if focus_first(child):
			return true
	return false
