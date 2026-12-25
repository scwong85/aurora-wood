class_name Daily
extends RefCounted
## Three small tasks a day. They come from the date and the hero's level, so friends of one level share them.
## The state lives in hero.flags["daily"].

const FROM_LEVEL: int = 10
const EXP_SHARE: float = 0.08
const LONG_STREAK: int = 7

## Tests set this instead of waiting for tomorrow.
static var fixed_day: int = -1


## Days since 1970 on the player's own clock.
static func today() -> int:
	if fixed_day >= 0:
		return fixed_day
	var date: Dictionary = Time.get_date_dict_from_system()
	return floori(Time.get_unix_time_from_datetime_dict({"year": date["year"], "month": date["month"], "day": date["day"], "hour": 0, "minute": 0, "second": 0}) / 86400.0)


## Seconds until the next tasks.
static func wait() -> int:
	var now: Dictionary = Time.get_time_dict_from_system()
	return 86400 - int(now["hour"]) * 3600 - int(now["minute"]) * 60 - int(now["second"])


## The day's tasks, new ones if the day has changed. Setting the clock back brings nothing new.
static func state(hero: CharacterData) -> Dictionary:
	var now: Dictionary = hero.flags.get("daily", {})
	if hero.level < FROM_LEVEL or int(now.get("day", -1)) >= today():
		return now
	var streak: int = int(now.get("streak", 0)) if int(now.get("last", -2)) == today() - 1 else 0
	now = {"day": today(), "level": hero.level, "tasks": roll(hero.level, today()), "chest": false, "streak": streak, "last": int(now.get("last", -2))}
	hero.flags["daily"] = now
	return now


static func roll(level: int, day: int) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([day, level])
	var prey: Array[String] = near(level)
	var tasks: Array = [_task("hunt", rng.randi_range(5, 7) * 5, prey[rng.randi_range(0, prey.size() - 1)])]
	var big: Array = [["many", 90], ["champion" if level >= 30 else "many", 1 if level >= 30 else 90]]
	if level >= 20:
		big.append(["boss", 1])
	if level >= 30:
		big.append_array([["wood", 1], ["wood", 1]])
	tasks.append(_task.callv(big[rng.randi_range(0, big.size() - 1)]))
	var light: Array = [["walk", 6], ["scroll", 2], ["salvage", 5]]
	if level >= 30:
		light.append(["craft", 1])
	tasks.append(_task.callv(light[rng.randi_range(0, light.size() - 1)]))
	return tasks


static func _task(kind: String, need: int, target: String = "") -> Dictionary:
	return {"kind": kind, "need": need, "target": target, "have": 0, "paid": false}


## Monsters out in the world that suit a level.
static func near(level: int) -> Array[String]:
	var found: Array[String] = []
	for id: String in MonsterBook.pages():
		var at: int = int(DB.monsters[id]["level"])
		if not DB.monsters[id].has("boss") and at <= maxi(level + 1, 1) and at >= level - 9:
			found.append(id)
	return found


static func text(task: Dictionary) -> String:
	match str(task["kind"]):
		"hunt": return "Defeat %d x %s" % [int(task["need"]), DB.monsters[task["target"]]["name"]]
		"many": return "Defeat %d monsters near your level" % int(task["need"])
		"champion": return "Defeat a champion in the Shifting Wood"
		"boss": return "Defeat a boss near your level"
		"wood": return "Come to the end of the Shifting Wood"
		"walk": return "Visit %d different places" % int(task["need"])
		"scroll": return "Use %d scrolls on gear" % int(task["need"])
		"salvage": return "Take apart %d pieces of gear at Brindle's" % int(task["need"])
		"craft": return "Make something at Brindle's"
	return ""


static func note(hero: CharacterData, type: String, target: String, in_wood: bool = false) -> void:
	var now: Dictionary = state(hero)
	for task: Dictionary in now.get("tasks", []):
		if int(task["have"]) >= int(task["need"]):
			continue
		var fits: bool = false
		match str(task["kind"]):
			"hunt": fits = type == "kill" and target == task["target"]
			"many": fits = type == "kill" and (in_wood or int(DB.monsters[target]["level"]) >= hero.level - 10)
			"boss": fits = type == "kill" and DB.monsters[target].has("boss") and (in_wood or int(DB.monsters[target]["level"]) >= hero.level - 25)
			"walk":
				var seen: Array = task.get("seen", [])
				fits = type == "visit" and not DungeonMaps.is_dungeon(target) and target not in seen
				if fits:
					task["seen"] = seen + [target]
			_: fits = type == "do" and target == task["kind"]
		if fits:
			task["have"] = int(task["have"]) + 1
			if int(task["have"]) >= int(task["need"]):
				Events.toast.emit("Today's task is done: " + text(task), Color("c9f0a8"))


static func is_done(task: Dictionary) -> bool:
	return int(task["have"]) >= int(task["need"])


## What one task pays, for the level the hero had in the morning.
static func pay(now: Dictionary) -> Dictionary:
	var level: int = int(now["level"])
	return {"exp": roundi(Formulas.exp_to_next(level, DB.exp_table) * EXP_SHARE) if level < DB.level_cap() else 0, "coins": level * level * 12,
		"items": [{"id": "dream_dust", "qty": 3}] if level >= 30 else [{"id": "red_potion", "qty": 5}]}


## What the chest for all three holds. Every seventh day in a row it is a better one.
static func chest(now: Dictionary) -> Dictionary:
	var level: int = int(now["level"])
	var scrolls: Array[String] = ["weapon_scroll_60", "armor_scroll_60", "glove_scroll_60", "accessory_scroll_60"]
	var items: Array = [{"id": scrolls[int(now["day"]) % scrolls.size()], "qty": 1}]
	if level >= 60:
		items.append({"id": "dream_thread", "qty": 1})
	if (int(now["streak"]) + int(not now["chest"])) % LONG_STREAK == 0:
		items.append({"id": "dream_heart" if level >= 90 else "protection_charm", "qty": 1})
	return {"exp": 0, "coins": level * level * 20, "items": items}


static func chest_ready(now: Dictionary) -> bool:
	return not now.is_empty() and not now["chest"] and (now["tasks"] as Array).all(is_done)


static func claim(hero: CharacterData, index: int) -> bool:
	var now: Dictionary = state(hero)
	var task: Dictionary = now["tasks"][index]
	if task["paid"] or not is_done(task) or not Deeds.give(pay(now)):
		return false
	task["paid"] = true
	return true


static func claim_chest(hero: CharacterData) -> bool:
	var now: Dictionary = state(hero)
	if not chest_ready(now) or not Deeds.give(chest(now)):
		return false
	now["chest"] = true
	now["streak"] = int(now["streak"]) + 1
	now["last"] = int(now["day"])
	Deeds.count(hero, "days")
	return true


static func waiting(hero: CharacterData) -> int:
	var now: Dictionary = state(hero)
	return (now.get("tasks", []) as Array).filter(func(t: Dictionary) -> bool: return is_done(t) and not t["paid"]).size() + int(chest_ready(now))
