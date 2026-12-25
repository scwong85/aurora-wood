extends WorldTest
## The shared trunk and the stylist, used through their windows.

const HERE: String = "user://test_services"

var ui: GameUi = null


func before_each() -> void:
	SaveManager.root = HERE


func after_each() -> void:
	if is_instance_valid(ui):
		ui.free()
	await super()
	if not DirAccess.dir_exists_absolute(HERE):
		SaveManager.root = "user://saves"
		return
	for file: String in DirAccess.get_files_at(HERE):
		DirAccess.remove_absolute(HERE + "/" + file)
	DirAccess.remove_absolute(HERE)
	SaveManager.root = "user://saves"


func _visit(town: String, mode: String = "relaxed") -> void:
	await start(town, "vanguard", 20, mode)
	ui = GameUi.new()
	ui.world = world
	add_child(ui)
	await wait_physics_frames(2)


func test_every_town_has_a_porter() -> void:
	for map: Dictionary in DB.maps.values():
		if map["town"]:
			assert_true((map["npcs"] as Array).any(func(npc: Dictionary) -> bool: return npc["id"] == "porter_mabbit"), map["id"])


func test_items_and_coins_cross_between_heroes() -> void:
	await _visit("hearthwick")
	Game.hero.inventory.add_id("red_potion", 7)
	Game.hero.coins = 5000
	var had: int = Game.hero.inventory.count("red_potion")
	ui.open_storage()
	var window: StorageWindow = ui._window
	window._open_tab("use")
	var at: int = Game.hero.inventory.slots("use").find_custom(func(slot: Dictionary) -> bool: return slot.get("id", "") == "red_potion")
	window._store(at)
	window._move_coins(1000, 1)
	assert_eq(Game.hero.inventory.count("red_potion"), 0)
	assert_eq(Game.hero.coins, 4000)

	Game.hero = CharacterData.create("Second", "relaxed")
	var other: Storage = Storage.open("relaxed")
	assert_eq(other.coins, 1000)
	assert_eq(other.used(), 1)
	assert_eq(other.take(Game.hero, 0), "")
	assert_eq(other.move_coins(Game.hero, -9999), -1000)
	assert_gte(Game.hero.inventory.count("red_potion"), had)
	assert_eq(Storage.open("relaxed").used(), 0)


func test_difficulties_and_test_heroes_keep_separate_trunks() -> void:
	var hero: CharacterData = CharacterData.create("Plain", "relaxed")
	Game.hero = hero
	hero.inventory.add_id("red_potion", 3)
	var trunk: Storage = Storage.open("relaxed")
	var at: int = hero.inventory.slots("use").find_custom(func(slot: Dictionary) -> bool: return not slot.is_empty())
	assert_eq(trunk.put(hero, "use", at), "")
	assert_eq(Storage.open("relaxed").used(), 1)
	assert_eq(Storage.open("hardcore").used(), 0)
	hero.flags[TestBench.FLAG] = true
	assert_eq(Storage.group_for(hero), "test")


func test_a_full_trunk_and_a_full_bag_move_nothing() -> void:
	var hero: CharacterData = CharacterData.create("Plain", "relaxed")
	Game.hero = hero
	var trunk: Storage = Storage.open("relaxed")
	for i: int in Storage.SLOTS:
		trunk.slots[i] = ItemFactory.create("wooden_sword")
	hero.inventory.add_id("wooden_sword")
	var at: int = hero.inventory.slots("equip").find_custom(func(slot: Dictionary) -> bool: return not slot.is_empty())
	assert_ne(trunk.put(hero, "equip", at), "")
	assert_false((hero.inventory.slots("equip")[at] as Dictionary).is_empty())
	while hero.inventory.add_id("wooden_sword"):
		pass
	assert_ne(trunk.take(hero, 0), "")
	assert_eq(trunk.used(), Storage.SLOTS)


func test_a_trunk_that_cannot_be_written_keeps_items_where_they_were() -> void:
	var hero: CharacterData = CharacterData.create("Plain", "relaxed")
	Game.hero = hero
	hero.coins = 500
	hero.inventory.add_id("red_potion", 3)
	var had: Dictionary = hero.inventory.to_dict()
	var trunk: Storage = Storage.open("relaxed")
	trunk.slots[5] = ItemFactory.create("wooden_sword")
	trunk.coins = 50
	SaveManager.root = "res://project.godot/nowhere"
	var at: int = hero.inventory.slots("use").find_custom(func(slot: Dictionary) -> bool: return not slot.is_empty())
	assert_ne(trunk.put(hero, "use", at), "")
	assert_ne(trunk.take(hero, 5), "")
	assert_eq(trunk.move_coins(hero, 100), 0)
	assert_eq(trunk.move_coins(hero, -50), 0)
	assert_engine_error_count(4, "one complaint per attempt")
	assert_eq(hero.inventory.to_dict(), had)
	assert_eq([hero.coins, trunk.coins, trunk.used()], [500, 50, 1])


func test_a_damaged_trunk_falls_back_and_is_never_overwritten() -> void:
	var trunk: Storage = Storage.open("classic")
	trunk.coins = 10
	trunk.save()
	trunk.coins = 20
	trunk.save()
	var path: String = Storage.path_for("classic")
	FileAccess.open(path, FileAccess.WRITE).store_string("{ broken")
	assert_eq(Storage.open("classic").coins, 10)
	FileAccess.open(path + ".bak", FileAccess.WRITE).store_string("also broken")
	assert_false(Storage.readable("classic"))
	await _visit("hearthwick", "classic")
	ui.open_storage()
	assert_null(ui._window)
	assert_eq(FileAccess.get_file_as_string(path), "{ broken")


func test_the_stylist_charges_only_for_a_kept_look() -> void:
	await _visit("hearthwick")
	Game.hero.coins = StylistWindow.cost() + 5
	var before: Dictionary = Game.hero.look.duplicate()
	ui.open_stylist()
	var window: StylistWindow = ui._window
	assert_true(window._pay.disabled)
	window._turn("hair", 5)
	assert_eq(Game.hero.look, before)
	window._keep()
	assert_eq(Game.hero.coins, 5)
	assert_eq(int(Game.hero.look["hair"]), (int(before["hair"]) + 5) % PaperDoll.HAIR_STYLES)
	window._turn("hair", 1)
	window._keep()
	assert_eq(Game.hero.coins, 5, "no coins, no haircut")


func test_the_wardrobe_sells_and_dresses() -> void:
	await _visit("hearthwick")
	Game.hero.coins = 1200
	ui._toggle("menu_equipment")
	(ui._window as EquipmentWindow).ui.open_wardrobe()
	await wait_process_frames(2)
	var window: WardrobeWindow = ui._window
	var focus: Control = get_viewport().gui_get_focus_owner()
	assert_true(focus is BaseButton and window.is_ancestor_of(focus), "a button has the focus")
	window._buy("field_watcher")
	assert_eq(Game.hero.coins, 1200, "only a stylist sells")
	window._try_set("deep_bell")
	assert_string_ends_with(window._doll._sprites["hat"].texture.resource_path, "hat_diver.png")
	assert_eq(Game.hero.costume, {}, "trying on changes nothing")
	ui.open_wardrobe(true)
	window = ui._window
	var stats: Dictionary = Game.hero.derived()
	window._buy("field_watcher")
	assert_eq(Game.hero.coins, 0)
	assert_eq(Game.hero.costume, {"hat": "field_watcher", "outfit": "field_watcher", "cape": "field_watcher"})
	assert_string_ends_with(Game.player.doll._sprites["top"].texture.resource_path, "top_field.png", "the hero in the world changes too")
	assert_eq(Game.hero.derived(), stats)
	window._press_part("field_watcher", "hat")
	assert_false(Game.hero.costume.has("hat"))
	window._put_on("cape", Costumes.HIDDEN)
	assert_eq(Game.hero.costume, {"outfit": "field_watcher", "cape": "hidden"})
	window._buy("honey_keeper")
	assert_false(Costumes.owns(Game.hero, "honey_keeper"), "no coins, no costume")
	window._take_off()
	assert_eq(Game.hero.costume, {})
	assert_string_ends_with(Game.player.doll._sprites["top"].texture.resource_path, "top_shirt.png")
	window._turn()
	assert_eq(window._doll.anim, "walk")


func test_aurora_hair_must_be_earned() -> void:
	Game.hero = CharacterData.create("Plain", "relaxed")
	var plain: int = StylistWindow.options("hair_color")
	Game.hero.flags[PaperDoll.AURORA_FLAG] = true
	assert_eq(StylistWindow.options("hair_color"), plain + 1)
	var doll: PaperDoll = PaperDoll.new()
	add_child_autofree(doll)
	doll.dress({"skin": 0, "hair": 1, "hair_color": plain}, {})
	doll.playing = true
	var shades: Dictionary = {}
	for i: int in 40:
		await wait_process_frames(1)
		shades[doll._sprites["hair"].modulate] = true
	assert_gt(shades.size(), 5)


func test_all_hair_is_drawn_and_tall_hair_fits_under_hats() -> void:
	var doll: PaperDoll = PaperDoll.new()
	add_child_autofree(doll)
	for hair: int in PaperDoll.HAIR_STYLES:
		doll.dress({"skin": 0, "hair": hair, "hair_color": 0}, {})
		assert_string_ends_with(doll._sprites["hair"].texture.resource_path, "hair_%d.png" % hair)
	doll.dress({"skin": 0, "hair": 7, "hair_color": 0}, {"hat": "straw_hat"})
	assert_string_ends_with(doll._sprites["hair"].texture.resource_path, "hair_7_hat.png")


func test_quests_grow_the_bag_to_its_limit() -> void:
	var size: int = Inventory.START_SLOTS
	for quest: Dictionary in DB.quests.values():
		size += int((quest["rewards"].get("expand", {}) as Dictionary).get("equip", 0))
	assert_eq(size, Inventory.MAX_SLOTS)
