extends GutTest
## Every piece of gear has its pictures, and better gear looks better.

const SHEETS: String = "res://assets/sprites/hero/%s.png"
const ICONS: String = "res://assets/ui/icons/%s.png"


func _worn(slot: String) -> Array:
	var list: Array = DB.items.values().filter(func(def: Dictionary) -> bool: return def.has("look") and def["slot"] == slot)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["level"] < b["level"])
	return list


## "sword_4" and "top_heavy_4" are tier 4. The oldest designs carry no number and count as 1.
func _design(look: String) -> int:
	return int(look.right(1)) if look.right(1).is_valid_int() else 1


## Weapons have six designs. Clothes keep the fourth one at tier 5, and what shows most gets a fifth at tier 6.
func _design_for(slot: String, tier: int) -> int:
	return tier if slot == "weapon" else mini(tier, 4) + int(tier == 6 and slot in ["hat", "top", "cape", "shield"])


func test_every_piece_has_its_pictures() -> void:
	for id: String in DB.items:
		var def: Dictionary = DB.items[id]
		if def["tab"] != "equip":
			continue
		assert_true(ResourceLoader.exists(ICONS % def["icon"]), id + " icon")
		for key: String in ["tint", "trim", "gem"]:
			assert_true(Color.html_is_valid(str(def.get(key, ""))), "%s %s" % [id, key])
		assert_between(int(def.get("art_tier", 0)), 1, 6, id)
		if def["slot"] in PaperDoll.LAYERS:
			assert_true(ResourceLoader.exists(SHEETS % def.get("look", "")), id + " look")


func test_better_gear_looks_better() -> void:
	for slot: String in ["weapon", "hat", "top", "bottom", "shoes", "gloves", "cape", "shield"]:
		var tier: int = 0
		var design: int = 0
		var looks: Dictionary = {}
		for def: Dictionary in _worn(slot):
			assert_gte(int(def["art_tier"]), tier, str(def["name"]))
			assert_gte(_design(def["look"]), design - int(def["look"] == "hat_wizard"), str(def["name"]))
			tier = int(def["art_tier"])
			design = _design(def["look"])
			looks[def["look"]] = true
			assert_eq(design, 1 if def["look"] == "hat_wizard" else _design_for(slot, tier), str(def["name"]))
		assert_eq(tier, 6, slot + " reaches the top tier")
		assert_gte(looks.size(), 4, slot + " has a look per tier")
	for def: Dictionary in _worn("weapon"):
		assert_true(str(def["look"]).begins_with(str(def["weapon_type"])), str(def["name"]))


func test_armour_families_differ_from_the_third_tier() -> void:
	for id: String in DB.items:
		var def: Dictionary = DB.items[id]
		if int(def.get("art_tier", 0)) >= 3 and def["slot"] in ["hat", "top"] and not DB.sets.get(def.get("set", ""), {}).has("job"):
			assert_string_contains(str(def["look"]), id.split("_")[1], id)


func test_posed_pieces_know_every_frame() -> void:
	var poses: Dictionary = GearSprite.poses()
	for joint: String in ["hand", "head", "chest", "fore"]:
		assert_eq((poses[joint] as Array).size(), 96, joint)
	for look: String in poses["pieces"]:
		var piece: Dictionary = poses["pieces"][look]
		assert_true(ResourceLoader.exists(SHEETS % look), look)
		if piece.has("joint"):
			var views: int = int(piece["cells"][0]) * int(piece["cells"][1])
			for pose: Array in poses[piece["joint"]]:
				assert_lt(int(pose[0]), views, look)


func test_every_piece_can_be_worn() -> void:
	var doll: PaperDoll = PaperDoll.new()
	add_child_autofree(doll)
	for id: String in DB.items:
		var def: Dictionary = DB.items[id]
		if def.has("look"):
			doll.dress({}, {def["slot"]: id})
			var sprite: GearSprite = doll._sprites[def["slot"]]
			assert_true(sprite.visible and sprite.material is ShaderMaterial, id)
			assert_eq(sprite.tier, int(def["art_tier"]), id)
			for anim: String in ["idle", "swing", "spin", "death"]:
				doll.play(anim, true)
				assert_lt(sprite.position.length(), 100.0, "%s stays with the hero in %s" % [id, anim])
	var copy: Node2D = doll.ghost(Color.RED)
	assert_gt(copy.get_child_count(), 3)
	copy.free()


func test_only_a_full_top_outfit_has_an_aura() -> void:
	var doll: PaperDoll = PaperDoll.new()
	add_child_autofree(doll)
	var outfit: Dictionary = {"hat": "starforged_cloth_hat", "top": "starforged_cloth_top", "bottom": "starforged_trousers",
		"shoes": "starforged_boots", "gloves": "starforged_gloves", "weapon": "astral_staff"}
	doll.dress({}, outfit)
	assert_true(doll._aura.visible)
	outfit["shoes"] = "plain_shoes"
	doll.dress({}, outfit)
	assert_false(doll._aura.visible)
	assert_true(doll._sparks.visible, "the weapon still sparkles")
