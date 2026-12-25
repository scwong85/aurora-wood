class_name Costumes
extends RefCounted
## Clothes worn over the real gear, for looks only: nothing here ever touches stats. data/costumes.json holds the designs.
## In the hero: `costume` says what is worn on each part, `wardrobe` what was bought. Costumes that come with an
## achievement are not stored, so heroes who already have it own them too.

const PARTS: Dictionary = {"hat": "Hat", "outfit": "Outfit", "cape": "Cape"}
## Worn on the hat or cape part to show neither a costume nor the real piece.
const HIDDEN: String = "hidden"
const CAN_HIDE: Array[String] = ["hat", "cape"]
## Layers an outfit covers, with the picture it puts there. The shoes are in the bottom, the gloves in the top.
const OUTFIT: Dictionary = {"top": "top", "bottom": "bottom", "shoes": "", "gloves": ""}


static func owns(hero: CharacterData, id: String) -> bool:
	if not DB.costumes.has(id):
		return false
	return id in hero.wardrobe or TestBench.active(hero) or Deeds.is_reached(hero, str(DB.costumes[id].get("deed", "")))


## The costume an achievement comes with, or "".
static func of_deed(deed: String) -> String:
	for id: String in DB.costumes:
		if DB.costumes[id].get("deed", "") == deed:
			return id
	return ""


static func price(id: String) -> int:
	return int(DB.costumes[id].get("price", 0))


static func buy(hero: CharacterData, id: String) -> bool:
	if not DB.costumes.has(id) or price(id) <= 0 or owns(hero, id) or hero.coins < price(id):
		return false
	hero.coins -= price(id)
	hero.wardrobe.append(id)
	return true


## Puts one part on. "" shows the real gear again.
static func wear(hero: CharacterData, part: String, id: String) -> bool:
	if not PARTS.has(part) or not (id == "" or id == HIDDEN and part in CAN_HIDE or owns(hero, id)):
		return false
	hero.costume.erase(part)
	if id != "":
		hero.costume[part] = id
	return true


static func wear_set(hero: CharacterData, id: String) -> bool:
	if not owns(hero, id):
		return false
	for part: String in PARTS:
		wear(hero, part, id)
	return true


static func wears_set(hero: CharacterData, id: String) -> bool:
	return PARTS.keys().all(func(part: String) -> bool: return hero.costume.get(part, "") == id)


## Keeps only what exists, for saves and for what friends say. Whether it is owned is another question.
static func tidy(worn: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if worn is Dictionary:
		for part: String in PARTS:
			var id: Variant = worn.get(part)
			if id is String and (DB.costumes.has(id) or id == HIDDEN and part in CAN_HIDE):
				clean[part] = id
	return clean


## Reads both fields of a save. Unknown costumes and those the hero does not own are left out.
static func restore(hero: CharacterData, worn: Variant, bought: Variant) -> void:
	hero.wardrobe.clear()
	if bought is Array:
		for id: Variant in bought:
			if id is String and DB.costumes.has(id) and price(id) > 0 and id not in hero.wardrobe:
				hero.wardrobe.append(id)
	var clean: Dictionary = tidy(worn)
	hero.costume.clear()
	for part: String in clean:
		wear(hero, part, clean[part])


## What the hero shows on each layer: {layer: an item or a piece of a costume}. Layers without either are missing.
static func dressed(gear: Dictionary, worn: Dictionary) -> Dictionary:
	var shown: Dictionary = {}
	for slot: String in gear:
		var def: Dictionary = DB.item(str(gear[slot]))
		if def.has("look"):
			shown[slot] = def
	for part: String in worn:
		var layers: Dictionary = OUTFIT if part == "outfit" else {part: part}
		var costume: Dictionary = DB.costumes.get(worn[part], {})
		for layer: String in layers:
			shown.erase(layer)
			if costume.has(layers[layer]):
				shown[layer] = {"look": costume[layers[layer]], "painted": true}
	return shown


## The hair to show under the hat: as it is, its flat version, or tucked in.
static func hair_under(hair: int, shown: Dictionary, worn: Dictionary) -> String:
	var costume: Dictionary = DB.costumes.get(worn.get("hat", ""), {})
	if (costume.get("tucks", []) as Array).any(func(style: float) -> bool: return int(style) == hair):
		return "hair_0"
	var flat: bool = hair in PaperDoll.TALL_HAIR and shown.has("hat") and not costume.get("light_hat", false)
	return "hair_%d%s" % [hair, "_hat" if flat else ""]
