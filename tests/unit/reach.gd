class_name Reach
extends RefCounted
## Which cells of a map a hero with a plain jump can get to.


static func from(map: MapData, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var next: Array[Vector2i] = []
		for dx: int in range(-3, 4):
			for dy: int in range(-2, map.height):
				var reach: int = [2, 3, 3][dy + 2] if dy <= 0 else 3
				if absi(dx) <= reach:
					next.append(cell + Vector2i(dx, dy))
		if map.def.get("water", false):  # swimming goes up as far as there is water
			for dx: int in range(-7, 8):
				for dy: int in range(-9, 1):
					next.append(cell + Vector2i(dx, dy))
		for rope: Array in map.def["ropes"]:
			var x: int = int(rope[0])
			if absi(cell.x - x) <= 1 and cell.y >= int(rope[1]) and cell.y <= int(rope[2]) + 1:
				for y: int in range(int(rope[1]), int(rope[2]) + 1):
					for dx: int in range(-1, 2):
						next.append(Vector2i(x + dx, y))
		for target: Vector2i in next:
			if not seen.has(target) and map.is_surface(target):
				seen[target] = true
				queue.append(target)
	return seen
