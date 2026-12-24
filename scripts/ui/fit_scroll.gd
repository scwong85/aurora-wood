class_name FitScroll
extends ScrollContainer
## Takes the size of its content, until that no longer fits on the screen. Then it scrolls.

const BAR: float = 14.0

## Room the window needs around the content.
var reserve: Vector2 = Vector2.ZERO
var _content: Control = null


func _init(content: Control, around: Vector2) -> void:
	_content = content
	reserve = around
	follow_focus = true
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(content)


func _ready() -> void:
	_content.minimum_size_changed.connect(fit)
	get_viewport().size_changed.connect(fit)
	fit()


func fit() -> void:
	if not is_inside_tree():
		return
	var need: Vector2 = _content.get_combined_minimum_size()
	var room: Vector2 = get_viewport().get_visible_rect().size - reserve
	custom_minimum_size = Vector2(
		minf(need.x + (BAR if need.y > room.y else 0.0), room.x), minf(need.y + (BAR if need.x > room.x else 0.0), room.y))
