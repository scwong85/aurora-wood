class_name CallWindow
extends GameWindow
## Gestures, and things to call out to friends without typing. The number keys pick a call at once.


func _build() -> void:
	set_title("Call out" if Party.together() else "Gestures")
	if Party.together():
		body.add_child(_grid(range(Party.CALLS.size()).map(func(i: int) -> Button:
			return UiTheme.button("%s%s" % ["" if Settings.touch_active() or Settings.using_gamepad else "%d   " % (i + 1), Party.CALLS[i][0]], _say.bind(i), 150))))
		body.add_child(UiTheme.label("Gestures", 18))
	body.add_child(_grid(PaperDoll.gestures().map(func(id: String) -> Button:
		return UiTheme.button(PaperDoll.ANIMS[id]["gesture"], _show_gesture.bind(id), 150))))


static func _grid(buttons: Array) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for button: Button in buttons:
		grid.add_child(button)
	return grid


func _show_gesture(id: String) -> void:
	closed.emit()
	Party.gesture(id)


func _say(which: int) -> void:
	closed.emit()
	Party.call_out(which)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: int = (event as InputEventKey).keycode - KEY_1 if event.is_pressed() and not event.is_echo() else -1
	if Party.together() and key >= 0 and key < Party.CALLS.size():
		get_viewport().set_input_as_handled()
		_say(key)
