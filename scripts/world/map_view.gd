class_name MapView
extends Node2D
## Draws a MapData: parallax, terrain tiles, ropes and props, plus its collision.

const TILE: int = MapData.TILE
const TEXTURE_TILE: int = 64
const PARALLAX: Array = [["sky", 0.0], ["far", 0.2], ["mid", 0.5], ["near", 0.8]]
const GLOWING: Array = ["lamp", "campfire", "crystal", "glowcap", "ice_spires", "star_lamp", "orrery", "glow_tree", "lantern_lily", "root_gate", "tree_house", "first_tree"]

static var _tilesets: Dictionary = {}
static var _props: Dictionary = {}

var map: MapData = null
var _layers: Array[Sprite2D] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _props.is_empty():
		_props = DB.read_json("res://assets/sprites/props/manifest.json")
	var theme: String = str(map.def["theme"])
	_build_backdrop(theme)
	_build_tiles(theme)
	_build_collision()
	for prop: Dictionary in map.def["props"]:
		_add_prop(prop)


func _build_backdrop(theme: String) -> void:
	for entry: Array in PARALLAX:
		var path: String = "res://assets/backgrounds/%s_%s.png" % [theme, entry[0]]
		if not ResourceLoader.exists(path):
			continue
		var layer: Parallax2D = Parallax2D.new()
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = load(path)
		sprite.centered = false
		var factor: float = 0.5
		sprite.scale = Vector2(factor, factor)
		var extent: Vector2 = sprite.texture.get_size() * factor
		layer.scroll_scale = Vector2(float(entry[1]), float(entry[1]) * 0.35)
		layer.repeat_size = Vector2(extent.x, 0)
		layer.repeat_times = 3
		layer.z_index = -20
		# Line the bottom of the art up with the bottom of the view when the camera is at the floor.
		var view_height: float = 480.0
		var floor_scroll: float = maxf(0.0, map.bounds().end.y - view_height)
		sprite.position.y = view_height - extent.y + (floor_scroll * float(entry[1]) * 0.35)
		if entry[0] == "sky":
			sprite.position.y = 0.0
			layer.scroll_scale = Vector2.ZERO
		else:
			# Tall maps can scroll past the bottom of the art, so its last row continues below.
			var skirt: ColorRect = ColorRect.new()
			skirt.color = sprite.texture.get_image().get_pixel(8, sprite.texture.get_height() - 2)
			skirt.position = Vector2(0, sprite.position.y + extent.y - 1.0)
			skirt.size = Vector2(extent.x, 400)
			layer.add_child(skirt)
		layer.add_child(sprite)
		add_child(layer)


static func _tileset(theme: String) -> TileSet:
	if not _tilesets.has(theme):
		var tileset: TileSet = TileSet.new()
		tileset.tile_size = Vector2i(TEXTURE_TILE, TEXTURE_TILE)
		var source: TileSetAtlasSource = TileSetAtlasSource.new()
		source.texture = load("res://assets/tilesets/%s.png" % theme)
		source.texture_region_size = Vector2i(TEXTURE_TILE, TEXTURE_TILE)
		for y: int in 4:
			for x: int in 6:
				source.create_tile(Vector2i(x, y))
		tileset.add_source(source, 0)
		_tilesets[theme] = tileset
	return _tilesets[theme]


func _tile_layer(theme: String, z: int) -> TileMapLayer:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = _tileset(theme)
	layer.scale = Vector2(0.5, 0.5)
	layer.z_index = z
	add_child(layer)
	return layer


## Atlas: row 0 ground top, row 1 ground fill, row 2 platforms, row 3 ladder, rope, rope knot, 3 tufts.
func _build_tiles(theme: String) -> void:
	var ground: TileMapLayer = _tile_layer(theme, -5)
	var climb: TileMapLayer = _tile_layer(theme, -4)
	var tufts: TileMapLayer = _tile_layer(theme, 6)
	for cell: Vector2i in map.solid_cells():
		var left: bool = map.is_solid(cell + Vector2i.LEFT) or cell.x == 0
		var right: bool = map.is_solid(cell + Vector2i.RIGHT) or cell.x == map.width - 1
		var top: bool = not map.is_solid(cell + Vector2i.UP)
		ground.set_cell(cell, 0, Vector2i(_edge(cell, left, right), 0 if top else 1))
		if top:
			_tuft(tufts, cell)
	for cell: Vector2i in map.platform_cells():
		if map.is_solid(cell):
			continue
		var left: bool = map.is_platform(cell + Vector2i.LEFT)
		var right: bool = map.is_platform(cell + Vector2i.RIGHT)
		ground.set_cell(cell, 0, Vector2i(_edge(cell, left, right), 2))
		_tuft(tufts, cell)
	for rope: Array in map.def["ropes"]:
		var ladder: bool = rope[3] == "ladder"
		for y: int in range(int(rope[1]), int(rope[2])):
			var column: int = 0 if ladder else (2 if y == int(rope[1]) else 1)
			climb.set_cell(Vector2i(int(rope[0]), y), 0, Vector2i(column, 3))


static func _edge(cell: Vector2i, left: bool, right: bool) -> int:
	if left and right:
		return 1 + posmod(cell.x * 7 + cell.y * 13, 3)
	if right:
		return 0
	return 4 if left else 5


static func _tuft(layer: TileMapLayer, cell: Vector2i) -> void:
	layer.set_cell(cell + Vector2i.UP, 0, Vector2i(3 + posmod(cell.x * 5 + cell.y * 3, 3), 3))


func _build_collision() -> void:
	var solid: StaticBody2D = StaticBody2D.new()
	add_child(solid)
	for rect: Array in map.def["solids"]:
		_box(solid, Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])), false)
	for side: float in [-1.0, float(map.width)]:
		_box(solid, Rect2(side, -20.0, 1.0, map.height + 40.0), false)
	var platforms: StaticBody2D = StaticBody2D.new()
	platforms.collision_layer = 2
	add_child(platforms)
	for strip: Array in map.def["platforms"]:
		_box(platforms, Rect2(float(strip[0]), float(strip[1]), float(strip[2]), 0.25), true)


static func _box(body: StaticBody2D, tiles: Rect2, one_way: bool) -> void:
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = tiles.size * TILE
	shape.shape = rect
	shape.position = (tiles.position + tiles.size * 0.5) * TILE
	shape.one_way_collision = one_way
	body.add_child(shape)


func _add_prop(prop: Dictionary) -> void:
	var id: String = str(prop["id"])
	var spec: Dictionary = _props.get(id, {})
	if spec.is_empty():
		push_warning("Unknown prop: " + id)
		return
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/props/%s.png" % id)
	var factor: float = float(spec["world"]) / sprite.texture.get_width() * float(prop.get("scale", 1.0))
	sprite.scale = Vector2(factor, factor)
	sprite.position = MapData.feet(float(prop["x"]), float(prop["y"]))
	sprite.position.y -= (float(spec["anchor"]) - 0.5) * sprite.texture.get_height() * factor
	sprite.flip_h = prop.get("flip", false)
	sprite.z_index = 7 if prop.get("front", false) else -6
	add_child(sprite)
	if id in GLOWING:
		var glow: Sprite2D = Sprite2D.new()
		glow.texture = load("res://assets/sprites/fx/glow.png")
		glow.position = sprite.position + Vector2(0, -8)
		glow.modulate = Color("ffd27a77") if id in ["lamp", "campfire", "star_lamp", "orrery"] else Color("8feaff66")
		var blend: CanvasItemMaterial = CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = blend
		glow.scale = Vector2.ONE * float(prop.get("scale", 1.0)) * 1.4
		add_child(glow)
