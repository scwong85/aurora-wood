class_name Reach
extends RefCounted
## Which cells of a map a hero with a plain jump can get to, and get out of again.


static func from(map: MapData, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		for target: Vector2i in _next(map, queue.pop_back()):
			if not seen.has(target):
				seen[target] = true
				queue.append(target)
	return seen


## Every place a hero can get to but not leave again: no way from there to a door.
static func traps(map: MapData, start: Vector2i, doors: Array) -> Array:
	var cells: Dictionary = from(map, start)
	var back: Dictionary = {}  # cell -> the cells that lead to it
	for cell: Vector2i in cells:
		for target: Vector2i in _next(map, cell):
			if not _walled(map, cell, target):
				if not back.has(target):
					back[target] = []
				back[target].append(cell)
	var free: Dictionary = {}
	var queue: Array = doors.duplicate()
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if not free.has(cell):
			free[cell] = true
			queue.append_array(back.get(cell, []))
	return cells.keys().filter(func(cell: Vector2i) -> bool: return not free.has(cell))


static func _next(map: MapData, cell: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for dx: int in range(-3, 4):
		for dy: int in range(-2, map.height - cell.y + 1):
			var target: Vector2i = cell + Vector2i(dx, dy)
			if absi(dx) <= ([2, 3, 3][dy + 2] if dy <= 0 else 3) and map.is_surface(target):
				found.append(target)
	if map.def.get("water", false):  # swimming goes up as far as there is water
		for dx: int in range(-7, 8):
			for dy: int in range(-9, 1):
				if map.is_surface(cell + Vector2i(dx, dy)):
					found.append(cell + Vector2i(dx, dy))
	for rope: Array in map.def["ropes"]:
		var x: int = int(rope[0])
		if absi(cell.x - x) <= 1 and cell.y >= int(rope[1]) and cell.y <= int(rope[2]) + 1:
			for y: int in range(int(rope[1]), int(rope[2]) + 1):
				for dx: int in range(-1, 2):
					if map.is_surface(Vector2i(x + dx, y)):
						found.append(Vector2i(x + dx, y))
	return found


## A wall too high to jump over stands between two cells.
static func _walled(map: MapData, cell: Vector2i, target: Vector2i) -> bool:
	if target.y > cell.y or map.def.get("water", false):
		return false
	for x: int in range(mini(cell.x, target.x) + 1, maxi(cell.x, target.x)):
		if [1, 2, 3].all(func(up: int) -> bool: return map._solid.has(Vector2i(x, cell.y - up))):
			return true
	return false
