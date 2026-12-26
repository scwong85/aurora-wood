class_name UiTheme
extends RefCounted
## Builds the wood-and-parchment theme once and offers small widget helpers.

const INK: Color = Color("4a3324")
const INK_SOFT: Color = Color("8a6b4f")
const CREAM: Color = Color("fff3d6")
const GOOD: Color = Color("3f8a3a")
const BAD: Color = Color("c0392b")
const ADDED: Color = Color("7d3bc4")  # what upgrades added, also told apart from good and bad
const ADDED_LIGHT: Color = Color("e0bcff")  # the same on dark outlines
const DIR: String = "res://assets/ui/"

## Okabe and Ito's colours stay apart for every common kind of colour blindness.
const SAFE_GOOD: Color = Color("0072b2")
const SAFE_BAD: Color = Color("b34700")

static var _theme: Theme = null


static func shared() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func good() -> Color:
	return SAFE_GOOD if Settings.get_value("safe_colors") else GOOD


static func bad() -> Color:
	return SAFE_BAD if Settings.get_value("safe_colors") else BAD


## A text size after the player's choice in Settings.
static func sized(points: float) -> int:
	return roundi(points * float(Settings.get_value("text_scale")))


## Widths that hold text grow with it.
static func wide(width: float) -> float:
	return width * float(Settings.get_value("text_scale"))


## Slots and buttons are taller for fingers than for a mouse pointer.
static func slot_side() -> float:
	return 60.0 if Settings.touch_active() else 48.0


static func button_height() -> float:
	return 52.0 if Settings.touch_active() else 38.0


## Applies a new text size to everything already on the screen.
static func resize_text(root: Node) -> void:
	shared().default_font_size = sized(16)
	for node: Node in root.find_children("*", "Label", true, false):
		if node.has_meta("points"):
			(node as Label).add_theme_font_size_override("font_size", sized(node.get_meta("points")))


static func box(art: String, margin: int, padding: int) -> StyleBoxTexture:
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = load(DIR + art + ".png")
	style.set_texture_margin_all(margin)
	style.set_content_margin_all(padding)
	return style


static func _build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font = load("res://assets/fonts/fredoka-500.woff2")
	theme.default_font_size = sized(16)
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
	for on: bool in [true, false]:
		theme.set_icon("checked" if on else "unchecked", "CheckButton", _switch(on))
	theme.set_stylebox("focus", "CheckButton", box("focus", 14, 4))
	theme.set_stylebox("normal", "LineEdit", box("card", 12, 8))
	theme.set_stylebox("focus", "LineEdit", box("focus", 14, 8))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", INK_SOFT)
	theme.set_color("caret_color", "LineEdit", INK)
	return theme


## A switch that shows its state by colour, by the side of the knob and by a tick.
static func _switch(on: bool) -> Texture2D:
	var svg: String = """<svg xmlns="http://www.w3.org/2000/svg" width="112" height="60" viewBox="0 0 56 30">
<rect x="2" y="2" width="52" height="26" rx="13" fill="%s" stroke="#3a2a22" stroke-width="3"/>%s
<circle cx="%d" cy="15" r="8.5" fill="#fff3d6" stroke="#3a2a22" stroke-width="2.5"/></svg>""" % [
		"#7a9a3f" if on else "#b9a993",
		"<path d='M11 15 l4 5 l8 -10' fill='none' stroke='#fff3d6' stroke-width='3.5' stroke-linecap='round'/>" if on else "", 40 if on else 16]
	var picture: Image = Image.new()
	picture.load_svg_from_string(svg)
	var texture: ImageTexture = ImageTexture.create_from_image(picture)
	texture.set_size_override(Vector2i(45, 24))
	return texture


static func label(text: String, size: int = 16, color: Color = INK, outline: bool = false) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.set_meta("points", size)
	node.add_theme_font_size_override("font_size", sized(size))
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
	node.custom_minimum_size.x = wide(width)
	return node


## Text with colours in it, as [color] tags.
static func rich(text: String, width: float, size: int = 15, color: Color = INK) -> RichTextLabel:
	var node: RichTextLabel = RichTextLabel.new()
	node.bbcode_enabled = true
	node.fit_content = true
	node.scroll_active = false
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = wide(width)
	node.set_meta("points", size)
	node.add_theme_font_size_override("normal_font_size", sized(size))
	node.add_theme_color_override("default_color", color)
	node.text = text
	return node


static func button(text: String, action: Callable, min_width: float = 0.0) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(wide(min_width), button_height())
	node.mouse_filter = Control.MOUSE_FILTER_PASS  # so a finger that starts on a button can still scroll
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
	node.custom_minimum_size = Vector2(wide(size.x), size.y)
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
