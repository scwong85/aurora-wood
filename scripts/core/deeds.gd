class_name Deeds
extends RefCounted
## Achievements. data/deeds.json names what is measured and how much of it; this class measures, and pays.
## In hero.flags: "tally" counts things, "told" are the deeds already announced, "deeds" the ones paid out.


## Everything the game reports to quests also comes here.
static func note(hero: CharacterData, type: String, target: String) -> void:
	var in_wood: bool = Game.world != null and Game.world.run != null
	match type:
		"kill":
			MonsterBook.note(hero, target)
			count(hero, "kills")
		"visit":
			if not DungeonMaps.is_dungeon(target):
				var places: Array = hero.flags.get("places", [])
				if target not in places:
					places.append(target)
					hero.flags["places"] = places
		"do": count(hero, target)
	Daily.note(hero, type, target, in_wood)
	check(hero)


static func count(hero: CharacterData, what: String, by: int = 1) -> void:
	if not hero.flags.has("tally"):
		hero.flags["tally"] = {}
	hero.flags["tally"][what] = int(hero.flags["tally"].get(what, 0)) + by


static func measure(hero: CharacterData, what: String) -> int:
	match what:
		"level": return hero.level
		"tier": return hero.tier()
		"quests": return hero.quests.values().filter(func(q: Dictionary) -> bool: return q.get("state") == "done").size()
		"places": return (hero.flags.get("places", []) as Array).size()
		"species": return MonsterBook.met(hero)
		"stars": return MonsterBook.all_stars(hero)
		"bosses": return MonsterBook.pages().filter(func(id: String) -> bool: return DB.monsters[id].has("boss") and MonsterBook.beaten(hero, id) > 0).size()
		"runs": return int(hero.flags.get("runs", 0))
		"depth": return int(hero.flags.get("deepest", 0))
		"streak": return int((hero.flags.get("daily", {}) as Dictionary).get("streak", 0))
	if what.begins_with("beat:"):
		return MonsterBook.beaten(hero, what.trim_prefix("beat:"))
	if what.begins_with("quest:"):
		return int(QuestLog.state(hero, what.trim_prefix("quest:")) == "done")
	return int((hero.flags.get("tally", {}) as Dictionary).get(what, 0))


static func progress(hero: CharacterData, id: String) -> int:
	return mini(measure(hero, str(DB.deeds[id]["measure"])), int(DB.deeds[id]["need"]))


## Reached once is reached for good, even if a streak ends before the reward is taken.
static func is_reached(hero: CharacterData, id: String) -> bool:
	if not DB.deeds.has(id):
		return false
	return id in hero.flags.get("told", []) or progress(hero, id) >= int(DB.deeds[id]["need"])


static func is_paid(hero: CharacterData, id: String) -> bool:
	return id in hero.flags.get("deeds", [])


## Announces what has been reached since the last look.
static func check(hero: CharacterData, quietly: bool = false) -> void:
	var told: Array = hero.flags.get("told", [])
	for id: String in DB.deeds:
		if id not in told and progress(hero, id) >= int(DB.deeds[id]["need"]):
			told.append(id)
			hero.flags["told"] = told
			if not quietly:
				Events.toast.emit("Achievement: " + str(DB.deeds[id]["name"]), Color("ffe07a"))
				if Costumes.of_deed(id) != "":
					Events.toast.emit("New costume: " + str(DB.costumes[Costumes.of_deed(id)]["name"]), Color("ffd1ec"))
				Sound.play("quest")
	Events.goals_changed.emit()


static func claim(hero: CharacterData, id: String) -> bool:
	if is_paid(hero, id) or not is_reached(hero, id) or not give(DB.deeds[id]["reward"]):
		return false
	hero.flags["deeds"] = (hero.flags.get("deeds", []) as Array) + [id]
	return true


## Coins, experience and items. Gives nothing at all when the bag has no room.
static func give(reward: Dictionary) -> bool:
	var hero: CharacterData = Game.hero
	if not hero.inventory.has_room(reward.get("items", [])):
		Game.toast("Make room in your bag first")
		return false
	for item: Dictionary in reward.get("items", []):
		hero.inventory.add_id(str(item["id"]), int(item["qty"]))
	hero.coins += int(reward.get("coins", 0))
	Sound.play("coin")
	Events.inventory_changed.emit()
	Game.give_exp(int(reward.get("exp", 0)))
	return true


## How many rewards wait for the hero.
static func waiting(hero: CharacterData) -> int:
	return DB.deeds.keys().filter(func(id: String) -> bool: return is_reached(hero, id) and not is_paid(hero, id)).size() + Daily.waiting(hero)


## 1250000 as 1,250,000.
static func grouped(number: int) -> String:
	var text: String = str(number)
	for at: int in range(text.length() - 3, 0, -3):
		text = text.insert(at, ",")
	return text


static func reward_text(reward: Dictionary) -> String:
	var parts: PackedStringArray = []
	if int(reward.get("exp", 0)) > 0:
		parts.append(grouped(int(reward["exp"])) + " EXP")
	if int(reward.get("coins", 0)) > 0:
		parts.append(grouped(int(reward["coins"])) + " coins")
	for item: Dictionary in reward.get("items", []):
		parts.append(DB.item_name(str(item["id"])) + ("" if int(item["qty"]) == 1 else " x%d" % int(item["qty"])))
	return ", ".join(parts)


# --- Titles -----------------------------------------------------------------------------------------

static func title_of(id: Variant) -> String:
	return str(DB.deeds[id].get("title", "")) if id is String and DB.deeds.has(id) else ""


## The title a hero wears, or "".
static func title(hero: CharacterData) -> String:
	return title_of(hero.flags.get("title", ""))


static func wear(hero: CharacterData, id: String) -> void:
	hero.flags["title"] = "" if hero.flags.get("title", "") == id else id
	Events.goals_changed.emit()
