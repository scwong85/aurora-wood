class_name MapWindow
extends GameWindow
## World map drawn from each map's world_pos and portals.

const CELL: Vector2 = Vector2(94, 65)
const LETTERS: int = 13
const COLUMNS: int = 12
const ROWS: int = 8

var _friends: HBoxContainer = UiTheme.row(10)


## Dungeon areas are on no map.
static func places() -> Array:
	return DB.maps.values().filter(func(map: Dictionary) -> bool: return not DungeonMaps.is_dungeon(map["id"]))


func _build() -> void:
	set_title("World Map")
	var board: MapBoard = MapBoard.new()
	board.custom_minimum_size = Vector2(cell().x * COLUMNS, cell().y * ROWS + 14)
	body.add_child(board)
	Party.changed.connect(board.queue_redraw)
	for id: int in Party.friends():
		if ui.world.why_not_to(id) == "":
			var button: Button = PartyWindow.travel_button(ui, id)
			button.text = "Go to %s" % Party.members[id]["name"]
			_friends.add_child(button)
	var header: Control = _title_label.get_parent()
	header.add_child(_friends)
	header.move_child(_friends, 1)


## The board grows with the text and scrolls when that makes it wider than the screen.
static func cell() -> Vector2:
	return CELL * UiTheme.wide(1.0)


class MapBoard:
	extends Control

	const REGION_COLORS: Dictionary = {
		"Starter Village": Color("8fcf7a"), "Meadow": Color("ffc857"), "Old Mine": Color("8f9fd6"),
		"Mirefen": Color("5fae94"), "Aurora Peaks": Color("bfe6ff"),
		"Sunscour": Color("f2a85c"), "Cloudreach": Color("8fb8ff"), "Starfall Ruins": Color("b093e6"),
		"The Aurora Wood": Color("5fe0c0"),
		"The Shore of Yesterdays": Color("ffb79a"),
	}

	func _spot(map: Dictionary) -> Vector2:
		return (Vector2(float(map["world_pos"][0]), float(map["world_pos"][1]) - 1.0) + Vector2(0.5, 0.35)) * MapWindow.cell()

	## A name on at most two lines, as even as its words allow.
	static func _lines(text: String) -> PackedStringArray:
		var words: PackedStringArray = text.split(" ")
		var best: PackedStringArray = [text]
		for i: int in range(1, words.size()):
			var two: PackedStringArray = [" ".join(words.slice(0, i)), " ".join(words.slice(i))]
			if best.size() == 1 or maxi(two[0].length(), two[1].length()) < maxi(best[0].length(), best[1].length()):
				best = two
		return best

	## "?" where a finished quest is waited for, "!" where a new one waits. Villagers who stand in every town do not count.
	func _quest_mark(map: Dictionary) -> String:
		var best: String = ""
		for npc: Dictionary in map["npcs"]:
			if QuestLog.homes(str(npc["id"])) > 1 or not _knows(map):
				continue
			var mark: Dictionary = QuestLog.marker(Game.hero, str(npc["id"]))
			if mark["text"] == "?":
				return "?"
			if mark["text"] == "!" and not mark["stale"]:
				best = "!"
		return best

	## Only places the hero can have reached.
	func _knows(map: Dictionary) -> bool:
		return Game.hero.level >= World.level_for(str(map["id"]))

	func _draw() -> void:
		for map: Dictionary in MapWindow.places():
			for portal: Dictionary in map["portals"]:
				draw_line(_spot(map), _spot(DB.maps[portal["map"]]), UiTheme.INK_SOFT, 4.0, true)
		var font: Font = get_theme_default_font()
		var grow: float = UiTheme.wide(1.0)
		var letters: int = UiTheme.sized(MapWindow.LETTERS)
		for map: Dictionary in MapWindow.places():
			var spot: Vector2 = _spot(map)
			var here: bool = map["id"] == Game.hero.map_id
			draw_circle(spot, 20.0 if here else 16.0, UiTheme.INK, true, -1.0, true)
			draw_circle(spot, 16.0 if here else 13.0, REGION_COLORS[map["region"]], true, -1.0, true)
			if here:
				draw_circle(spot, 7.0, Color("e2574c"), true, -1.0, true)
			var quest: String = _quest_mark(map)
			if quest != "":
				draw_string_outline(font, spot + Vector2(-30, 2), quest, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.sized(24), 9, Color("3a2a22"))
				draw_string(font, spot + Vector2(-30, 2), quest, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.sized(24), Npc.GOLD)
			var lines: PackedStringArray = _lines(str(map["name"]).trim_prefix("The "))
			for i: int in lines.size():
				draw_string_outline(font, spot + Vector2(-MapWindow.cell().x * 0.5, (33 + i * 14) * grow), lines[i], HORIZONTAL_ALIGNMENT_CENTER, MapWindow.cell().x, letters, 8, Color("fbf0d0"))
				draw_string(font, spot + Vector2(-MapWindow.cell().x * 0.5, (33 + i * 14) * grow), lines[i], HORIZONTAL_ALIGNMENT_CENTER, MapWindow.cell().x, letters, UiTheme.INK)
		for map: Dictionary in MapWindow.places():
			var spot: Vector2 = _spot(map)
			var friends: Array = Party.friends().filter(func(id: int) -> bool: return Party.members[id]["map"] == map["id"])
			for i: int in friends.size():
				var at: Vector2 = spot + Vector2(15.0 - i * 15.0, -15.0)
				draw_circle(at, 8.0, UiTheme.INK, true, -1.0, true)
				draw_circle(at, 6.0, Color("6fd0ff"), true, -1.0, true)
				var name_at: Vector2 = spot + Vector2(-MapWindow.cell().x * 0.5, -24.0 - i * 13.0 * grow)
				draw_string_outline(font, name_at, Party.members[friends[i]]["name"], HORIZONTAL_ALIGNMENT_CENTER, MapWindow.cell().x, letters, 8, Color("1f4a66"))
				draw_string(font, name_at, Party.members[friends[i]]["name"], HORIZONTAL_ALIGNMENT_CENTER, MapWindow.cell().x, letters, Color("d8f3ff"))
