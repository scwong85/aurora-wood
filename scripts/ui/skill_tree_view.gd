class_name SkillTreeView
extends Control
## Draws skills as columns, with arrows from each prerequisite.

signal picked(id: String)

const CELL: Vector2 = Vector2(112, 92)
const SIDE: float = 52.0
var _cell: Vector2 = CELL
var _spots: Dictionary = {}
var _links: Array[Array] = []


func show_class(class_id: String, selected: String) -> void:
	var focus_id: String = ""
	for id: String in _spots:
		if is_instance_valid(_spots[id]) and _spots[id].has_focus():
			focus_id = id
	UiTheme.clear(self)
	_cell = Vector2(UiTheme.wide(CELL.x), CELL.y + UiTheme.wide(18.0) - 18.0)
	_spots.clear()
	_links.clear()
	var rows: Array[int] = []
	var placed: Dictionary = {}
	# Roots fill the top row; a skill goes below its prerequisite, or beside it when that cell is taken.
	# The data may list a skill before its prerequisite, so those wait for a later turn.
	var waiting: Array[Dictionary] = DB.skills_for(class_id)
	while not waiting.is_empty():
		var skill: Dictionary = waiting.pop_front()
		if skill.has("requires") and not placed.has(skill["requires"]["skill"]):
			waiting.append(skill)
			continue
		var cell: Vector2i = Vector2i(rows.size(), 0)
		if skill.has("requires"):
			cell = placed[skill["requires"]["skill"]] + Vector2i(0, 1)
			while cell in placed.values():
				cell.x += 1
		else:
			while cell in placed.values() or cell.x in rows:
				cell.x += 1
			rows.append(cell.x)
		placed[skill["id"]] = cell
	for id: String in placed:
		_add_skill(DB.skills[id], placed[id], selected)
		if DB.skills[id].has("requires"):
			_links.append([DB.skills[id]["requires"]["skill"], id])
	custom_minimum_size = Vector2(560, _cell.y * 2 + 6)
	queue_redraw()
	if focus_id != "" and _spots.has(focus_id):
		_spots[focus_id].grab_focus()


func _add_skill(skill: Dictionary, cell: Vector2i, selected: String) -> void:
	var id: String = str(skill["id"])
	var level: int = Game.hero.skill_level(id)
	var slot: SlotButton = SlotButton.new(SIDE)
	add_child(slot)
	slot.position = Vector2(cell) * _cell + Vector2((_cell.x - SIDE) * 0.5, 4)
	slot.size = Vector2(SIDE, SIDE)
	slot.show_skill(skill, "%d/%d" % [level, int(skill["maxLevel"])],
		Color("ffcf6b") if id == selected else Color.WHITE)
	if skill["type"] == "passive":
		slot.make_round()
	else:
		var key: int = Game.hero.skill_keys.find(id)
		if key >= 0:
			slot.set_hint(Settings.glyph("skill_%d" % (key + 1)))
	slot.modulate = Color.WHITE if level > 0 or Game.hero.can_learn(id) else Color(0.72, 0.68, 0.64)
	slot.tooltip_text = "%s (%s)\n%s" % [skill["name"], SkillsWindow.kind_name(skill).to_lower(), skill["desc"]]
	if level > 0 and skill["type"] != "passive":
		slot.payload = {"kind": "skill", "id": id}
	slot.pressed.connect(func() -> void: picked.emit(id))
	var name_label: Label = UiTheme.label(str(skill["name"]), 13)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = slot.position + Vector2((SIDE - _cell.x) * 0.5, SIDE)
	name_label.size = Vector2(_cell.x, 18)
	add_child(name_label)
	_spots[id] = slot


func _draw() -> void:
	for link: Array in _links:
		var from: Vector2 = _spots[link[0]].position + Vector2(SIDE * 0.5, SIDE + UiTheme.wide(18.0))
		var to: Vector2 = _spots[link[1]].position + Vector2(SIDE * 0.5, 0)
		if not is_equal_approx(from.x, to.x):
			from = _spots[link[0]].position + Vector2(SIDE, SIDE * 0.7)
		var color: Color = UiTheme.INK_SOFT
		draw_line(from, to, color, 3.0, true)
		var heading: Vector2 = from.direction_to(to)
		draw_colored_polygon([to, to - heading.rotated(0.5) * 10.0, to - heading.rotated(-0.5) * 10.0], color)
