class_name Main
extends Node
## Switches between the title screen and a running world.

var _title: TitleScreen = null
var _world: World = null
var _ui: GameUi = null


func _ready() -> void:
	var hint: TurnHint = TurnHint.new()
	hint.covered.connect(func() -> void:
		if _ui != null:
			_ui.pause_if_playing())
	add_child(hint)
	show_title()


func show_title() -> void:
	Party.leave()
	# Out of the tree at once: a world that ran one more step without its hero crashed the release build.
	for node: Node in [_ui, _world, _title]:
		if node != null:
			remove_child(node)
			node.queue_free()
	# Only now: leaving a party lets the old world pause again for its open menu, which froze the title.
	get_tree().paused = false
	_ui = null
	_world = null
	_title = TitleScreen.new()
	_title.open_at(maxi(Game.slot, 0))
	Game.hero = null
	Game.slot = -1
	_title.start_requested.connect(start_game)
	add_child(_title)
	Sound.music("title")


func start_game(hero: CharacterData, slot: int) -> void:
	if _title != null:
		_title.queue_free()
		_title = null
	Game.begin(hero, slot)
	_world = World.new()
	add_child(_world)
	_ui = GameUi.new()
	_ui.world = _world
	_ui.quit_requested.connect(show_title, CONNECT_DEFERRED)
	add_child(_ui)
	Game.save()
