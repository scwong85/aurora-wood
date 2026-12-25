extends GutTest
## Costumes: looks only, open to everybody, and safe to load from a save or hear from a friend.


func _hero() -> CharacterData:
	return CharacterData.create("Mira", "classic")


func test_every_costume_is_complete() -> void:
	var styles: Dictionary = {}
	for id: String in DB.costumes:
		var def: Dictionary = DB.costumes[id]
		styles[def["style"]] = true
		assert_true(int(def.get("price", 0)) > 0 != def.has("deed"), id + " is either sold or earned")
		if def.has("deed"):
			assert_true(DB.deeds.has(def["deed"]), id)
		for part: String in ["hat", "top", "bottom", "cape"]:
			assert_true(ResourceLoader.exists("res://assets/sprites/hero/%s.png" % def[part]), "%s %s" % [id, part])
		for icon: String in WardrobeWindow.ICONS.values():
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.png" % def[icon]), "%s %s icon" % [id, icon])
		for part: String in ["hat", "cape"]:
			assert_true((GearSprite.poses()["pieces"] as Dictionary).has(def[part]), "%s knows its place" % def[part])
		for limit: String in ["level", "classes", "requires", "stats", "gender"]:
			assert_false(def.has(limit), "%s has no %s" % [id, limit])
	assert_eq(styles.size(), 3)


func test_a_costume_never_changes_stats_or_gear() -> void:
	var hero: CharacterData = _hero()
	hero.flags[TestBench.FLAG] = true
	var stats: Dictionary = hero.derived()
	var gear: Dictionary = hero.equipment.duplicate(true)
	for id: String in DB.costumes:
		assert_true(Costumes.wear_set(hero, id), id)
		assert_true(Costumes.wears_set(hero, id))
		assert_eq(hero.derived(), stats, id)
		assert_eq(hero.equipment, gear, id)


func test_every_class_can_wear_every_costume() -> void:
	var hero: CharacterData = _hero()
	hero.flags[TestBench.FLAG] = true
	for job: String in DB.classes:
		hero.class_id = job
		for id: String in DB.costumes:
			assert_true(Costumes.wear_set(hero, id), "%s as %s" % [id, job])


func test_buying_and_earning() -> void:
	var hero: CharacterData = _hero()
	assert_false(Costumes.wear(hero, "hat", "honey_keeper"), "not owned yet")
	hero.coins = Costumes.price("honey_keeper") - 1
	assert_false(Costumes.buy(hero, "honey_keeper"))
	hero.coins += 6
	assert_true(Costumes.buy(hero, "honey_keeper"))
	assert_eq(hero.coins, 5)
	hero.coins = 9999999
	assert_false(Costumes.buy(hero, "honey_keeper"), "only once")
	assert_false(Costumes.buy(hero, "first_snow"), "earned, not sold")
	assert_false(Costumes.buy(hero, "no_such_thing"))
	assert_eq(hero.coins, 9999999)
	assert_false(Costumes.owns(hero, "first_snow"))
	hero.flags["told"] = ["places_15"]
	assert_true(Costumes.owns(hero, "first_snow"), "comes with the achievement, also for older heroes")


func test_parts_mix_and_can_be_hidden() -> void:
	var hero: CharacterData = _hero()
	hero.flags[TestBench.FLAG] = true
	assert_true(Costumes.wear(hero, "hat", "deep_bell"))
	assert_true(Costumes.wear(hero, "cape", Costumes.HIDDEN))
	assert_false(Costumes.wear(hero, "outfit", Costumes.HIDDEN), "nobody goes without clothes")
	assert_false(Costumes.wear(hero, "weapon", "deep_bell"))
	var shown: Dictionary = Costumes.dressed({"hat": "straw_hat", "top": "linen_shirt", "cape": "meadow_cape", "shoes": "plain_shoes"}, hero.costume)
	assert_eq(shown["hat"]["look"], "hat_diver")
	assert_eq(shown["top"]["look"], "top_shirt")
	assert_false(shown.has("cape"))
	Costumes.wear(hero, "outfit", "first_snow")
	shown = Costumes.dressed({"top": "linen_shirt", "shoes": "plain_shoes", "gloves": "work_gloves"}, hero.costume)
	assert_eq(shown["bottom"]["look"], "bottom_snow")
	assert_false(shown.has("shoes") or shown.has("gloves"), "the outfit brings its own")


func test_the_doll_shows_the_costume_and_then_the_gear_again() -> void:
	var doll: PaperDoll = PaperDoll.new()
	add_child_autofree(doll)
	var gear: Dictionary = {"hat": "straw_hat", "top": "linen_shirt", "weapon": "wooden_sword"}
	for id: String in DB.costumes:
		doll.play("idle")
		doll.dress({"hair": 4}, gear, {"hat": id, "outfit": id, "cape": id})
		for layer: String in ["hat", "top", "bottom", "cape"]:
			assert_string_ends_with(doll._sprites[layer].texture.resource_path, "/%s.png" % DB.costumes[id][layer])
			assert_true(doll._sprites[layer].material.get_shader_parameter("painted"))
		assert_true(doll._sprites["weapon"].visible)
		for anim: String in PaperDoll.ANIMS:
			doll.play(anim, true)
	doll.dress({"hair": 7}, gear, {"hat": "blossom_dance"})
	assert_string_ends_with(doll._sprites["hair"].texture.resource_path, "hair_7.png", "a crown leaves curls alone")
	doll.dress({"hair": 7}, gear, {"hat": Costumes.HIDDEN})
	assert_false(doll._sprites["hat"].visible)
	doll.dress({"hair": 1}, gear, {"hat": "deep_bell"})
	assert_string_ends_with(doll._sprites["hair"].texture.resource_path, "hair_0.png", "long hair is tucked in")
	doll.dress({"hair": 7}, gear, {})
	assert_string_ends_with(doll._sprites["hat"].texture.resource_path, "hat_straw.png")
	assert_false(doll._sprites["hat"].material.get_shader_parameter("painted"))


func test_saves_keep_costumes_and_old_saves_load() -> void:
	var hero: CharacterData = _hero()
	hero.coins = 5000
	Costumes.buy(hero, "field_watcher")
	Costumes.wear_set(hero, "field_watcher")
	Costumes.wear(hero, "cape", Costumes.HIDDEN)
	var doc: Dictionary = SaveManager.decode(SaveManager.encode(hero))
	var loaded: CharacterData = CharacterData.from_dict(doc["character"])
	assert_eq(loaded.costume, hero.costume)
	assert_eq(loaded.wardrobe, ["field_watcher"])
	doc["character"].erase("costume")
	doc["character"].erase("wardrobe")
	loaded = CharacterData.from_dict(doc["character"])
	assert_eq(loaded.costume, {})
	assert_eq(loaded.wardrobe, [])
	for slot: String in hero.equipment:
		assert_eq(loaded.equipment[slot]["id"], hero.equipment[slot]["id"], slot)


func test_a_tampered_save_gives_nothing() -> void:
	var data: Dictionary = _hero().to_dict()
	data["costume"] = {"hat": "opening_night", "outfit": "hidden", "cape": 7, "nose": "field_watcher"}
	data["wardrobe"] = ["field_watcher", "field_watcher", "first_snow", "nothing", 3, null, {}]
	var hero: CharacterData = CharacterData.from_dict(data)
	assert_eq(hero.costume, {})
	assert_eq(hero.wardrobe, ["field_watcher"])
	for bad: Variant in ["hat", 5, null, [["hat"]], {"hat": ["x"]}]:
		data["costume"] = bad
		data["wardrobe"] = bad
		hero = CharacterData.from_dict(data)
		assert_eq(hero.costume, {}, str(bad))
		assert_eq(hero.wardrobe, [], str(bad))


func test_friends_can_only_name_real_costumes() -> void:
	assert_eq(Party.tidy({})["costume"], {})
	assert_eq(Party.tidy({"costume": "all"})["costume"], {})
	assert_eq(Party.tidy({"costume": {"hat": "deep_bell", "outfit": "../../secret", "cape": "hidden", "weapon": "deep_bell", "body": "x"}})["costume"], {"hat": "deep_bell", "cape": "hidden"})
	assert_eq(Party.tidy({"costume": {"hat": 3, "outfit": "hidden", "cape": {"a": 1}}})["costume"], {})


func test_a_friend_is_drawn_in_costume() -> void:
	Party.members[7] = Party.tidy({"name": "Pip", "gear": {"top": "linen_shirt"}, "costume": {"outfit": "lantern_moth", "hat": "lantern_moth"}})
	var ally: Ally = Ally.new()
	ally.id = 7
	add_child_autofree(ally)
	assert_string_ends_with(ally.doll._sprites["top"].texture.resource_path, "top_moth.png")
	assert_string_ends_with(ally.doll._sprites["hat"].texture.resource_path, "hat_moth.png")
	Party.members.erase(7)
