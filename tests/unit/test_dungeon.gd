extends GutTest
## Random dungeons and crafting, without a world.


func _runs(amount: int) -> Array[DungeonRun]:
	var runs: Array[DungeonRun] = []
	for i: int in amount:
		var step: Dictionary = DungeonRun.steps()[i % 4]
		runs.append(DungeonRun.create(step["id"], int(step["level"]) + i % 9, 1 + i, 1000 + i))
	return runs


func test_every_random_area_can_be_crossed_and_cleared() -> void:
	for run: DungeonRun in _runs(60):
		assert_eq(run.areas.size(), int(run.step["areas"]) + 1)
		for area: Dictionary in run.areas:
			var map: MapData = MapData.new(area)
			var start: Vector2i = Vector2i(area["start"][0], area["start"][1])
			var label: String = "seed %d %s" % [run.seed_value, area["id"]]
			assert_true(map.is_surface(start), label)
			var seen: Dictionary = Reach.from(map, start)
			assert_true(seen.has(Vector2i(area["gate"][0], area["gate"][1])), label + " gate")
			assert_eq(Reach.traps(map, start, [Vector2i(area["gate"][0], area["gate"][1])]), [], label + " has no pit without a way out")
			for spawn: Dictionary in area["spawns"]:
				var cell: Vector2i = Vector2i(int(spawn["x"]), int(spawn["y"]))
				assert_true(seen.has(cell), "%s %s at %s" % [label, spawn["monster"], cell])
				assert_true(DB.monsters.has(spawn["monster"]))
			assert_gt(area["spawns"].size(), 0)


func test_the_same_seed_gives_the_same_wood() -> void:
	var one: DungeonRun = DungeonRun.create("endless", 100, 7, 99)
	assert_eq(one.areas, DungeonRun.create("endless", 100, 7, 99).areas)
	assert_eq(one.omens.size(), 2)
	assert_ne(one.areas, DungeonRun.create("endless", 100, 7, 100).areas)


func test_monsters_fit_the_level_of_the_run() -> void:
	var run: DungeonRun = DungeonRun.create("near", 40, 1, 5)
	for id: String in DB.monsters:
		if DB.monsters[id].has("boss") or DB.monsters[id].has("summoned") or DB.monsters[id].has("sprite"):
			continue
		var def: Dictionary = run.scaled(id)
		for stat: String in ["hp", "attack"]:
			assert_between(float(def[stat]) / DungeonRun.curve(stat, 40), 0.25, 3.0, "%s %s" % [id, stat])
	var deep: DungeonRun = DungeonRun.create("endless", 100, 11, 5)
	assert_gt(deep.scaled("owlbear")["hp"], 2 * int(DB.monsters["owlbear"]["hp"]))
	assert_eq(int(DB.monsters["owlbear"]["level"]), 97, "the original stays as it was")


func test_early_bosses_stay_a_fight_at_a_high_level() -> void:
	for id: String in DB.monsters:
		var def: Dictionary = DB.monsters[id]
		if not def.has("boss"):
			continue
		assert_eq(int(DungeonRun.at_level(id, int(def["level"]))["hp"]), int(def["hp"]), id)
		if int(def["level"]) <= 70:
			assert_gt(float(DungeonRun.at_level(id, 100)["hp"]), 85.0 * DungeonRun.curve("hp", 100), id)


func test_chests_hold_real_things_the_hero_can_use() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for run: DungeonRun in _runs(24):
		var hero: CharacterData = CharacterData.create("Chesty", "relaxed")
		TestBench.rebuild(hero, "wyrmlord" if run.level >= 90 else "lancer", run.level, true, true)
		for last: bool in [true, false]:
			for item: Dictionary in run.chest(rng, hero, last):
				assert_true(item["id"] == "" or DB.items.has(item["id"]), str(item["id"]))
				assert_gt(int(item["qty"]), 0)
				if item["id"] != "":
					assert_false(hero.equip_problem(item["id"]).begins_with("Only"), item["id"])


func test_every_recipe_is_complete() -> void:
	for id: String in DB.recipes:
		var recipe: Dictionary = DB.recipes[id]
		assert_true(CraftWindow.PAGES.has(recipe["kind"]), id)
		assert_true(DB.items.has(recipe["item"]), id)
		assert_gt(int(recipe["coins"]), 0)
		for need: String in recipe["needs"]:
			assert_true(DB.items.has(need), need)
			assert_true(need.begins_with("dream_") or DB.drops.values().any(func(t: Dictionary) -> bool:
				return t["items"].any(func(e: Dictionary) -> bool: return e["id"] == need)), need + " can be found")


func test_crafting_uses_up_materials_and_never_makes_worse_gear() -> void:
	var hero: CharacterData = CharacterData.create("Smith", "relaxed")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var recipe: Dictionary = DB.recipes["dawnwood_sword"]
	assert_eq(Crafting.craft(hero, "dawnwood_sword", rng), {})
	hero.coins = int(recipe["coins"])
	for need: String in recipe["needs"]:
		hero.inventory.add_id(need, int(recipe["needs"][need]))
	var made: Dictionary = Crafting.craft(hero, "dawnwood_sword", rng)
	assert_eq(hero.coins, 0)
	for need: String in recipe["needs"]:
		assert_eq(hero.inventory.count(need), 0)
	var plain: Dictionary = DB.item("dawnwood_sword")["stats"]
	var stats: Dictionary = ItemFactory.total_stats(made)
	for stat: String in plain:
		assert_between(float(stats[stat]), float(plain[stat]), roundf(float(plain[stat]) * 1.2) + 0.5)
	assert_ne(Crafting.quality(made), "")
	var loaded: CharacterData = CharacterData.from_dict(JSON.parse_string(JSON.stringify(hero.to_dict())))
	assert_eq(ItemFactory.total_stats(loaded.inventory.slots("equip")[0]), stats)


func test_taking_gear_apart() -> void:
	var hero: CharacterData = CharacterData.create("Scrap", "relaxed")
	hero.inventory.add_id("dawncrown_boots")
	assert_eq(Crafting.salvage(hero, 0), {"dream_dust": 28, "dream_thread": 2})
	assert_eq(hero.inventory.count("dream_dust"), 28)
	assert_eq(hero.inventory.count("dawncrown_boots"), 0)


func test_buying_gear_to_take_apart_is_no_bargain() -> void:
	for shop: String in DB.shops:
		for id: String in DB.shops[shop]:
			if DB.item(id)["tab"] == "equip":
				assert_gt(int(DB.item(id)["price"]), ItemFactory.sell_price("dream_dust") * int(Crafting.scrap(ItemFactory.create(id))["dream_dust"]))
