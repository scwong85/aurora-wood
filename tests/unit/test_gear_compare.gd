extends GutTest
## Gear against what the hero wears now.


func before_each() -> void:
	Game.hero = CharacterData.create("Testa", "relaxed")
	Game.hero.equipment.clear()


func after_each() -> void:
	Game.hero = null


func _slot_items(slot: String, amount: int) -> Array:
	var ids: Array = DB.items.keys().filter(func(id: String) -> bool: return DB.item(id).get("slot", "") == slot and not DB.item(id).has("set"))
	return ids.slice(0, amount).map(func(id: String) -> Dictionary: return ItemFactory.create(id))


func test_a_better_and_a_worse_piece() -> void:
	var worn: Dictionary = ItemFactory.create("wooden_sword")
	Game.hero.equipment["weapon"] = worn
	assert_eq(GearCompare.with_worn(worn), {}, "not with itself")
	assert_eq(GearCompare.with_worn(ItemFactory.create("red_potion")), {})
	var better: Dictionary = ItemFactory.create("wooden_sword")
	better["bonus"] = {"wa": 5}
	assert_string_contains(ItemFactory.describe(better, true), "(+5)")
	assert_string_contains(ItemFactory.describe(better, true), "Compared with " + ItemFactory.display_name(worn))
	assert_string_contains(ItemFactory.describe(better, true, true), "[color=")
	assert_false("(+5)" in ItemFactory.describe(better))
	worn["bonus"] = {"wa": 7, "luk": 3}
	assert_string_contains(ItemFactory.describe(better, true), "(-2)")
	assert_string_contains(ItemFactory.describe(better, true), "LUK: none (-3)", "what would be lost")


func test_two_hands_take_the_place_of_a_shield() -> void:
	var shield: Dictionary = _slot_items("shield", 1)[0]
	Game.hero.equipment["weapon"] = ItemFactory.create("wooden_sword")
	Game.hero.equipment["shield"] = shield
	var big: String = DB.items.keys().filter(func(id: String) -> bool:
		return DB.item(id).get("slot", "") == "weapon" and CharacterData.weapon_type_of(id).get("two_handed", false))[0]
	assert_eq(GearCompare.with_worn(ItemFactory.create(big))["instead"].size(), 2)
	Game.hero.equipment.erase("shield")
	Game.hero.equipment["weapon"] = ItemFactory.create(big)
	assert_string_contains(ItemFactory.describe(shield, true), "both hands")


func test_rings_take_a_free_finger_first() -> void:
	var rings: Array = _slot_items("ring", 3)
	Game.hero.equipment["ring1"] = rings[0]
	assert_eq(GearCompare.with_worn(rings[2])["instead"], [])
	Game.hero.equipment["ring2"] = rings[1]
	assert_eq(GearCompare.with_worn(rings[2])["instead"], [ItemFactory.display_name(rings[0])])


func test_a_set_that_would_break_is_named() -> void:
	var set_id: String = DB.sets.keys()[0]
	var piece: String = DB.sets[set_id]["pieces"][0]
	var slot: String = DB.item(piece)["slot"]
	Game.hero.equipment[slot if slot != "ring" else "ring1"] = ItemFactory.create(piece)
	var other: Dictionary = _slot_items(slot, 1)[0]
	assert_eq(GearCompare.with_worn(other)["sets"], {set_id: [1, 0]})
	assert_eq(GearCompare.with_worn(ItemFactory.create(piece))["sets"], {}, "the same piece again changes nothing")


func test_upgrades_show_on_the_piece_and_its_icon() -> void:
	var sword: Dictionary = ItemFactory.create("wooden_sword")
	var most: int = int(sword["slots"])
	assert_eq(ItemFactory.describe_upgrades(sword), "Upgrades: %d left" % most)
	var icon: SlotButton = add_child_autofree(SlotButton.new())
	icon.show_item(sword)
	assert_eq(icon._count.text, "")
	sword["ups"] = 2
	sword["slots"] = most - 3
	sword["bonus"] = {"wa": 4}
	assert_eq(ItemFactory.describe_upgrades(sword), "Upgrades: 2 worked, 1 failed, %d left" % (most - 3))
	assert_string_contains(ItemFactory.describe(sword), "Weapon Attack: +21 (17 +4)")
	assert_string_contains(ItemFactory.describe(sword, false, true), "(17 [color=#%s]+4[/color])" % UiTheme.ADDED.to_html(false))
	assert_eq(ItemFactory.describe_added(sword), "Weapon Attack +4")
	icon.show_item(sword)
	assert_eq(icon._count.text, "+2")
	icon.show_item(ItemFactory.create("red_potion", 5))
	assert_eq(icon._count.text, "5")
