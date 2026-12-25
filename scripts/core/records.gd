class_name Records
extends RefCounted
## Best times in the Shifting Wood: each hero's own in hero.flags["best"], and a board for all heroes on this device.

const KEEP: int = 60
const DAILY_DEPTH: int = 3

static var path: String = "user://records.json"


static func key(step: String, depth: int, party: int) -> String:
	return (step if step != "endless" else "endless:%d" % depth) + ("+" if party > 1 else "")


static func best(hero: CharacterData, step: String, depth: int, party: int = 1) -> float:
	return float((hero.flags.get("best", {}) as Dictionary).get(key(step, depth, party), 0.0))


## Keeps the time of a finished run. Returns true when the hero has never been faster.
static func note(hero: CharacterData, run: DungeonRun) -> bool:
	if run.daily >= 0:
		var before: Dictionary = hero.flags.get("day_best", {})
		if int(before.get("day", -1)) == run.daily and float(before["time"]) <= run.time:
			return false
		hero.flags["day_best"] = {"day": run.daily, "time": run.time}
		return true
	var id: String = str(run.step["id"])
	var old: float = best(hero, id, run.depth, run.party)
	if old > 0.0 and old <= run.time:
		return false
	if not hero.flags.has("best"):
		hero.flags["best"] = {}
	hero.flags["best"][key(id, run.depth, run.party)] = run.time
	if run.endless() and Game.slot >= 0 and not TestBench.active(hero):
		_post({"name": hero.name, "class": hero.class_id, "depth": run.depth, "party": run.party, "time": run.time, "day": Daily.today()})
	return true


static func board() -> Array:
	if not FileAccess.file_exists(path):
		return []
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Array:
		return []
	return (read as Array).filter(func(one: Variant) -> bool:
		return one is Dictionary and one.get("name") is String and one.get("class") is String and ["depth", "party", "time", "day"].all(func(part: String) -> bool:
			return one.get(part) is float))


## One line for each hero, depth and size of party. The deepest first, then the fastest.
static func _post(entry: Dictionary) -> void:
	var all: Array = board().filter(func(one: Dictionary) -> bool:
		return not (one["name"] == entry["name"] and int(one["depth"]) == entry["depth"] and (int(one["party"]) > 1) == (entry["party"] > 1)))
	all.append(entry)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"]) if int(a["depth"]) == int(b["depth"]) else int(a["depth"]) > int(b["depth"]))
	SaveManager.write_safely(path, JSON.stringify(all.slice(0, KEEP)))


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


# --- The wood of the day --------------------------------------------------------------------------

## Everybody who may enter the same stretch of the wood meets the same paths, monsters and boss today.
static func daily_run(hero: CharacterData) -> DungeonRun:
	var step: String = ""
	for one: Dictionary in DungeonRun.steps():
		if hero.level >= int(one["level"]):
			step = str(one["id"])
	if step == "":
		return null
	var run: DungeonRun = DungeonRun.create(step, hero.level, DAILY_DEPTH, hash(["wood", Daily.today(), step]))
	run.daily = Daily.today()
	return run


static func daily_time(hero: CharacterData) -> float:
	var best_today: Dictionary = hero.flags.get("day_best", {})
	return float(best_today["time"]) if int(best_today.get("day", -1)) == Daily.today() else 0.0
