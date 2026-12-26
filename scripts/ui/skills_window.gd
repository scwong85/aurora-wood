class_name SkillsWindow
extends GameWindow
## Skill tree for each class the hero has been, laid out by prerequisite depth.

const TWICE: int = 450  # the most milliseconds between two clicks on a skill that use it

var _tab: String = ""
var _picked: String = ""
var _picked_at: int = -TWICE
var _refusal: String = ""  # why the skill could not be used
var _tabs: HBoxContainer = UiTheme.row(6)
var _tree: SkillTreeView = SkillTreeView.new()
var _detail: VBoxContainer = UiTheme.column(6)


func _build() -> void:
	set_title("Skills")
	_tab = Game.hero.class_id
	_tabs.add_to_group(PadMenu.TABS)
	body.add_child(_tabs)
	body.add_child(_legend())
	body.add_child(_tree)
	_tree.picked.connect(_pick)
	var frame: PanelContainer = UiTheme.card()
	frame.custom_minimum_size = Vector2(560, 196)
	frame.add_child(_detail)
	body.add_child(frame)


## Explains the two frames in the tree.
func _legend() -> HBoxContainer:
	var line: HBoxContainer = UiTheme.row(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for passive: bool in [false, true]:
		var mark: Panel = Panel.new()
		var frame: StyleBoxFlat = StyleBoxFlat.new()
		frame.bg_color = Color("efe0bd")
		frame.border_color = Color("7a5a3c")
		frame.set_border_width_all(2)
		frame.set_corner_radius_all(9 if passive else 3)
		mark.add_theme_stylebox_override("panel", frame)
		mark.custom_minimum_size = Vector2(18, 18)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(mark)
		line.add_child(UiTheme.label("Passive: always on" if passive else "Active: you use it", 14, UiTheme.INK_SOFT))
		if not passive:
			line.add_child(VSeparator.new())
	return line


static func kind_name(skill: Dictionary) -> String:
	return "Passive" if skill["type"] == "passive" else "Active"


func _pick(id: String) -> void:
	var twice: bool = id == _picked and Time.get_ticks_msec() - _picked_at <= TWICE
	_picked = id
	_picked_at = -TWICE if twice else Time.get_ticks_msec()
	_refusal = ""
	if twice and _use():
		return
	Sound.play("click")
	refresh()


## Closes the window and uses the picked skill, if the hero can do that now.
func _use() -> bool:
	if Game.hero.skill_level(_picked) <= 0 or DB.skills[_picked]["type"] == "passive":
		return false  # the text below says so already
	var player: Player = Game.player
	if player.dead or player.is_held() or player.is_climbing() or player.status.has("stun"):
		_refusal = "You cannot use a skill right now"
	elif player.status.has("seal"):
		_refusal = "Your skills are sealed"
	elif Game.world.course != null:
		_refusal = "Only running and jumping count here"
	elif player.cooldowns.has(_picked):
		_refusal = "Ready again in %.0f s" % ceilf(player.cooldowns[_picked])
	elif Game.hero.mp < int(Scaling.value(DB.skills[_picked].get("mpCost"), Game.hero.skill_level(_picked))):
		_refusal = "Not enough MP"
	if _refusal != "":
		return false
	player.use_soon(_picked)
	closed.emit()
	return true


func refresh() -> void:
	rebuild(_tabs, _fill_tabs)
	_tree.show_class(_tab, _picked)
	rebuild(_detail, _fill_detail)


func _fill_tabs() -> void:
	var chain: Array[String] = Game.hero.class_chain()
	chain.reverse()
	for id: String in chain:
		var tier: String = str(int(DB.classes[id]["tier"]))
		var button: Button = UiTheme.button("%s (%d SP)" % [DB.classes[id]["name"], int(Game.hero.sp.get(tier, 0))], _open_tab.bind(id))
		button.toggle_mode = true
		button.set_pressed_no_signal(id == _tab)
		_tabs.add_child(button)


func _open_tab(id: String) -> void:
	_tab = id
	_picked = ""
	_refusal = ""
	refresh()


func _fill_detail() -> void:
	if _picked == "":
		_detail.add_child(UiTheme.wrapped("Select a skill to read about it. Tap a learned one twice to use it, or choose a button for it." if Settings.touch_active() else
			"Select a skill to read about it. Double-click a learned one to use it. Drag it onto the hotbar, or assign it with the buttons here.", 520, 15, UiTheme.INK_SOFT))
		return
	var skill: Dictionary = DB.skills[_picked]
	var level: int = Game.hero.skill_level(_picked)
	var heading: HBoxContainer = UiTheme.row(10)
	heading.add_child(UiTheme.label("%s  %d/%d" % [skill["name"], level, int(skill["maxLevel"])], 19))
	var usage: String = "Tap twice to use it" if Settings.touch_active() else "Double-click to use it"
	if skill["type"] == "passive":
		usage = "Passive, always on once learned"
	elif level <= 0:
		usage = "Active"
	heading.add_child(UiTheme.label(usage if _refusal == "" else _refusal, 14, UiTheme.INK_SOFT if _refusal == "" else UiTheme.bad()))
	_detail.add_child(heading)
	_detail.add_child(UiTheme.wrapped(str(skill["desc"]), 520, 14))
	if level > 0:
		_detail.add_child(UiTheme.wrapped("Now: " + describe(skill, level), 520, 14))
	if level < int(skill["maxLevel"]):
		_detail.add_child(UiTheme.wrapped("Next: " + describe(skill, level + 1), 520, 14, UiTheme.good()))
	if skill.has("requires") and Game.hero.skill_level(skill["requires"]["skill"]) < int(skill["requires"]["level"]):
		_detail.add_child(UiTheme.label("Needs %s level %d" % [DB.skills[skill["requires"]["skill"]]["name"], int(skill["requires"]["level"])], 14, UiTheme.bad()))
	var actions: HBoxContainer = UiTheme.row(4)
	var learn: Button = UiTheme.button("Learn", _learn)
	learn.disabled = not Game.hero.can_learn(_picked)
	actions.add_child(learn)
	var most: Button = UiTheme.button("Max", _learn.bind(int(skill["maxLevel"])))
	most.tooltip_text = "Spend as many points as this skill takes"
	most.disabled = learn.disabled
	actions.add_child(most)
	if level > 0 and skill["type"] != "passive":
		for i: int in CharacterData.SKILL_SLOTS:
			var hint: String = Settings.glyph("skill_%d" % (i + 1))
			var assign: Button = UiTheme.button(hint if hint != "" else str(i + 1), _assign.bind(i))
			assign.toggle_mode = true
			assign.set_pressed_no_signal(Game.hero.skill_keys[i] == _picked)
			assign.tooltip_text = "Put on hotbar slot %d" % (i + 1)
			actions.add_child(assign)
	_detail.add_child(actions)


func _learn(times: int = 1) -> void:
	var learned: int = 0
	while learned < times and Game.hero.learn(_picked):
		learned += 1
		Game.record_quest("do", "skill")
	if learned > 0:
		Sound.play("buff")
		Events.stats_changed.emit()
		Events.skills_changed.emit()
		Events.hotkeys_changed.emit()


func _assign(slot: int) -> void:
	assign_skill(slot, _picked)


## Puts a skill on one slot, clearing any other slot it was on.
static func assign_skill(slot: int, id: String) -> void:
	for i: int in Game.hero.skill_keys.size():
		if Game.hero.skill_keys[i] == id:
			Game.hero.skill_keys[i] = ""
	Game.hero.skill_keys[slot] = id
	Events.hotkeys_changed.emit()


static func describe(skill: Dictionary, level: int) -> String:
	var parts: PackedStringArray = []
	if skill.has("damagePercent"):
		var hits: int = int(Scaling.value(skill.get("hits", 1), level))
		parts.append("%d%% damage%s" % [int(Scaling.value(skill["damagePercent"], level)), "" if hits == 1 else " x%d" % hits])
	if int(Scaling.value(skill.get("targets"), level)) > 1:
		parts.append("%d targets" % int(Scaling.value(skill["targets"], level)))
	if skill.has("heal_pct"):
		parts.append("restores %d%% HP" % int(Scaling.value(skill["heal_pct"], level)))
	elif skill.has("heal"):
		parts.append("restores %d HP" % int(Scaling.value(skill["heal"], level)))
	var stats: Dictionary = CharacterData.scaled_stats(skill, level)
	var names: Dictionary = {
		"def_pct": "Defense %", "hp_pct": "Max HP %", "mp_pct": "Max MP %", "hp_regen": "HP every 4s",
		"mp_regen": "MP every 4s", "mastery": "Mastery %", "barrier": "% damage taken as MP", "attack_speed": "Attack Speed %",
		"final_attack": "% chance of an extra hit", "coin_find": "% coins from monsters",
		"edge_power": "%% damage for each %s" % _pip(skill), "pillar_power": "% shattered pillar damage",
		"shatter_power": "% shatter damage", "far_power": "% damage to far enemies", "shadow_power": "% shadow strength", "back_power": "% backstab damage",
		"turn_power": "% damage after a turn", "arrow_power": "% damage of floating arrows",
		"parry_heal": "% HP on a parry", "pet_damage": "% pet damage", "gauge_bonus": "more %s at most" % _pip(skill),
	}
	for key: String in stats:
		parts.append(("%+d %s" % [int(stats[key]), names.get(key, ItemFactory.STAT_NAMES.get(key, key))]).replace(" % ", "% "))
	if skill.has("status"):
		parts.append("%d%% chance to %s" % [int(Scaling.value(skill["status"]["chance"], level)), str(skill["status"]["id"])])
	if skill.has("weapon"):
		var kinds: PackedStringArray = []
		for kind: String in skill["weapon"]:
			var label: String = str(DB.weapon_types[kind]["name"]).to_lower().trim_prefix("one-handed ").trim_prefix("two-handed ")
			if not (label in kinds):
				kinds.append(label)
		parts.append("only with a " + " or ".join(kinds))
	if skill.has("slash"):
		parts.append("%d%% as a flying slash" % int(Scaling.value(skill["damagePercent"], level) * float(skill["slash"]["percent"]) / 100.0))
	if skill.has("echo"):
		parts.append("a second cut with %d%%" % int(skill["echo"]))
	if skill.has("share"):
		parts.append("%d%% of your damage" % int(Scaling.value(skill["share"], level)))
	if skill.get("kind", "") == "release":
		parts.append("for each arrow")
	if skill.has("along"):
		parts.append("Halo: a block every %.1fs. Fan: %d%% of each attack again. Spear: +%d%% critical rate and +%d%% critical damage" % [Scaling.value(skill["block"], level), int(Scaling.value(skill["along"], level)), int(Scaling.value(skill["point"], level)), int(Scaling.value(skill["point"], level)) * 2])
	if skill.has("per_arrow"):
		parts.append("+%d%% for each arrow around you" % int(skill["per_arrow"]))
	if skill.has("split"):
		parts.append("two side arrows with %d%%" % int(skill["split"]))
	if skill.has("ascends"):
		parts.append("gives you wings")
	if skill.has("both"):
		parts.append("both stances for %.1fs" % Scaling.value(skill["both"], level))
	if skill.has("spends"):
		parts.append("+%d%% for each %s spent" % [int(skill["spends"]["percent"]), _pip(skill)])
	if skill.has("shield_pct"):
		parts.append("shield of %d%% HP" % int(Scaling.value(skill["shield_pct"], level)))
	if skill.has("party"):
		parts.append("%d%% for friends nearby" % int(float(skill["party"]) * 100.0) if not skill.has("shield_pct") else "friends nearby: same healing, %d%% of the shield" % int(float(skill["party"]) * 100.0))
	if skill.has("builds"):
		parts.append("+%d %s on a hit" % [int(skill["builds"]), _pip(skill)])
	if skill.has("fills"):
		parts.append("fills your " + str(DB.classes[skill["class"]].get("gauge", {}).get("name", "gauge")))
	if skill.has("charge"):
		parts.append("+%d%% for each stage held" % int(skill["charge"]))
	if skill.has("returns"):
		parts.append("%d%% on the way back" % int(float(skill["returns"]) * 100.0))
	if skill.has("window"):
		parts.append("sword up for %.2fs" % Scaling.value(skill["window"], level))
	if skill.has("mark"):
		parts.append("%d%% more damage to the marked enemy for %ds" % [int(Scaling.value(skill["mark"]["bonus"], level)), int(skill["mark"]["duration"])])
	if skill.has("orders"):
		parts.append("Hunt: %+d%% pet damage. Guard: %d%% less damage taken" % [int(Scaling.value(skill["orders"]["hunt"], level)), int(Scaling.value(skill["orders"]["guard"], level))])
	if skill.has("pet"):
		parts.append("every %.1fs" % float(skill["pet"]["every"]))
	if skill.has("every"):
		parts.append("every %.1fs" % float(skill["every"]))
	if skill.has("duration"):
		parts.append("%ds" % int(Scaling.value(skill["duration"], level)))
	if skill.has("mpCost"):
		parts.append("%d MP" % int(Scaling.value(skill["mpCost"], level)))
	if Scaling.value(skill.get("cooldown"), level) > 0.0:
		parts.append("%.1fs cooldown" % Scaling.value(skill["cooldown"], level))
	return ", ".join(parts)


## What one step of this skill's gauge is called.
static func _pip(skill: Dictionary) -> String:
	var gauge: Dictionary = DB.classes[skill["class"]].get("gauge", {})
	return str(gauge.get("one", gauge.get("name", "Edge")))
