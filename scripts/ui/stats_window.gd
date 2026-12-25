class_name StatsWindow
extends GameWindow
## Ability points and derived stats.

var _content: VBoxContainer = UiTheme.column(8)


func _build() -> void:
	set_title("Stats")
	body.add_child(_content)


func refresh() -> void:
	rebuild(_content, _fill)


func _fill() -> void:
	var hero: CharacterData = Game.hero
	var total: Dictionary = Game.stats()
	_content.add_child(UiTheme.label("%s  ·  Level %d %s  ·  %s" % [hero.name, hero.level, hero.class_def()["name"], Game.rules.display_name], 16))
	_content.add_child(UiTheme.label("Ability points: %d" % hero.ap, 18, UiTheme.good() if hero.ap > 0 else UiTheme.INK))
	for stat: String in CharacterData.STATS:
		var line: HBoxContainer = UiTheme.row()
		var bonus: int = int(total[stat]) - int(hero.stats[stat])
		var name_label: Label = UiTheme.label(stat.to_upper(), 18)
		name_label.custom_minimum_size.x = 60
		line.add_child(name_label)
		var value: Label = UiTheme.label("%d%s" % [int(hero.stats[stat]), "" if bonus == 0 else "  (%+d)" % bonus], 18)
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(value)
		for amount: int in [1, 5]:
			var plus: Button = UiTheme.button("+%d" % amount, _spend.bind(stat, amount), 56)
			plus.disabled = hero.ap < amount
			line.add_child(plus)
		_content.add_child(line)
	var auto: Button = UiTheme.button("Spend for me", _auto)
	auto.disabled = hero.ap == 0
	auto.tooltip_text = "Puts most points into %s and a few into %s." % [str(hero.class_def()["main"]).to_upper(), str(hero.class_def()["secondary"]).to_upper()]
	_content.add_child(auto)
	var frame: PanelContainer = UiTheme.card()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	frame.add_child(grid)
	var rows: Array = [
		["Damage", "%d - %d" % [int(total["dmg_min"]), int(total["dmg_max"])]], ["HP", "%d / %d" % [hero.hp, int(total["max_hp"])]],
		["Weapon Attack", str(int(total["wa"]))], ["MP", "%d / %d" % [hero.mp, int(total["max_mp"])]],
		["Magic Attack", str(int(total["ma"]))], ["Speed", "%d%%" % roundi(float(total["walk"]) / 1.4)],
		["Defense", str(int(total["def"]))], ["Jump", "%d%%" % roundi(float(total["jump_velocity"]) / 5.2)],
		["Magic Defense", str(int(total["mdef"]))], ["Crit Rate", "%d%%" % int(total["crit_rate"])],
		["Accuracy", str(int(total["acc"]))], ["Crit Damage", "+%d%%" % int(total["crit_damage"])],
		["Avoid", str(int(total["avd"]))], ["Mastery", "%d%%" % int(minf(100.0, total["mastery"]))],
	]
	for entry: Array in rows:
		grid.add_child(UiTheme.label(entry[0], 14, UiTheme.INK_SOFT))
		grid.add_child(UiTheme.label(entry[1], 15))
	_content.add_child(frame)


func _spend(stat: String, amount: int) -> void:
	if Game.hero.allocate(stat, amount):
		Game.record_quest("do", "stat")
		Events.stats_changed.emit()


func _auto() -> void:
	Game.hero.auto_assign()
	Game.record_quest("do", "stat")
	Events.stats_changed.emit()
