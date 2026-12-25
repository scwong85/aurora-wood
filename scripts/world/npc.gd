class_name Npc
extends Node2D
## A villager drawn with the same paper-doll layers as the hero.

const GOLD: Color = Color("ffd84d")

var id: String = ""
## What the hero sees overhead, also drawn on the minimap.
var mark: String = ""
var _doll: PaperDoll = PaperDoll.new()
var _marker: Label = Label.new()
var _time: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = -1
	var def: Dictionary = DB.npcs[id]
	add_child(_doll)
	_doll.dress(def["look"], def["look"])
	var plate: Label = Label.new()
	plate.text = str(def["name"])
	plate.add_theme_font_size_override("font_size", UiTheme.sized(11))
	plate.add_theme_color_override("font_color", Color("ffe9a8"))
	plate.add_theme_color_override("font_outline_color", Color("3a2a22"))
	plate.add_theme_constant_override("outline_size", 5)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.size = Vector2(140, 16)
	plate.position = Vector2(-70, 3)
	plate.z_index = 9
	add_child(plate)
	_marker.add_theme_font_size_override("font_size", UiTheme.sized(26))
	_marker.add_theme_constant_override("outline_size", 8)
	_marker.add_theme_color_override("font_outline_color", Color("3a2a22"))
	_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marker.size = Vector2(40, 32)
	add_child(_marker)
	for signal_ref: Signal in [Events.quests_changed, Events.inventory_changed, Events.stats_changed]:
		signal_ref.connect(_refresh)
	add_to_group("npcs")
	_refresh()


## "?" ready to hand in, "!" new quest, grey "?" in progress, pale "!" a quest from long ago.
func _refresh() -> void:
	var quest: Dictionary = QuestLog.marker(Game.hero, id)
	match quest["text"]:
		"?": _mark("?", GOLD)
		"!": _mark("!", Color("cfc4a4") if quest["stale"] else GOLD)
		".": _mark("?", Color("b8b8b8"))
		_: _mark("", GOLD)
	mark = "" if quest["text"] == "." or quest["stale"] else str(quest["text"])
	if _marker.text == "" and "job" in DB.npcs[id].get("services", []) \
			and Game.hero.tier() < JobWindow.TRIALS.size() and JobWindow.locked_reason() == "":
		_mark("!", Color("8fe0ff"))
		mark = "!"


func _mark(text: String, color: Color) -> void:
	_marker.text = text
	_marker.add_theme_color_override("font_color", color)


func _process(delta: float) -> void:
	_time += delta
	_marker.position = Vector2(-20, -100 + sin(_time * 3.0) * 3.0)
	if Game.player != null and absf(Game.player.global_position.x - global_position.x) < 160.0:
		_doll.scale.x = 1.0 if Game.player.global_position.x >= global_position.x else -1.0
