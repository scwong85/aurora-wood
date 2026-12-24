class_name GameWindow
extends PanelContainer
## Titled parchment window. Subclasses fill `body` in _build() and update in refresh().
## It scrolls when large text or large buttons make it taller than the screen.

const MARGIN: float = 8.0

signal closed

var ui: GameUi = null
## True while the window itself waits for a key or button.
var busy: bool = false
## Height kept free above the window, for the menu bar.
var top_space: float = 0.0
var title: String = ""
var body: VBoxContainer = UiTheme.column(10)
var _title_label: Label = null


func _ready() -> void:
	var outer: VBoxContainer = UiTheme.column(10)
	add_child(outer)
	var header: HBoxContainer = UiTheme.row()
	_title_label = UiTheme.label(title, 24)
	_title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title_label)
	var close: Button = UiTheme.button("Close", func() -> void: closed.emit())
	header.add_child(close)
	outer.add_child(header)
	var fit: FitScroll = FitScroll.new(body, Vector2(60, 118 + top_space + PadMenu.room()))
	outer.add_child(fit)
	_build()
	refresh()
	if not get_parent() is Container:
		outer.minimum_size_changed.connect(_place)
		get_viewport().size_changed.connect(_place)
		_place()
	if not UiTheme.focus_first(body):
		close.grab_focus()


## Centres the window, but never under the menu bar.
func _place() -> void:
	if not is_inside_tree():
		return
	reset_size()
	var room: Vector2 = get_viewport().get_visible_rect().size
	position = ((room - size) * 0.5).round()
	position.y = maxf(minf(position.y, room.y - size.y - MARGIN - PadMenu.room()), minf(top_space, room.y - size.y - MARGIN))


func _build() -> void:
	pass


func refresh() -> void:
	pass


func set_title(text: String) -> void:
	title = text
	if _title_label != null:
		_title_label.text = text


## Rebuilds a container while keeping keyboard/gamepad focus on the same child index.
func rebuild(container: Container, builder: Callable) -> void:
	var path: Array[int] = []
	var owner_node: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner_node != null and container.is_ancestor_of(owner_node):
		var node: Node = owner_node
		while node != container:
			path.push_front(node.get_index())
			node = node.get_parent()
	UiTheme.clear(container)
	builder.call()
	if path.is_empty():
		return
	var target: Node = container
	for index: int in path:
		if target.get_child_count() == 0:
			break
		target = target.get_child(mini(index, target.get_child_count() - 1))
	if target is BaseButton and not (target as BaseButton).disabled:
		(target as BaseButton).grab_focus()
	elif not UiTheme.focus_first(container):
		UiTheme.focus_first(self)
