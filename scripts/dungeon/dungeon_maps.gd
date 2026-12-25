class_name DungeonMaps
extends RefCounted
## Builds the random areas of the Shifting Wood. The same seed always gives the same area, so every member of a party
## builds the map for itself.

const JUMP: int = 2  # rows a hero can climb with one jump
const SAFE: int = 16  # tiles without monsters after the entrance
const PREFIX: String = "deep:"


static func is_dungeon(id: String) -> bool:
	return id.begins_with(PREFIX)


## Rolling ground, chains of platforms with a rope each, monsters and scenery.
static func area(number: int, theme: String, kinds: Array[String], crowd: int, rng: RandomNumberGenerator) -> Dictionary:
	var width: int = rng.randi_range(68, 92)
	var height: int = 34
	var base: int = 29
	var solids: Array = []
	var ground: PackedInt32Array = PackedInt32Array()
	var x: int = 0
	var level: int = base
	while x < width:
		var wide: int = rng.randi_range(8, 15)
		if x < 10 or x + wide > width - 9:
			level = base if x < 10 else level
			wide = maxi(wide, 11)
		wide = mini(wide, width - x)
		if width - x - wide < 8:
			wide = width - x
		solids.append([x, level, wide, height - level])
		for i: int in wide:
			ground.append(level)
		x += wide
		level = clampi(level + JUMP * [-1, -1, 0, 1, 1][rng.randi_range(0, 4)], base - 8, base)
	var platforms: Array = []
	var ropes: Array = []
	var stands: Array[Vector2i] = []
	x = rng.randi_range(12, 18)
	while x < width - 18:
		# Each chain starts one jump above the ground and climbs from there.
		var row: int = _top(ground, x, 7) - JUMP
		var at: int = x
		var way: int = 1
		for step: int in rng.randi_range(2, 5):
			var wide: int = rng.randi_range(6, 9)
			at = clampi(at, 4, width - wide - 4)
			if row < 9 or _top(ground, at, wide) - row < JUMP or _crowded(platforms, at, row, wide):
				break
			platforms.append([at, row, wide])
			stands.append(Vector2i(at + wide / 2, row))
			var foot: int = ground[at + 1]
			if foot - row > 5:
				ropes.append([at + 1, row, foot, "rope"])
			if rng.randf() < 0.3:
				way = -way
			at += way * (wide + rng.randi_range(0, 1)) if way > 0 else -(rng.randi_range(6, 8))
			row -= JUMP
		x += rng.randi_range(13, 19)
	var places: Array[Vector2i] = []
	for i: int in range(SAFE, width - 5, 5):
		places.append(Vector2i(i, ground[i]))
	for stand: Vector2i in stands:
		if stand.x > SAFE or stand.y < base - 6:
			places.append(stand)
	_shuffle(places, rng)
	var spawns: Array = []
	for i: int in mini(crowd, places.size()):
		spawns.append({"monster": kinds[i % kinds.size()], "x": places[i].x, "y": places[i].y, "max": 1, "once": true})
	return {
		"id": PREFIX + str(number), "theme": theme, "bgm": theme, "town": false, "region": "The Shifting Wood", "world_pos": [0, 0], "water": theme == "deep",
		"size": [width, height], "start": [3, ground[3]], "gate": [width - 4, ground[width - 4]], "solids": solids,
		"platforms": platforms, "ropes": ropes, "portals": [], "npcs": [], "spawns": spawns, "props": _scenery(theme, ground, rng),
	}


## A boss keeps the arena it is known from; bosses without one get a plain field with a few ledges.
static func arena(number: int, boss: String, rng: RandomNumberGenerator) -> Dictionary:
	var made: Dictionary = {}
	for id: String in DB.maps:
		var spawns: Array = DB.maps[id]["spawns"]
		if not is_dungeon(id) and spawns.size() == 1 and spawns[0]["monster"] == boss:
			made = (DB.maps[id] as Dictionary).duplicate(true)
	if made.is_empty():
		var theme: String = _home_theme(boss)
		made = {"theme": theme, "bgm": "boss" if ResourceLoader.exists("res://assets/audio/music/boss.ogg") else theme, "size": [54, 24], "start": [3, 20],
			"solids": [[0, 20, 54, 4]], "platforms": [], "ropes": [], "props": [], "town": false, "region": "The Shifting Wood", "world_pos": [0, 0]}
		for i: int in 3:
			made["platforms"].append([rng.randi_range(8, 12) + i * 13, 18, 6])
		var flat: PackedInt32Array = PackedInt32Array()
		flat.resize(54)
		flat.fill(20)
		made["props"] = _scenery(theme, flat, rng)
		made["spawns"] = [{"monster": boss, "x": 40, "y": 20, "max": 1}]
	made["id"] = PREFIX + str(number)
	made["portals"] = []
	made["npcs"] = []
	made["spawns"][0]["once"] = true
	made["gate"] = made["start"]
	return made


static func themes() -> Array[String]:
	var found: Array[String] = []
	for id: String in DB.maps:
		var theme: String = str(DB.maps[id]["theme"])
		if not is_dungeon(id) and not DB.maps[id]["town"] and theme not in found and natives(theme).size() >= 2:
			found.append(theme)
	found.sort()
	return found


## Ordinary monsters that live in a kind of country.
static func natives(theme: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in DB.maps:
		if DB.maps[id]["theme"] != theme or is_dungeon(id):
			continue
		for spawn: Dictionary in DB.maps[id]["spawns"]:
			var kind: String = str(spawn["monster"])
			if kind not in found and not DB.monsters[kind].has("boss"):
				found.append(kind)
	found.sort()
	return found


static func _home_theme(monster: String) -> String:
	for id: String in DB.maps:
		if not is_dungeon(id) and DB.maps[id]["spawns"].any(func(s: Dictionary) -> bool: return s["monster"] == monster):
			return str(DB.maps[id]["theme"])
	return "ruins"


## Highest ground under a stretch of tiles.
static func _top(ground: PackedInt32Array, from: int, wide: int) -> int:
	var top: int = 999
	for i: int in range(from, mini(from + wide, ground.size())):
		top = mini(top, ground[i])
	return top


static func _crowded(platforms: Array, at: int, row: int, wide: int) -> bool:
	return platforms.any(func(p: Array) -> bool:
		return absi(int(p[1]) - row) < JUMP and at < int(p[0]) + int(p[2]) + 1 and int(p[0]) < at + wide + 1)


## Scenery the country is known for: whatever stands on the ground of its own maps.
static func _scenery(theme: String, ground: PackedInt32Array, rng: RandomNumberGenerator) -> Array:
	var known: Array[String] = []
	for id: String in DB.maps:
		if DB.maps[id]["theme"] != theme or is_dungeon(id) or DB.maps[id]["town"]:
			continue
		for prop: Dictionary in DB.maps[id]["props"]:
			if prop["id"] not in known and prop["id"] not in ["sign", "windmill", "trunk", "moonbell", "raft", "lily_float", "airship", "first_tree", "orrery", "telescope", "cloud_puff"]:
				known.append(str(prop["id"]))
	known.sort()
	var props: Array = []
	var x: int = 6
	while x < ground.size() - 5 and not known.is_empty():
		if ground[x - 1] == ground[x] and ground[x + 1] == ground[x]:
			props.append({"id": known[rng.randi_range(0, known.size() - 1)], "x": x, "y": ground[x], "scale": snappedf(rng.randf_range(0.9, 1.15), 0.01)})
		x += rng.randi_range(3, 7)
	return props


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var other: int = rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept
