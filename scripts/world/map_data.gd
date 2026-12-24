class_name MapData
extends RefCounted
## Tile geometry of a map. Entities' `y` is the tile row whose top edge they stand on.

const TILE: int = 32

var def: Dictionary
var width: int
var height: int
var _solid: Dictionary = {}
var _platform: Dictionary = {}


func _init(source: Dictionary) -> void:
	def = source
	width = int(def["size"][0])
	height = int(def["size"][1])
	for rect: Array in def.get("solids", []):
		for x: int in range(int(rect[0]), int(rect[0]) + int(rect[2])):
			for y: int in range(int(rect[1]), int(rect[1]) + int(rect[3])):
				_solid[Vector2i(x, y)] = true
	for strip: Array in def.get("platforms", []):
		for x: int in range(int(strip[0]), int(strip[0]) + int(strip[2])):
			_platform[Vector2i(x, int(strip[1]))] = true


func bounds() -> Rect2:
	return Rect2(0, 0, width * TILE, height * TILE)


func is_solid(cell: Vector2i) -> bool:
	return _solid.has(cell)


func is_platform(cell: Vector2i) -> bool:
	return _platform.has(cell)


func solid_cells() -> Array:
	return _solid.keys()


func platform_cells() -> Array:
	return _platform.keys()


## True when something can stand on top of this cell.
func is_surface(cell: Vector2i) -> bool:
	return (_solid.has(cell) or _platform.has(cell)) and not _solid.has(cell + Vector2i.UP)


## Pixel x-range of the continuous surface under a cell: Vector2(left, right).
func surface_span(cell: Vector2i) -> Vector2:
	var left: int = cell.x
	var right: int = cell.x
	while is_surface(Vector2i(left - 1, cell.y)):
		left -= 1
	while is_surface(Vector2i(right + 1, cell.y)):
		right += 1
	return Vector2(left * TILE, (right + 1) * TILE)


## Pixel y of the first surface at or below a point (bottom of the map if none).
func floor_below(point: Vector2) -> float:
	var x: int = clampi(floori(point.x / TILE), 0, width - 1)
	for y: int in range(maxi(0, ceili(point.y / TILE)), height):
		if is_surface(Vector2i(x, y)):
			return y * TILE
	return height * TILE


static func feet(x: float, y: float) -> Vector2:
	return Vector2((x + 0.5) * TILE, y * TILE)
