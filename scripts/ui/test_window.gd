class_name TestWindow
extends GameWindow
## Build switcher and shortcuts, only offered to test heroes.

const PRESETS: Array[int] = [10, 30, 60, 90, 100]

var _class: String = ""
var _level: int = 1
var _spend: bool = true
var _gear: bool = true
var _class_gear: bool = false
var _build_box: VBoxContainer = UiTheme.column(6)
var _tools_box: VBoxContainer = UiTheme.column(6)


func _build() -> void:
	set_title("Test Tools  ·  version %s, levels 1 to %d" % [ProjectSettings.get_setting("application/config/version"), DB.level_cap()])
	_class = Game.hero.class_id
	_level = Game.hero.level
	var columns: HBoxContainer = UiTheme.row(16)
	columns.add_child(_build_box)
	columns.add_child(_tools_box)
	body.add_child(columns)
	_fill_tools()


func refresh() -> void:
	rebuild(_build_box, _fill_build)


# --- Build ----------------------------------------------------------------------------------

func _fill_build() -> void:
	var now: String = "Now: level %d %s" % [Game.hero.level, Game.hero.class_def()["name"]]
	if _level != Game.hero.level or _class != Game.hero.class_id:
		_build_box.add_child(UiTheme.label(now + ".  Not changed yet: press Become at the bottom.", 16, Color("b0432f")))
	else:
		_build_box.add_child(UiTheme.label(now, 16, UiTheme.INK_SOFT))
	var line: HBoxContainer = UiTheme.row(6)
	for step: int in [-10, -1]:
		line.add_child(UiTheme.button(str(step), _set_level.bind(_level + step), 52))
	var shown: Label = UiTheme.label("Level %d" % _level, 20)
	shown.custom_minimum_size.x = 100
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(shown)
	for step: int in [1, 10]:
		line.add_child(UiTheme.button("+%d" % step, _set_level.bind(_level + step), 52))
	for preset: int in PRESETS:
		line.add_child(UiTheme.button("Lv %d" % preset, _set_level.bind(preset), 58))
	_build_box.add_child(line)
	for first: String in DB.classes:
		if int(DB.classes[first]["tier"]) != 1:
			continue
		var group: HBoxContainer = UiTheme.row(6)
		var start: VBoxContainer = UiTheme.column(2)
		start.add_child(_class_button(first))
		if first == "vanguard":
			start.add_child(_class_button("novice"))
		group.add_child(start)
		for second: String in _next_jobs(first):
			if int(DB.classes[second]["tier"]) != 2:
				continue
			# A second job and the jobs it leads to share a column.
			var branch: VBoxContainer = UiTheme.column(2)
			branch.add_child(_class_button(second))
			for third: String in _next_jobs(second):
				branch.add_child(_class_button(third))
				for fourth: String in _next_jobs(third):
					branch.add_child(_class_button(fourth))
			group.add_child(branch)
		_build_box.add_child(group)
	var choices: HBoxContainer = UiTheme.row(16)
	_build_box.add_child(choices)
	choices.add_child(_check("Spend ability and skill points", _spend, func(on: bool) -> void: _spend = on))
	choices.add_child(_check("Wear shop gear for the level", _gear, func(on: bool) -> void: _gear = on))
	choices.add_child(_check("Wear the class set (level 100)", _class_gear, func(on: bool) -> void: _class_gear = on))
	_build_box.add_child(UiTheme.button("Become a level %d %s" % [_level, DB.classes[_class]["name"]], _apply))
	_build_box.add_child(UiTheme.wrapped("Resets level, points, skills and, if chosen, what you wear.", 560, 14, UiTheme.INK_SOFT))


static func _next_jobs(id: String) -> Array:
	return DB.classes.keys().filter(func(other: String) -> bool: return DB.classes[other]["from"] == id)


func _class_button(id: String) -> Button:
	var button: Button = UiTheme.button(str(DB.classes[id]["name"]), _set_class.bind(id), 132)
	button.custom_minimum_size.y = 30
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box: StyleBox = UiTheme.shared().get_stylebox(state, "Button").duplicate()
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		button.add_theme_stylebox_override(state, box)
	button.toggle_mode = true
	button.set_pressed_no_signal(id == _class)
	return button


func _check(text: String, on: bool, action: Callable) -> CheckButton:
	var check: CheckButton = CheckButton.new()
	check.text = text
	check.button_pressed = on
	check.toggled.connect(action)
	return check


func _set_level(level: int) -> void:
	_level = clampi(level, TestBench.minimum_level(_class), DB.level_cap())
	refresh()


func _set_class(id: String) -> void:
	_class = id
	_set_level(_level)


func _apply() -> void:
	TestBench.rebuild(Game.hero, _class, _level, _spend, _gear)
	if _class_gear:
		TestBench.wear_class_set(Game.hero)
	Sound.play("level_up")
	_changed("You are now a level %d %s" % [Game.hero.level, Game.hero.class_def()["name"]])


# --- Shortcuts --------------------------------------------------------------------------------

func _fill_tools() -> void:
	var levels: HBoxContainer = UiTheme.row(6)
	for amount: int in [1, 5]:
		levels.add_child(UiTheme.button("Level up" if amount == 1 else "+%d levels" % amount, _level_up.bind(amount), 137))
	_tools_box.add_child(UiTheme.label("Keep this build and", 16, UiTheme.INK_SOFT))
	_tools_box.add_child(levels)
	_tools_box.add_child(UiTheme.button("Refund all points", Game.respec))
	_tools_box.add_child(UiTheme.button("Heal, 1,000,000 coins, %d potions" % TestBench.BOTTLES, func() -> void:
		TestBench.supply(Game.hero)
		Game.hero.full_heal()
		_changed("Stocked up")))
	_tools_box.add_child(_check("Never faint", bool(Game.hero.flags.get(TestBench.NO_FAINT, false)),
		func(on: bool) -> void: Game.hero.flags[TestBench.NO_FAINT] = on))
	_tools_box.add_child(UiTheme.label("Go to (bosses return at once)", 16, UiTheme.INK_SOFT))
	var places: VBoxContainer = UiTheme.column(4)
	for id: String in _maps_by_level():
		var button: Button = UiTheme.button(_place_name(id), _go.bind(id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		places.add_child(button)
	_tools_box.add_child(UiTheme.scroll(places, Vector2(290, 250)))


func _level_up(amount: int) -> void:
	var gained: int = TestBench.add_levels(Game.hero, amount)
	if gained == 0:
		Game.toast("Already at the level cap")
		return
	Events.level_up.emit(Game.hero.level)
	_set_level(Game.hero.level)
	_changed("Level %d" % Game.hero.level)


func _changed(message: String) -> void:
	for signal_ref: Signal in [Events.stats_changed, Events.skills_changed, Events.inventory_changed, Events.hotkeys_changed, Events.quests_changed]:
		signal_ref.emit()
	Game.toast(message, Color("ffe07a"))
	Game.save()


## Highest monster level on a map, or 0 for towns.
static func _danger(id: String) -> int:
	var top: int = 0
	for spawn: Dictionary in DB.maps[id]["spawns"]:
		top = maxi(top, int(DB.monsters[spawn["monster"]]["level"]))
	return top


static func _maps_by_level() -> Array:
	var ids: Array = MapWindow.places().map(func(map: Dictionary) -> String: return str(map["id"]))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return [_danger(a), str(DB.maps[a]["name"])] < [_danger(b), str(DB.maps[b]["name"])])
	return ids


static func _place_name(id: String) -> String:
	var danger: int = _danger(id)
	return str(DB.maps[id]["name"]) + ("" if danger == 0 else "  ·  Lv %d" % danger)


func _go(id: String) -> void:
	TestBench.wake_bosses(Game.hero)
	var world: World = ui.world
	closed.emit()
	world.travel(id, "")
