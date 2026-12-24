class_name QuestLog
extends RefCounted
## Quest rules over CharacterData.quests. State shape: {id: {"state": "active"|"done", "progress": [int]}}.


static func state(hero: CharacterData, id: String) -> String:
	return str((hero.quests.get(id, {}) as Dictionary).get("state", "none"))


static func is_available(hero: CharacterData, id: String) -> bool:
	if state(hero, id) != "none":
		return false
	var quest: Dictionary = DB.quests[id]
	if hero.level < int(quest.get("level", 1)):
		return false
	if quest.has("class_tier") and hero.tier() != int(quest["class_tier"]):
		return false
	for before: String in quest.get("after", []):
		if state(hero, before) != "done":
			return false
	return true


static func accept(hero: CharacterData, id: String) -> bool:
	if not is_available(hero, id):
		return false
	var progress: Array = []
	progress.resize((DB.quests[id]["objectives"] as Array).size())
	progress.fill(0)
	hero.quests[id] = {"state": "active", "progress": progress}
	return true


static func active(hero: CharacterData) -> Array[String]:
	var list: Array[String] = []
	for id: String in hero.quests:
		if DB.quests.has(id) and state(hero, id) == "active":
			list.append(id)
	return list


## Records a kill, visit or talk event. Returns true when any objective moved.
static func record(hero: CharacterData, type: String, target: String) -> bool:
	var changed: bool = false
	for id: String in active(hero):
		var objectives: Array = DB.quests[id]["objectives"]
		for i: int in objectives.size():
			var goal: Dictionary = objectives[i]
			var progress: Array = hero.quests[id]["progress"]
			if goal["type"] == type and goal["target"] == target and int(progress[i]) < int(goal.get("count", 1)):
				progress[i] = int(progress[i]) + 1
				changed = true
	return changed


static func progress_of(hero: CharacterData, id: String, index: int) -> int:
	var goal: Dictionary = DB.quests[id]["objectives"][index]
	if goal["type"] == "collect":
		return mini(hero.inventory.count(str(goal["target"])), int(goal["count"]))
	return int(hero.quests[id]["progress"][index])


static func is_complete(hero: CharacterData, id: String) -> bool:
	if state(hero, id) != "active":
		return false
	var objectives: Array = DB.quests[id]["objectives"]
	for i: int in objectives.size():
		if progress_of(hero, id, i) < int(objectives[i].get("count", 1)):
			return false
	return true


static func objective_text(goal: Dictionary) -> String:
	if goal.has("text"):
		return str(goal["text"])
	var target: String = str(goal["target"])
	match str(goal["type"]):
		"kill": return "Defeat " + str(DB.monsters[target]["name"])
		"collect": return "Collect " + DB.item_name(target)
		"visit": return "Reach " + str(DB.maps[target]["name"])
		"talk": return "Talk to " + str(DB.npcs[target]["name"])
	return target


## Pays out and closes the quest. Returns "" or the reason it could not be handed in.
static func turn_in(hero: CharacterData, id: String) -> String:
	if not is_complete(hero, id):
		return "Not finished yet"
	var quest: Dictionary = DB.quests[id]
	var rewards: Dictionary = quest.get("rewards", {})
	var needed: Dictionary = {}
	for reward: Dictionary in rewards.get("items", []):
		if not hero.inventory.can_add(str(reward["id"]), int(reward.get("qty", 1))):
			return "Make room in your bag first"
		var tab: String = Inventory.tab_of(str(reward["id"]))
		needed[tab] = int(needed.get(tab, 0)) + 1
	for tab: String in needed:
		if hero.inventory.free_slots(tab) < int(needed[tab]):
			return "Make room in your bag first"
	for goal: Dictionary in quest["objectives"]:
		if goal["type"] == "collect":
			hero.inventory.remove(str(goal["target"]), int(goal["count"]))
	for reward: Dictionary in rewards.get("items", []):
		hero.inventory.add_id(str(reward["id"]), int(reward.get("qty", 1)))
	hero.coins += int(rewards.get("coins", 0))
	var expand: Dictionary = rewards.get("expand", {})
	for tab: String in expand:
		hero.inventory.expand(tab, int(expand[tab]))
	hero.quests[id]["state"] = "done"
	return ""
