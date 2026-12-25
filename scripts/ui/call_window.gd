class_name CallWindow
extends GameWindow
## Things to call out to friends without typing. The number keys pick one at once.


func _build() -> void:
	set_title("Call out")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for i: int in Party.CALLS.size():
		grid.add_child(UiTheme.button("%s%s" % ["" if Settings.touch_active() or Settings.using_gamepad else "%d   " % (i + 1), Party.CALLS[i][0]], _say.bind(i), 210))


func _say(which: int) -> void:
	closed.emit()
	Party.call_out(which)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: int = (event as InputEventKey).keycode - KEY_1 if event.is_pressed() and not event.is_echo() else -1
	if key >= 0 and key < Party.CALLS.size():
		get_viewport().set_input_as_handled()
		_say(key)
