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
	Party.changed.connect(refresh)


func refresh() -> void:
	rebuild(_list, _fill)


func _fill() -> void:
	if TestBench.active(Game.hero):
		_list.add_child(UiTheme.wrapped(TestBench.NO_WOOD + ", alone or with friends. Its treasure and best times are for heroes who made the whole journey.", 640, 16))
		return
	if Party.together() and not Party.leads():
		_list.add_child(UiTheme.wrapped("%s leads the party and chooses the way. Say that you are ready, then wait for the gate to open." % Party.members.get(Party.leader, PartyWindow.info_of_nobody())["name"], 640, 16))
		_list.add_child(UiTheme.button("Party", ui.open_party))
		return
	for step: Dictionary in DungeonRun.steps():
		var card: PanelContainer = UiTheme.card()
		var line: HBoxContainer = UiTheme.row(10)
		card.add_child(line)
		var text: VBoxContainer = UiTheme.column(0)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(UiTheme.label("%s  ·  level %d%s" % [step["name"], int(step["level"]), "" if step["top"] == step["level"] else " to %d" % int(step["top"])], 18))
		var open: bool = Game.hero.level >= int(step["level"])
		text.add_child(UiTheme.label(_about(step) if open else "Opens at level %d" % int(step["level"]), 14, UiTheme.INK_SOFT))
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
		if open:
			var best: float = Records.best(Game.hero, str(step["id"]), _depth if step["id"] == "endless" else 1, 2 if Party.together() else 1)
			if best > 0.0:
				text.add_child(UiTheme.label("Best time " + Records.clock(best), 14, UiTheme.good()))
		var enter: Button = UiTheme.button("Enter", _enter.bind(str(step["id"])))
		enter.disabled = not open
		line.add_child(enter)
		_list.add_child(card)
	if not Party.together() and Game.hero.level >= int(DungeonRun.steps()[0]["level"]):
		_list.add_child(_day_card())


## The same wood for everybody today, alone and against the clock.
func _day_card() -> PanelContainer:
	var card: PanelContainer = UiTheme.card()
	var line: HBoxContainer = UiTheme.row(10)
	card.add_child(line)
	var text: VBoxContainer = UiTheme.column(0)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(text)
	text.add_child(UiTheme.label("Wood of the Day", 18))
	var time: float = Records.daily_time(Game.hero)
	text.add_child(UiTheme.label("The same for everybody until midnight" if time <= 0.0 else "Your time today: " + Records.clock(time), 14, UiTheme.INK_SOFT if time <= 0.0 else UiTheme.good()))
	line.add_child(UiTheme.button("Enter", func() -> void:
		var world: World = ui.world
		ui.close_all()
		world.enter_dungeon(Records.daily_run(Game.hero))))
	return card


static func _about(step: Dictionary) -> String:
	var text: String = "%d areas and a boss" % int(step["areas"])
	if Party.together() and not Party.friends().is_empty():
		var names: Array = Party.coming(step).map(func(id: int) -> String: return Party.members[id]["name"])
		text += "  ·  " + ("nobody else is ready" if names.is_empty() else "with " + ", ".join(names))
	return text


func _change(by: int) -> void:
	_depth = clampi(_depth + by, 1, DungeonRun.open_depth(Game.hero))
	Sound.play("click")
	refresh()


func _enter(id: String) -> void:
	if Party.together():
		Party.start(id, _depth)
		return
	var world: World = ui.world
	ui.close_all()
	world.enter_dungeon(DungeonRun.create(id, Game.hero.level, _depth, randi()))
