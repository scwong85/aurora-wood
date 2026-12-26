class_name QuestWindow
extends GameWindow

var _content: VBoxContainer = UiTheme.column(8)


func _build() -> void:
	set_title("Quest Log")
	body.add_child(UiTheme.scroll(_content, Vector2(520, 420)))


func refresh() -> void:
	rebuild(_content, _fill)


func _fill() -> void:
	var hero: CharacterData = Game.hero
	var active: Array[String] = QuestLog.active(hero)
	if active.is_empty():
		_content.add_child(UiTheme.wrapped("No active quests. Look for a yellow ! above a villager.", 480, 15, UiTheme.INK_SOFT))
	for id: String in active:
		var quest: Dictionary = DB.quests[id]
		var frame: PanelContainer = UiTheme.card()
		var text: VBoxContainer = UiTheme.column(3)
		text.add_child(UiTheme.label(str(quest["name"]), 18))
		text.add_child(UiTheme.wrapped(str(quest["desc"]), 460, 14))
		for i: int in (quest["objectives"] as Array).size():
			text.add_child(objective_label(hero, id, i, 15))
		if QuestLog.is_complete(hero, id):
			text.add_child(UiTheme.label("Return to " + str(DB.npcs[quest["turn_in"]]["name"]), 15, UiTheme.good()))
		frame.add_child(text)
		_content.add_child(frame)
	var done: PackedStringArray = []
	for id: String in hero.quests:
		if QuestLog.state(hero, id) == "done" and DB.quests.has(id):
			done.append(str(DB.quests[id]["name"]))
	if not done.is_empty():
		var shown: bool = Settings.get_value("show_done_quests")
		var head: HBoxContainer = UiTheme.row(10)
		var title: Label = UiTheme.label("Completed (%d)" % done.size(), 17)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(title)
		head.add_child(UiTheme.button("Hide" if shown else "Show", func() -> void:
			Settings.set_value("show_done_quests", not shown)
			refresh(), 80))
		_content.add_child(head)
		if shown:
			_content.add_child(UiTheme.wrapped(", ".join(done), 480, 14, UiTheme.INK_SOFT))


static func objective_label(hero: CharacterData, id: String, index: int, size: int) -> Label:
	var goal: Dictionary = DB.quests[id]["objectives"][index]
	var have: int = QuestLog.progress_of(hero, id, index)
	var need: int = int(goal.get("count", 1))
	return UiTheme.label("%s  %d/%d" % [QuestLog.objective_text(goal), have, need], size, UiTheme.good() if have >= need else UiTheme.INK)
