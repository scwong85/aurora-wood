class_name DialogueWindow
extends PanelContainer
## Portrait, typed text and choice buttons for one NPC.

signal closed

const TYPE_SPEED: float = 55.0

var ui: GameUi = null
var npc_id: String = ""
var _text: Label = UiTheme.wrapped("", 620, 18)
var _choices: HFlowContainer = HFlowContainer.new()
var _shown: float = 0.0


func _ready() -> void:
	var npc: Dictionary = DB.npcs[npc_id]
	var line: HBoxContainer = UiTheme.row(18)
	add_child(line)
	var frame: PanelContainer = UiTheme.card()
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(130, 150)
	holder.clip_contents = true
	var doll: PaperDoll = PaperDoll.new()
	doll.dress(npc["look"], npc["look"])
	doll.scale = Vector2(2.7, 2.7)
	doll.position = Vector2(60, 200)
	holder.add_child(doll)
	frame.add_child(holder)
	line.add_child(frame)
	var side: VBoxContainer = UiTheme.column(8)
	side.add_child(UiTheme.label("%s  ·  %s" % [npc["name"], npc["role"]], 20))
	_text.custom_minimum_size.y = 84
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	side.add_child(_text)
	_choices.custom_minimum_size.x = 620
	_choices.add_theme_constant_override("h_separation", 8)
	_choices.add_theme_constant_override("v_separation", 6)
	side.add_child(_choices)
	line.add_child(side)
	_main_menu()
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 24)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BEGIN


func refresh() -> void:
	pass


func _process(delta: float) -> void:
	_shown += delta * TYPE_SPEED
	_text.visible_characters = -1 if Settings.get_value("instant_dialogue") else int(_shown)


func _say(text: String, options: Array) -> void:
	_text.text = text
	_shown = 0.0
	UiTheme.clear(_choices)
	for option: Array in options:
		_choices.add_child(UiTheme.button(str(option[0]), option[1]))
	UiTheme.focus_first(_choices)


func _main_menu() -> void:
	var npc: Dictionary = DB.npcs[npc_id]
	var hero: CharacterData = Game.hero
	var options: Array = []
	var offers: Array = []
	for id: String in DB.quests:
		var quest: Dictionary = DB.quests[id]
		if quest["turn_in"] == npc_id and QuestLog.is_complete(hero, id):
			options.append(["? " + str(quest["name"]), _finish_quest.bind(id)])
		elif quest["giver"] == npc_id and QuestLog.is_available(hero, id):
			offers.append(["! " + str(quest["name"]), _offer_quest.bind(id)])
	options.append_array(offers)
	if npc.has("shop"):
		options.append(["Shop", func() -> void: ui.open_shop(npc_id)])
	for service: String in npc.get("services", []):
		if service == "job":
			if hero.tier() < JobWindow.TRIALS.size() and JobWindow.locked_reason() == "":
				options.append([["Choose a class", "Choose a second job", "Take the third job", "Take the fourth job"][hero.tier()], ui.open_job])
			elif hero.tier() in [1, 2, 3]:
				options.append([["About second jobs", "About the third job", "About the fourth job"][hero.tier() - 1], ui.open_job])
		elif service == "travel":
			options.append(["Take the wagon", _offer_travel])
		elif service == "respec":
			options.append(["Start over", _offer_respec])
		elif service == "storage":
			options.append(["Open the trunk", ui.open_storage])
		elif service == "dungeon":
			options.append(["Enter the Shifting Wood", ui.open_dungeon])
			options.append(["Play with friends", ui.open_party])
		elif service == "craft":
			options.append(["Use the workbench", ui.open_crafting])
		elif service == "style":
			options.append(["A new look", ui.open_stylist])
			options.append(["Costumes", ui.open_wardrobe.bind(true)])
		elif service == "course":
			options.append(["Best times", _tell_times])
			options.append(["Back to the first step", _restart_course])
	options.append(["Goodbye", func() -> void: closed.emit()])
	var lines: Array = npc["touch_lines"] if Settings.touch_active() and npc.has("touch_lines") else npc["lines"]
	var text: String = str(lines[Game.rng.randi_range(0, lines.size() - 1)])
	if hero.quests.is_empty() and npc_id == "elder_maren":
		text = str(lines[0]) + " " + str(lines[1])
	_say(text, options)


func _tell_times() -> void:
	var course: Course = Game.world.course
	_say("Silver is %s, gold is %s. %s" % [Course.clock(float(course.def["silver"])), Course.clock(float(course.def["gold"])),
		"You have not rung the bell yet." if Course.best() <= 0.0 else "Your best is %s." % Course.clock(Course.best())],
		[["Thanks", _main_menu]])


func _restart_course() -> void:
	closed.emit()
	Game.world.course.restart()


func _offer_quest(id: String) -> void:
	var quest: Dictionary = DB.quests[id]
	var rewards: Dictionary = quest["rewards"]
	var gifts: PackedStringArray = ["%d EXP" % int(rewards["exp"]), "%d coins" % int(rewards["coins"])]
	for reward: Dictionary in QuestLog.reward_items(Game.hero, id):
		var qty: int = int(reward.get("qty", 1))
		gifts.append(DB.item_name(str(reward["id"])) + ("" if qty == 1 else " x%d" % qty))
	if rewards.has("expand"):
		gifts.append("a bigger bag")
	_say("%s\n(%s)" % [quest["desc"], ", ".join(gifts)], [
		["Accept", func() -> void:
			QuestLog.accept(Game.hero, id)
			Sound.play("quest")
			Game.toast("New quest: " + str(quest["name"]), Color("ffe07a"))
			if (quest["objectives"] as Array).any(func(goal: Dictionary) -> bool: return goal["type"] == "visit" and goal["target"] == Game.hero.map_id):
				QuestLog.record(Game.hero, "visit", Game.hero.map_id)
			Events.quests_changed.emit()
			_main_menu()],
		["Not now", _main_menu],
	])


func _finish_quest(id: String) -> void:
	if Game.turn_in_quest(id):
		_say(str(DB.quests[id]["done_text"]), [["Thank you", _main_menu]])


func _offer_travel() -> void:
	var cost: int = Game.travel_cost()
	var options: Array = []
	for town: String in Game.hero.flags.get("towns", []):
		if town != Game.hero.map_id and DB.maps.has(town):
			options.append([str(DB.maps[town]["name"]), _ride.bind(town)])
	if options.is_empty():
		_say("I only drive to towns you have already found on foot. Come back when you have seen more of the world.", [["All right", _main_menu]])
		return
	options.append(["Stay here", _main_menu])
	_say("Hop on! Any town you have visited, %d coins a ride. Where to?" % cost, options)


func _ride(town: String) -> void:
	if Game.hero.coins < Game.travel_cost():
		_say("The mule does not run on promises. Come back with %d coins." % Game.travel_cost(), [["All right", _main_menu]])
		return
	Game.hero.coins -= Game.travel_cost()
	Events.inventory_changed.emit()
	closed.emit()
	Game.record_quest("do", "wagon")
	Game.world.travel(town, "")


func _offer_respec() -> void:
	match Game.rules.respec:
		"npc":
			var cost: int = Game.respec_cost()
			_say("I can untangle every point you have spent, for %d coins. Shall we begin again?" % cost, [
				["Pay %d coins" % cost, func() -> void:
					if Game.hero.coins < cost:
						_say("You are a little short. Come back when your purse is heavier.", [["All right", _main_menu]])
						return
					Game.hero.coins -= cost
					Game.respec()
					Events.inventory_changed.emit()
					_main_menu()],
				["Not today", _main_menu],
			])
		"tonic":
			_say("In this life, only a Mirror Tonic can undo your choices. Pim sells them, if you can bear the price.", [["I see", _main_menu]])
		_:
			_say("The path you chose is carved in stone. Walk it proudly.", [["I will", _main_menu]])
