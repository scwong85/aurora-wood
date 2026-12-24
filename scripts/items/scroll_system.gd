class_name ScrollSystem
extends RefCounted
## Applies upgrade scrolls to equipment instances.

enum Result { INVALID, SUCCESS, FAILED, DESTROYED, PROTECTED }


static func can_apply(scroll: Dictionary, item: Dictionary) -> bool:
	var def: Dictionary = DB.item(str(item.get("id", "")))
	if def.get("tab", "") != "equip" or not scroll.has("scroll"):
		return false
	var spec: Dictionary = scroll["scroll"]
	if spec.get("clean_slate", false):
		return int(item["slots"]) + int(item["ups"]) < int(def.get("upgrade_slots", 0))
	if int(item.get("slots", 0)) <= 0:
		return false
	return def["slot"] in spec["targets"]


## Mutates `item`. The caller removes the scroll, a used charm, and a destroyed item.
static func apply(scroll: Dictionary, item: Dictionary, rules: DifficultyRules, has_charm: bool,
		rng: RandomNumberGenerator) -> Result:
	if not can_apply(scroll, item):
		return Result.INVALID
	var spec: Dictionary = scroll["scroll"]
	var success: bool = rng.randf() * 100.0 < float(spec["rate"])
	if spec.get("clean_slate", false):
		if success:
			item["slots"] = int(item["slots"]) + 1
		return Result.SUCCESS if success else Result.FAILED
	item["slots"] = int(item["slots"]) - 1
	if success:
		item["ups"] = int(item["ups"]) + 1
		var bonus: Dictionary = item["bonus"]
		for key: String in spec["stats"]:
			bonus[key] = int(bonus.get(key, 0)) + int(spec["stats"][key])
		return Result.SUCCESS
	if rules.scrolls_can_destroy and rng.randf() < float(spec.get("destroy_chance", 0.0)):
		return Result.PROTECTED if has_charm else Result.DESTROYED
	return Result.FAILED
