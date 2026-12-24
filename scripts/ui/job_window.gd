class_name JobWindow
extends GameWindow
## Job choice at levels 10 and 30. Opened early, the second job is a preview.

const TRIALS: Array[String] = ["first_trial", "second_trial"]


func _build() -> void:
	var choosing: bool = Game.hero.tier() == 0
	set_title("Choose Your Path" if choosing else "Second Job")
	body.add_child(UiTheme.wrapped("Your ability points will be refunded so you can spend them for your new class. This choice is permanent."
		if locked_reason() == "" else "These paths open once you are level 30 and have passed the Second Trial.", 700, 15, UiTheme.INK_SOFT))
	var line: HBoxContainer = UiTheme.row(12)
	for id: String in DB.classes:
		var def: Dictionary = DB.classes[id]
		if def["from"] == Game.hero.class_id:
			line.add_child(_card(id, def))
	body.add_child(line)


## Why the next job cannot be chosen yet, or "" when it can.
static func locked_reason() -> String:
	var hero: CharacterData = Game.hero
	if hero.tier() >= TRIALS.size():
		return "Fully advanced"
	var needed: int = [10, 30][hero.tier()]
	if hero.level < needed:
		return "Opens at level %d" % needed
	return "" if QuestLog.state(hero, TRIALS[hero.tier()]) == "done" else "Finish the trial"


func _card(id: String, def: Dictionary) -> PanelContainer:
	var frame: PanelContainer = UiTheme.card()
	var content: VBoxContainer = UiTheme.column(6)
	frame.add_child(content)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(190, 150)
	var doll: PaperDoll = PaperDoll.new()
	var weapon: String = str(def.get("starter", DB.classes[Game.hero.class_id].get("starter", "")))
	doll.dress(Game.hero.look, {"weapon": weapon, "top": "leather_vest", "bottom": "leather_trousers", "shoes": "leather_boots"})
	doll.scale = Vector2(1.9, 1.9)
	doll.position = Vector2(90, 140)
	holder.add_child(doll)
	content.add_child(holder)
	content.add_child(UiTheme.label(str(def["name"]), 20))
	var text: Label = UiTheme.wrapped(str(def["desc"]), 190, 14)
	text.custom_minimum_size.y = 62
	content.add_child(text)
	content.add_child(UiTheme.label("Main stat: " + str(def["main"]).to_upper(), 14, UiTheme.INK_SOFT))
	var choose: Button = UiTheme.button("Become a " + str(def["name"]) if locked_reason() == "" else locked_reason(), _choose.bind(id))
	choose.disabled = locked_reason() != ""
	content.add_child(choose)
	return frame


func _choose(id: String) -> void:
	if Game.advance_job(id):
		Game.toast("You are now a %s!" % DB.classes[id]["name"], Color("ffe07a"))
		closed.emit()
