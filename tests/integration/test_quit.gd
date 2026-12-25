extends GutTest
## Leaving a running game for the title screen, and starting again from there with real clicks.

var main: Main = null


func before_each() -> void:
	SaveManager.root = "user://test_saves_quit"
	SaveManager.delete(0)
	SaveManager.delete(1)
	main = Main.new()
	add_child(main)


func after_each() -> void:
	Party.leave()
	get_tree().paused = false
	main.free()
	Game.hero = null
	Game.slot = -1
	SaveManager.delete(0)
	SaveManager.delete(1)
	SaveManager.root = "user://saves"
	await wait_process_frames(2)


## The page must not only show, but also listen: the click goes through the viewport like one of a player.
func _click(root: Node, text: String) -> void:
	assert_not_null(root, "something to click on")
	if root == null:
		return
	(root as CanvasLayer).layer = 200  # in front of the panel of the test tool
	for frame: int in 4:
		await get_tree().process_frame
	var found: Array = root.find_children("*", "Button", true, false).filter(func(node: Button) -> bool:
		return node.text.begins_with(text) and node.is_visible_in_tree())
	assert_false(found.is_empty(), text)
	if found.is_empty():
		return
	assert_true((found[0] as Button).can_process(), text + " is not frozen")
	var at: Vector2 = (found[0] as Button).get_global_rect().get_center()
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	for frame: int in 4:
		await get_tree().process_frame


func _play() -> void:
	var hero: CharacterData = CharacterData.create("Testa", "relaxed")
	hero.full_heal()
	main.start_game(hero, 0)
	await wait_physics_frames(10)


func _quit_and_return() -> void:
	main._ui._open_pause()
	await _click(main._ui, "Exit to title")
	assert_null(main._world)
	assert_false(get_tree().paused, "the title is not paused")
	await _click(main._title, "Play")
	assert_not_null(main._world, "the hero can be chosen again")
	await wait_physics_frames(10)
	main._ui._open_pause()
	await _click(main._ui, "Exit to title")
	await _click(main._title, "New hero")
	await _click(main._title, "Begin")
	assert_not_null(main._world, "and a new one made")


func test_back_to_the_title_and_in_again() -> void:
	await _play()
	await _quit_and_return()


func test_back_to_the_title_from_a_party() -> void:
	await _play()
	Party._on_joined(1, "", [], 1)
	assert_true(Party.together())
	await _quit_and_return()
	assert_false(Party.together())


func test_the_party_ends_while_a_menu_is_open() -> void:
	await _play()
	Party._on_joined(1, "", [], 1)
	main._ui._open_pause()
	Party.leave()
	assert_true(get_tree().paused, "alone again, so the open menu holds the world")
	main._ui.close_all()
	assert_false(get_tree().paused)
