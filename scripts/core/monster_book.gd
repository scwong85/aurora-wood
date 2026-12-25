class_name MonsterBook
extends RefCounted
## What a hero has learned about each kind of monster. Three stars for each, and every star makes the hero a little
## stronger against that kind.

const STARS: Array[int] = [10, 60, 250]
const BOSS_STARS: Array[int] = [1, 5, 15]
const DAMAGE: float = 0.02

static var _pages: Array[String] = []


## Every monster that can be met again and again, the weakest first. Helpers and the guests of the job trials have no page.
static func pages() -> Array[String]:
	if _pages.is_empty():
		for id: String in DB.monsters:
			var def: Dictionary = DB.monsters[id]
			if (DB.dungeons["bosses"] as Dictionary).has(id) if def.has("boss") else not def.has("summoned") and not def.has("sprite"):
				_pages.append(id)
		_pages.sort_custom(func(a: String, b: String) -> bool: return int(DB.monsters[a]["level"]) < int(DB.monsters[b]["level"]))
	return _pages


static func beaten(hero: CharacterData, id: String) -> int:
	# Heroes from before the book are at least known to have beaten their bosses.
	return maxi(int((hero.flags.get("book", {}) as Dictionary).get(id, 0)), int(hero.flags.has("boss_" + id)))


static func note(hero: CharacterData, id: String) -> void:
	if id not in pages():
		return
	if not hero.flags.has("book"):
		hero.flags["book"] = {}
	var before: int = stars(hero, id)
	hero.flags["book"][id] = beaten(hero, id) + 1
	if stars(hero, id) > before:
		Events.toast.emit("%s: star %d in your monster book" % [DB.monsters[id]["name"], stars(hero, id)], Color("ffe07a"))


static func steps(id: String) -> Array[int]:
	return BOSS_STARS if DB.monsters[id].has("boss") else STARS


static func stars(hero: CharacterData, id: String) -> int:
	var count: int = beaten(hero, id)
	return steps(id).filter(func(need: int) -> bool: return count >= need).size()


static func all_stars(hero: CharacterData) -> int:
	return pages().reduce(func(sum: int, id: String) -> int: return sum + stars(hero, id), 0)


static func met(hero: CharacterData) -> int:
	return pages().filter(func(id: String) -> bool: return beaten(hero, id) > 0).size()


static func damage_mult(hero: CharacterData, id: String) -> float:
	return 1.0 + DAMAGE * stars(hero, id) if DB.monsters.has(id) else 1.0


## The names of the places where it lives.
static func homes(id: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for map_id: String in DB.maps:
		if not DungeonMaps.is_dungeon(map_id) and (DB.maps[map_id]["spawns"] as Array).any(func(s: Dictionary) -> bool: return s["monster"] == id):
			found.append(str(DB.maps[map_id]["name"]))
	return found
