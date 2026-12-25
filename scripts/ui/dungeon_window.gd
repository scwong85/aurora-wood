class_name DungeonWindow
extends GameWindow
## Somni's gate: choose how far into the Shifting Wood to go.

var _depth: int = 1
var _list: VBoxContainer = UiTheme.column(8)


func _build() -> void:
	set_title("The Shifting Wood")
	_depth = DungeonRun.open_depth(Game.hero)
	body.add_child(UiTheme.wrapped("The paths are new every time you enter. Clear each area to open its gate, then face what waits at the end. " \
		+ "Falling costs a revive and nothing else. When they run out, the wood sends you home with whatever you picked up.", 640, 15, UiTheme.INK_SOFT))
	body.add_child(_list)


func refresh() -> void:
	rebuild(_list, _fill)


func _fill() -> void:
	for step: Dictionary in DungeonRun.steps():
		var card: PanelContainer = UiTheme.card()
		var line: HBoxContainer = UiTheme.row(10)
		card.add_child(line)
		var text: VBoxContainer = UiTheme.column(0)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(UiTheme.label("%s  ·  level %d%s" % [step["name"], int(step["level"]), "" if step["top"] == step["level"] else " to %d" % int(step["top"])], 18))
		var open: bool = Game.hero.level >= int(step["level"])
		text.add_child(UiTheme.label("%d areas and a boss" % int(step["areas"]) if open else "Opens at level %d" % int(step["level"]), 14, UiTheme.INK_SOFT))
		line.add_child(text)
		if step["id"] == "endless" and open:
			var top: int = DungeonRun.open_depth(Game.hero)
			var less: Button = UiTheme.button("-", _change.bind(-1))
			less.disabled = _depth <= 1
			line.add_child(less)
			line.add_child(UiTheme.label("Depth %d of %d" % [_depth, top], 16))
			var more: Button = UiTheme.button("+", _change.bind(1))
			more.disabled = _depth >= top
			line.add_child(more)
		var enter: Button = UiTheme.button("Enter", _enter.bind(str(step["id"])))
		enter.disabled = not open
		line.add_child(enter)
		_list.add_child(card)


func _change(by: int) -> void:
	_depth = clampi(_depth + by, 1, DungeonRun.open_depth(Game.hero))
	Sound.play("click")
	refresh()


func _enter(id: String) -> void:
	var world: World = ui.world
	ui.close_all()
	world.enter_dungeon(DungeonRun.create(id, Game.hero.level, _depth, randi()))
