class_name Hud
extends Control
## Always-visible overlay: vitals, hotbar, minimap, quest tracker, boss bar and toasts.

const TOAST_LIMIT: int = 6
const TRACKED: int = 4
const GAIN_TIME: float = 2.4

var ui: GameUi = null
var _hp: StatBar = StatBar.new(Color("e8574a"), Vector2(240, 24))
var _mp: StatBar = StatBar.new(Color("4f8fe8"), Vector2(240, 24))
var _hotbar: HBoxContainer = UiTheme.row(5)
var _exp: StatBar = StatBar.new(Color("f2c14b"), Vector2(400, 16))
var _name: Label = UiTheme.label("", 18, UiTheme.CREAM, true)
var _status: HBoxContainer = UiTheme.row(4)
var _skills: Array[SlotButton] = []
var _items: Array[SlotButton] = []
var _ride: SlotButton = SlotButton.new(50)
var _gain: Label = UiTheme.label("", 20, Color("ffe07a"), true)
var _gained: int = 0
var _gain_time: float = 0.0
var _toasts: VBoxContainer = UiTheme.column(2)
var _tracker: VBoxContainer = UiTheme.column(2)
var _map_frame: PanelContainer = UiTheme.card()
var _map_name: Label = UiTheme.label("", 15)
var _boss: VBoxContainer = UiTheme.column(2)
var _boss_name: Label = UiTheme.label("", 20, UiTheme.CREAM, true)
var _boss_bar: StatBar = StatBar.new(Color("c0392b"), Vector2(560, 22))
var _course: Label = UiTheme.label("", 24, UiTheme.CREAM, true)
var _task: Label = UiTheme.label("", 28, Color("ffc27a"), true)
var _task_time: float = 0.0
var _prompt: Label = UiTheme.label("", 16, UiTheme.CREAM, true)
var _friends: VBoxContainer = UiTheme.column(3)
var _alerts: VBoxContainer = UiTheme.column(4)
var _fps: Label = UiTheme.label("", 14, UiTheme.CREAM, true)
var _status_key: String = ""


func _ready() -> void:
	Events.goals_changed.connect(_refresh_alerts)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_vitals()
	_build_hotbar()
	_build_corner()
	_build_boss()
	_toasts.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(_toasts)
	add_child(_gain)
	_prompt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -160
	_prompt.offset_bottom = -136
	_prompt.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_prompt)
	Events.toast.connect(_toast)
	Events.ultimate_cast.connect(func(id: String) -> void: add_child(CutIn.create(DB.skills[id])))
	Events.exp_gained.connect(_show_gain)
	Events.map_changed.connect(func(_id: String) -> void:
		_refresh_map()
		refresh())
	for signal_ref: Signal in [Events.quests_changed, Events.inventory_changed, Events.hotkeys_changed, Events.skills_changed, Events.stats_changed, Events.settings_changed]:
		signal_ref.connect(refresh)
	Events.input_device_changed.connect(func(_pad: bool) -> void: refresh())
	_refresh_map()
	refresh()


func _build_vitals() -> void:
	var column: VBoxContainer = UiTheme.column(4)
	column.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 16)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	for node: Control in [_name, _hp, _mp, LineGauge.new(), _friends, _status, _alerts, _fps]:
		column.add_child(node)
	add_child(column)


func _build_hotbar() -> void:
	var column: VBoxContainer = UiTheme.column(5)
	column.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 10)
	column.grow_horizontal = GROW_DIRECTION_BOTH
	column.grow_vertical = GROW_DIRECTION_BEGIN
	var line: HBoxContainer = _hotbar
	column.add_child(line)
	for i: int in CharacterData.SKILL_SLOTS:
		var slot: SlotButton = _hot_slot("skill", func(id: String) -> void: SkillsWindow.assign_skill(i, id))
		_skills.append(slot)
		line.add_child(slot)
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = 14
	line.add_child(gap)
	for i: int in CharacterData.ITEM_SLOTS:
		var slot: SlotButton = _hot_slot("item", func(id: String) -> void:
			Game.hero.item_keys[i] = id
			Events.hotkeys_changed.emit())
		slot.pressed.connect(func() -> void:
			if Game.hero.item_keys[i] != "":
				Game.use_item(Game.hero.item_keys[i]))
		_items.append(slot)
		line.add_child(slot)
	_ride.focus_mode = FOCUS_NONE
	_ride.pressed.connect(func() -> void:
		if Game.world.course == null and not Game.world.input_locked():
			Game.player.toggle_mount())
	line.add_child(_ride)
	_exp.trails = false
	_exp.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_child(_exp)
	add_child(column)


func _hot_slot(kind: String, on_drop: Callable) -> SlotButton:
	var slot: SlotButton = SlotButton.new(50)
	slot.focus_mode = FOCUS_NONE
	slot.accepts = kind
	slot.on_drop = on_drop
	return slot


func _build_corner() -> void:
	var column: VBoxContainer = UiTheme.column(6)
	column.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 14)
	column.grow_horizontal = GROW_DIRECTION_BEGIN
	column.mouse_filter = MOUSE_FILTER_IGNORE
	var inner: VBoxContainer = UiTheme.column(2)
	inner.add_child(_map_name)
	inner.add_child(Minimap.new())
	_map_frame.add_child(inner)
	column.add_child(_map_frame)
	column.add_child(_tracker)
	add_child(column)


func _build_boss() -> void:
	_boss.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 14)
	_boss.grow_horizontal = GROW_DIRECTION_BOTH
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_name)
	_boss.add_child(_boss_bar)
	_boss.visible = false
	add_child(_boss)
	_course.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 14)
	_course.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_course)
	_task.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 14)
	_task.grow_horizontal = GROW_DIRECTION_BOTH
	_task.offset_top = 126.0
	_task.visible = false
	add_child(_task)
	Events.task_given.connect(func(text: String) -> void:
		_task.text = text
		_task_time = 3.6)
	Events.map_changed.connect(func(_id: String) -> void: _task_time = 0.0)


## Touch buttons replace the hotbar and need the right side, so messages move to the left.
func _arrange() -> void:
	var touch: bool = Settings.touch_active()
	_hotbar.visible = not touch
	_toasts.set_anchors_preset(PRESET_BOTTOM_LEFT if touch else PRESET_BOTTOM_RIGHT)
	_toasts.grow_horizontal = GROW_DIRECTION_END if touch else GROW_DIRECTION_BEGIN
	_toasts.offset_left = 20.0 if touch else -16.0
	_toasts.offset_right = _toasts.offset_left
	_toasts.offset_bottom = -330.0 if touch else -128.0
	_toasts.offset_top = _toasts.offset_bottom
	# On touch the EXP of a kill stands beside its bar, on the side of the stick, where no button is.
	var swapped: bool = Settings.get_value("touch_swap")
	_gain.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_gain.grow_horizontal = GROW_DIRECTION_END if swapped else GROW_DIRECTION_BEGIN
	_gain.offset_left = 214.0 if swapped else -214.0
	_gain.offset_right = _gain.offset_left
	_gain.grow_vertical = GROW_DIRECTION_BEGIN
	_gain.offset_bottom = -4.0
	_gain.offset_top = -4.0
	var tall: float = maxf(1.0, UiTheme.wide(1.0))
	_hp.custom_minimum_size.y = 24.0 * tall
	_mp.custom_minimum_size.y = 24.0 * tall
	_exp.custom_minimum_size.y = 16.0 * tall
	var safe: bool = Settings.get_value("safe_colors")
	_hp.fill = Color("d55e00") if safe else Color("e8574a")
	_mp.fill = Color("0072b2") if safe else Color("4f8fe8")


func _refresh_map() -> void:
	_map_name.text = str(DB.maps[Game.hero.map_id]["name"])


func refresh() -> void:
	if Game.hero == null:
		return
	var hero: CharacterData = Game.hero
	_arrange()
	_map_frame.visible = Settings.get_value("minimap")
	_name.text = "Lv %d  %s" % [hero.level, hero.name]
	for i: int in _skills.size():
		var id: String = hero.skill_keys[i]
		if id == "":
			_skills[i].show_icon("", Color.WHITE)
			_skills[i].tooltip_text = "Empty skill slot"
		else:
			_skills[i].show_skill(DB.skills[id])
			_skills[i].tooltip_text = str(DB.skills[id]["name"])
		_skills[i].set_hint(Settings.glyph("skill_%d" % (i + 1)))
	for i: int in _items.size():
		var id: String = hero.item_keys[i]
		if id == "":
			_items[i].show_icon("", Color.WHITE)
		else:
			var count: int = hero.inventory.count(id)
			_items[i].show_icon(str(DB.item(id)["icon"]), Color(str(DB.item(id)["tint"])), str(count))
			_items[i].modulate.a = 1.0 if count > 0 else 0.5
		_items[i].tooltip_text = "Empty item slot" if id == "" else DB.item_name(id)
		_items[i].set_hint(Settings.glyph("item_%d" % (i + 1)))
	var mount: String = Player.mount_item()
	_ride.visible = hero.inventory.count(mount) > 0 and (Game.world == null or Game.world.course == null)
	_ride.show_icon(str(DB.item(mount)["icon"]), Color(str(DB.item(mount)["tint"])))
	_ride.set_hint(Settings.glyph("mount"))
	_ride.tooltip_text = "Ride or dismount"
	_refresh_tracker()
	_refresh_alerts()


func _refresh_tracker() -> void:
	UiTheme.clear(_tracker)
	# Finished quests first, then the newest, so an old one never hides what the hero just took on.
	var ids: Array[String] = QuestLog.active(Game.hero)
	ids.reverse()
	var ready: Array = ids.filter(func(id: String) -> bool: return QuestLog.is_complete(Game.hero, id))
	var shown: Array = ready + ids.filter(func(id: String) -> bool: return id not in ready)
	for id: String in shown.slice(0, TRACKED):
		var quest: Dictionary = DB.quests[id]
		_tracker.add_child(_right(UiTheme.label(str(quest["name"]), 15, Color("ffe58a"), true)))
		if QuestLog.is_complete(Game.hero, id):
			_tracker.add_child(_right(UiTheme.label("Return to " + str(DB.npcs[quest["turn_in"]]["name"]), 14, Color("a8f09a"), true)))
			continue
		for i: int in (quest["objectives"] as Array).size():
			var line: Label = QuestWindow.objective_label(Game.hero, id, i, 14)
			line.add_theme_color_override("font_color", UiTheme.CREAM)
			line.add_theme_color_override("font_outline_color", Color("3a2a22"))
			line.add_theme_constant_override("outline_size", 6)
			_tracker.add_child(_right(line))
	if shown.size() > TRACKED:
		var key: String = Settings.glyph("menu_quests")
		_tracker.add_child(_right(UiTheme.label("and %d more%s" % [shown.size() - TRACKED, "" if key == "" else "  [%s]" % key], 14, UiTheme.CREAM, true)))


static func _right(node: Label) -> Label:
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return node


## Reminders for unspent points, so new players find the stat and skill windows.
func _refresh_alerts() -> void:
	UiTheme.clear(_alerts)
	var lines: PackedStringArray = []
	if Game.hero.ap > 0:
		lines.append("%d ability points  [%s]" % [Game.hero.ap, Settings.glyph("menu_stats")] if Settings.glyph("menu_stats") != "" else "%d ability points" % Game.hero.ap)
	var points: int = 0
	for job: String in Game.hero.class_chain():
		for skill: Dictionary in DB.skills_for(job):
			if Game.hero.can_learn(skill["id"]):
				points += Game.hero.skill_points_for(skill)
				break
	if points > 0:
		lines.append("%d skill points  [%s]" % [points, Settings.glyph("menu_skills")] if Settings.glyph("menu_skills") != "" else "%d skill points" % points)
	var rewards: int = Deeds.waiting(Game.hero)
	if rewards > 0:
		lines.append("%d %s  [%s]" % [rewards, "reward" if rewards == 1 else "rewards", Settings.glyph("menu_goals")] if Settings.glyph("menu_goals") != "" else "%d %s in Goals" % [rewards, "reward" if rewards == 1 else "rewards"])
	for line: String in lines:
		_alerts.add_child(UiTheme.label(line, 15, Color("c9f0a8"), true))


## EXP just earned. On touch, kills in quick succession add up to one number.
func _show_gain(amount: int) -> void:
	if not Settings.touch_active():
		_toast("+%d EXP" % amount, Color("ffe58a"))
		return
	_gained = amount + (_gained if _gain_time > 0.0 else 0)
	_gain_time = GAIN_TIME
	_gain.text = "+%s EXP" % String.num_int64(_gained) if _gained < 1000000 else "+%.2f M EXP" % (_gained / 1000000.0)


func _process(delta: float) -> void:
	_gain_time = maxf(0.0, _gain_time - delta)
	_gain.visible = _gain_time > 0.0 and Settings.touch_active()
	_gain.modulate.a = clampf(_gain_time * 2.0, 0.0, 1.0)
	_task_time -= delta
	_task.visible = _task_time > 0.0
	_task.modulate.a = clampf(_task_time * 2.0, 0.0, 1.0)
	if Game.hero == null or Game.player == null or Game.world == null:
		return
	var hero: CharacterData = Game.hero
	var total: Dictionary = Game.stats()
	_hp.set_value(hero.hp, float(total["max_hp"]), "HP  %d / %d" % [hero.hp, int(total["max_hp"])])
	_mp.set_value(hero.mp, float(total["max_mp"]), "MP  %d / %d" % [hero.mp, int(total["max_mp"])])
	if hero.level >= DB.level_cap():
		_exp.set_value(1, 1, "MAX LEVEL")
	else:
		_exp.set_value(hero.exp_points, hero.exp_needed(), "EXP %.1f%%" % (100.0 * hero.exp_points / hero.exp_needed()))
	for i: int in _skills.size():
		var id: String = hero.skill_keys[i]
		var left: float = float(Game.player.cooldowns.get(id, 0.0))
		var whole: float = Scaling.value(DB.skills[id].get("cooldown"), maxi(1, hero.skill_level(id))) if id != "" else 1.0
		_skills[i].dim(clampf(left / maxf(0.1, whole), 0.0, 1.0))
	_update_status()
	_fps.visible = Settings.get_value("show_fps")
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	var boss: Monster = Game.world.boss()
	_boss.visible = boss != null
	if boss != null:
		_boss_name.text = "%s, %s" % [boss.def["name"], boss.def["title"]]
		_boss_bar.set_value(boss.hp, float(boss.def["hp"]), "%d%%" % ceili(100.0 * boss.hp / float(boss.def["hp"])))
	_show_friends()
	var course: Course = Game.world.course
	var area: DungeonArea = Game.world.area
	_course.visible = course != null or area != null
	_course.offset_top = 14.0 if boss == null else 78.0
	if area != null:
		_course.text = "%s  ·  %s  ·  %d revives  ·  %s%s" % [Game.world.map.def["name"],
			"Gate open" if area.open and not area.run.cleared else "Cleared" if area.run.cleared else "%d left" % area.left(), area.run.revives, area.run.clock(),
			"  ·  moving on in %d" % ceili(Game.world.shared_run().countdown) if Game.world.shared_run() != null and Game.world.shared_run().countdown >= 0.0 else ""]
		_course.add_theme_color_override("font_color", Color("ffe07a") if area.open else UiTheme.CREAM)
	if course != null:
		_course.text = course.status_text()
		_course.add_theme_color_override("font_color", Color("ffe07a") if course.finished else UiTheme.CREAM)
	var near: Node2D = Game.world.interactable_near(Game.player.global_position)
	_prompt.text = "" if near == null or Settings.touch_active() or Game.world.input_locked() or Game.player.is_climbing() else "[%s] %s" % [
		Settings.glyph("move_up"), World.prompt_for(near)]


## Name and health of friends, or where they are.
func _show_friends() -> void:
	var shared: SharedMap = Game.world.shared
	var ids: Array = [] if shared == null else Game.world.shared_run().others if Game.world.shared_run() != null else Party.friends()
	while _friends.get_child_count() > ids.size():
		_friends.remove_child(_friends.get_child(-1))
	while _friends.get_child_count() < ids.size():
		_friends.add_child(StatBar.new(Color("6fbf8a"), Vector2(190, 18)))
	for i: int in ids.size():
		var friend: Ally = shared.ally(ids[i])
		var info: Dictionary = Party.members.get(ids[i], {})
		var bar: StatBar = _friends.get_child(i)
		bar.set_value(friend.health if friend != null else 0.0, 1.0, "%s  Lv %d%s" % [info.get("name", ""), int(info.get("level", 1)),
			"  ·  " + Party.where(ids[i]) if friend == null else "  down" if friend.dead else ""])


func _update_status() -> void:
	var entries: Array[Array] = []
	for id: String in Game.player.status.active:
		entries.append([str(DB.statuses[id]["name"]), float(Game.player.status.active[id]["time"]), Color(str(DB.statuses[id]["color"]))])
	for id: String in Game.hero.buffs:
		var def: Dictionary = DB.skills[id] if DB.skills.has(id) else DB.item(id)
		entries.append([str(def["name"]), float(Game.hero.buffs[id]["time"]), Color(str(def["tint"]))])
	var key: String = ""
	for entry: Array in entries:
		key += "%s %d;" % [entry[0], ceili(entry[1])]
	if key == _status_key:
		return
	_status_key = key
	UiTheme.clear(_status)
	for entry: Array in entries:
		_status.add_child(UiTheme.label("%s %ds" % [entry[0], ceili(entry[1])], 14, entry[2], true))


func _toast(text: String, color: Color) -> void:
	while _toasts.get_child_count() >= TOAST_LIMIT:
		var oldest: Node = _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	var line: Label = UiTheme.label(text, 16, color, true)
	if not Settings.touch_active():
		_right(line)
	_toasts.add_child(line)
	var tween: Tween = line.create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(line, "modulate:a", 0.0, 0.6)
	tween.tween_callback(line.queue_free)
