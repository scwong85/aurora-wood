class_name Minimap
extends Control
## Small live map: surfaces, portals, villagers, monsters and the hero.

const EXTENT: Vector2 = Vector2(196, 96)


func _init() -> void:
	custom_minimum_size = EXTENT
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Game.world == null or Game.world.map == null:
		return
	var map: MapData = Game.world.map
	var factor: float = minf(EXTENT.x / map.width, EXTENT.y / map.height)
	var origin: Vector2 = (EXTENT - Vector2(map.width, map.height) * factor) * 0.5
	for rect: Array in map.def["solids"]:
		draw_rect(Rect2(origin + Vector2(rect[0], rect[1]) * factor, Vector2(rect[2], rect[3]) * factor), Color("9a7a55"))
	for strip: Array in map.def["platforms"]:
		draw_rect(Rect2(origin + Vector2(strip[0], strip[1]) * factor, Vector2(float(strip[2]) * factor, 2)), Color("7a5a3c"))
	for rope: Array in map.def["ropes"]:
		var x: float = float(rope[0]) + 0.5
		draw_line(origin + Vector2(x, rope[1]) * factor, origin + Vector2(x, rope[2]) * factor, Color("b89868"), 1.0)
	if Game.world.course != null:
		for pad: Course.SinkingPad in Game.world.course.pads:
			if pad.is_up():
				draw_line(origin + (pad.position / MapData.TILE - Vector2(1, 0)) * factor, origin + (pad.position / MapData.TILE + Vector2(1, 0)) * factor, Color("4f9e4a"), 2.0)
		for raft: Course.Raft in Game.world.course.rafts:
			draw_line(origin + (raft.position / MapData.TILE - Vector2(1.5, 0)) * factor, origin + (raft.position / MapData.TILE + Vector2(1.5, 0)) * factor, Color("3a2a22"), 2.0)
	for portal: Dictionary in map.def["portals"]:
		_mark(origin + Vector2(float(portal["x"]) + 0.5, float(portal["y"]) - 0.6) * factor, 4, 4.0, Color("3fa7e0"))
	for npc: Npc in get_tree().get_nodes_in_group("npcs"):
		var at: Vector2 = origin + (npc.position / MapData.TILE - Vector2(0, 0.6)) * factor
		draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)), Color("4f9e4a"))
		if npc.mark != "":
			var letter: Vector2 = at + Vector2(-4 if npc.mark == "?" else -2, -4)
			draw_string_outline(get_theme_default_font(), letter, npc.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color("3a2a22"))
			draw_string(get_theme_default_font(), letter, npc.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Npc.GOLD)
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable():
			_mark(origin + monster.center() / MapData.TILE * factor, 3, 6.0 if monster.def.has("boss") else 3.2, Color("d94f3f"))
	if Game.world.shared != null:
		for friend: Node2D in Game.world.shared.prey():
			draw_circle(origin + friend.center() / MapData.TILE * factor, 3.0, Color("3a2a22"))
			draw_circle(origin + friend.center() / MapData.TILE * factor, 2.2, Color("6fd0ff"))
	draw_circle(origin + Game.player.center() / MapData.TILE * factor, 3.5, Color("fff3d6"))
	draw_circle(origin + Game.player.center() / MapData.TILE * factor, 2.5, Color("f29a2e"))


## Every kind has its own shape, not just its own colour: portals are diamonds, monsters are triangles.
func _mark(at: Vector2, corners: int, radius: float, color: Color) -> void:
	var shape: PackedVector2Array = []
	for i: int in corners:
		shape.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / corners) * radius)
	draw_colored_polygon(shape, color)
