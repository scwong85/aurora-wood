class_name UpgradeWindow
extends GameWindow
## Pick a piece of gear for a scroll. Stays open to show how it went.

var scroll_id: String = ""
var _content: VBoxContainer = UiTheme.column(8)
var _news: String = ""  # how the last try went


func _build() -> void:
	set_title("Upgrade Gear")
	body.add_child(_content)


func refresh() -> void:
	rebuild(_content, _fill)


func _fill() -> void:
	var scroll: Dictionary = DB.item(scroll_id)
	var left: int = Game.hero.inventory.count(scroll_id)
	_content.add_child(UiTheme.label("%s  x%d" % [scroll["name"], left], 18))
	_content.add_child(UiTheme.wrapped(str(scroll["desc"]), 460, 14))
	if _news != "":
		var frame: PanelContainer = UiTheme.card()
		frame.add_child(UiTheme.rich(_news, 440, 16))
		_content.add_child(frame)
	if Game.rules.scrolls_can_destroy and scroll["scroll"].has("destroy_chance"):
		_content.add_child(UiTheme.wrapped("In %s, a failure has a %d%% chance to destroy the item. A Protection Charm prevents it (you have %d)." % [
			Game.rules.display_name, int(float(scroll["scroll"]["destroy_chance"]) * 100.0), Game.hero.inventory.count("protection_charm")], 460, 14, UiTheme.bad()))
	var list: VBoxContainer = UiTheme.column(4)
	var found: bool = false
	for slot: String in Game.hero.equipment:
		found = _offer(list, scroll, Game.hero.equipment[slot], "equipped", slot, -1) or found
	var bag: Array = Game.hero.inventory.slots("equip")
	for i: int in bag.size():
		if not (bag[i] as Dictionary).is_empty():
			found = _offer(list, scroll, bag[i], "in bag", "", i) or found
	if not found:
		list.add_child(UiTheme.wrapped("Nothing you own can take this scroll.", 440, 15, UiTheme.INK_SOFT))
	_content.add_child(UiTheme.scroll(list, Vector2(480, 300)))


func _offer(list: VBoxContainer, scroll: Dictionary, item: Dictionary, place: String, slot: String, index: int) -> bool:
	if not ScrollSystem.can_apply(scroll, item):
		return false
	var line: HBoxContainer = UiTheme.row()
	var preview: SlotButton = SlotButton.new(42)
	preview.show_item(item, false)
	preview.focus_mode = FOCUS_NONE
	line.add_child(preview)
	var text: VBoxContainer = UiTheme.column(0)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(UiTheme.label(ItemFactory.display_name(item), 15))
	text.add_child(UiTheme.rich("%s  ·  %s" % [place.capitalize(), ItemFactory.describe_upgrades(item, true)], 300, 13, UiTheme.INK_SOFT))
	line.add_child(text)
	var button: Button = UiTheme.button("Upgrade", _apply.bind(item, slot, index))
	button.disabled = Game.hero.inventory.count(scroll_id) <= 0
	line.add_child(button)
	list.add_child(line)
	return true


func _apply(item: Dictionary, slot: String, index: int) -> void:
	var hero: CharacterData = Game.hero
	if hero.inventory.count(scroll_id) <= 0:
		return
	var name_before: String = ItemFactory.display_name(item)
	var charm: bool = hero.inventory.count("protection_charm") > 0
	var result: ScrollSystem.Result = ScrollSystem.apply(DB.item(scroll_id), item, Game.rules, charm, Game.rng)
	if result == ScrollSystem.Result.INVALID:
		return
	hero.inventory.remove(scroll_id)
	Game.record_quest("do", "scroll")
	match result:
		ScrollSystem.Result.SUCCESS:
			Sound.play("upgrade")
			Game.toast("The scroll glows. Success!", Color("c9f0a8"))
		ScrollSystem.Result.FAILED:
			Sound.play("fail")
			Game.toast("The scroll fizzles out.")
		ScrollSystem.Result.PROTECTED:
			hero.inventory.remove("protection_charm")
			Sound.play("fail")
			Game.toast("Your Protection Charm shattered and saved the item.", Color("8fd6ff"))
		ScrollSystem.Result.DESTROYED:
			Sound.play("fail")
			if slot != "":
				hero.equipment.erase(slot)
			else:
				hero.inventory.take_slot("equip", index)
			Game.toast("The item crumbled to dust.", Color("ff8a7a"))
	_news = _describe_try(result, name_before, item)
	hero.clamp_vitals()
	Events.stats_changed.emit()
	Events.inventory_changed.emit()


func _describe_try(result: ScrollSystem.Result, name_before: String, item: Dictionary) -> String:
	var spec: Dictionary = DB.item(scroll_id)["scroll"]
	match result:
		ScrollSystem.Result.SUCCESS:
			var gains: PackedStringArray = []
			for key: String in spec["stats"]:
				gains.append("%s %+d" % [ItemFactory.STAT_NAMES.get(key, key), int(spec["stats"][key])])
			return GearCompare.tinted("Success!", true, true) + " %s: %s" % [ItemFactory.display_name(item), "one upgrade slot is back" if gains.is_empty() else ", ".join(gains)]
		ScrollSystem.Result.PROTECTED:
			return GearCompare.tinted("Failed.", false, true) + " Your Protection Charm saved %s." % name_before
		ScrollSystem.Result.DESTROYED:
			return GearCompare.tinted("Failed.", false, true) + " %s crumbled to dust." % name_before
	return GearCompare.tinted("Failed.", false, true) + " %s stays as it was%s." % [name_before, "" if spec.get("clean_slate", false) else ", with one slot less"]
