extends GutTest
## Skill looks are data, so this checks that the data is complete and that no two skills look alike.

const PARTS: Array = ["cast", "strike", "impact", "shot", "field", "tick", "aura", "finish", "answer", "charged", "land",
	"gather", "stand", "rise", "burst", "frozen", "shatter", "shield", "echo", "hover", "stoop", "halo", "fan", "spear", "fold", "hop"]


func _entries() -> Dictionary:
	var out: Dictionary = {}
	for id: String in DB.effects:
		out[id] = DB.effects[id]
		for i: int in (DB.effects[id].get("combo", []) as Array).size():
			out["%s#%d" % [id, i]] = DB.effects[id]["combo"][i]
		if DB.effects[id].has("thrown"):
			out[id + "#thrown"] = DB.effects[id]["thrown"]
	return out


func test_every_name_in_a_recipe_exists() -> void:
	var probe: Fx = autofree(Fx.new())
	var entries: Dictionary = _entries()
	for id: String in entries:
		if not id.contains(":") and not id.contains("#") and id != "follow_up":
			assert_true(DB.skills.has(id), id + " is a skill")
		var look: Dictionary = entries[id]
		if look.has("gesture"):
			assert_true(PaperDoll.ANIMS.has(look["gesture"]), id + " gesture")
		for key: String in ["sound", "impact_sound", "finish_sound", "tick_sound", "land_sound"]:
			if look.has(key):
				assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % look[key]), "%s %s" % [id, key])
		if look.has("finish"):
			assert_true(look.has("finish_at"), id + " says when it finishes")
		for part: String in PARTS:
			for layer: Dictionary in look.get(part, []):
				assert_true(probe.has_method("_shape_" + str(layer["shape"])), "%s %s %s" % [id, part, layer["shape"]])


func test_no_two_skills_look_alike() -> void:
	var seen: Dictionary = {}
	var entries: Dictionary = _entries()
	for id: String in entries:
		if id.contains(":") and not id.contains("#"):
			continue
		# Shapes alone, without colours: a recolour does not count as a new look.
		var mix: Array = [entries[id].get("gesture", "")]
		for part: String in ["cast", "strike", "impact", "shot", "field"]:
			for layer: Dictionary in entries[id].get(part, []):
				mix.append("%s:%s:%s:%s:%s" % [part, layer["shape"], layer.get("n", 0), layer.get("r", layer.get("len", 0)), layer.get("sq", 1)])
		var key: String = str(mix)
		assert_false(seen.has(key), "%s looks like %s" % [id, seen.get(key, "")])
		seen[key] = id


func test_every_skill_has_its_own_icon() -> void:
	var seen: Dictionary = {}
	for id: String in DB.skills:
		var path: String = "res://assets/ui/skills/%s.png" % id
		assert_true(ResourceLoader.exists(path), id + " has an icon")
		var hash_value: int = hash((load(path) as Texture2D).get_image().get_data())
		assert_false(seen.has(hash_value), "%s shares its icon with %s" % [id, seen.get(hash_value, "")])
		seen[hash_value] = id


func test_every_usable_skill_has_a_look() -> void:
	for id: String in DB.skills:
		if DB.skills[id]["type"] != "passive":
			assert_true(DB.effects.has(id), id + " has a look")


func test_gesture_beats_match_their_frames() -> void:
	for id: String in PaperDoll.ANIMS:
		var def: Dictionary = PaperDoll.ANIMS[id]
		if def.has("beats"):
			assert_eq((def["beats"] as Array).size(), (def["frames"] as Array).size(), id)
		for frame: int in def["frames"]:
			assert_lt(frame, 96, id)


## Wings say "Fletcher". The others may show them for a moment where a skill is about them.
func test_only_the_fletcher_line_wears_wings() -> void:
	var seen: Array = []
	for id: String in DB.effects:
		for part: String in DB.effects[id]:
			if DB.effects[id][part] is Array:
				for layer: Dictionary in DB.effects[id][part]:
					if layer.get("shape", "") == "wings" and not id in seen:
						seen.append(id)
	seen.sort()
	assert_eq(seen, ["choir_of_dawn", "phoenix", "ten_thousand_feathers"])
