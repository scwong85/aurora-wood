class_name GameWindow
extends PanelContainer
## Titled parchment window. Subclasses fill `body` in _build() and update in refresh().

signal closed

var ui: GameUi = null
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
	outer.add_child(body)
	_build()
	refresh()
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	if not UiTheme.focus_first(body):
		close.grab_focus()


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
