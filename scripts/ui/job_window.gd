class_name JobWindow
extends GameWindow
## First-job choice at level 10, and the locked second-job preview.


func _build() -> void:
	var choosing: bool = Game.hero.tier() == 0
	set_title("Choose Your Path" if choosing else "Second Job")
	body.add_child(UiTheme.wrapped("Your ability points will be refunded so you can spend them for your new class. This choice is permanent."
		if choosing else "These paths open at level 30 in a future chapter.", 700, 15, UiTheme.INK_SOFT))
	var line: HBoxContainer = UiTheme.row(12)
	for id: String in DB.classes:
		var def: Dictionary = DB.classes[id]
		if def["from"] == Game.hero.class_id:
			line.add_child(_card(id, def))
	body.add_child(line)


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
	doll.modulate = Color(0.35, 0.3, 0.35) if def.get("locked", false) else Color.WHITE
	holder.add_child(doll)
	content.add_child(holder)
	content.add_child(UiTheme.label(str(def["name"]), 20))
	var text: Label = UiTheme.wrapped(str(def["desc"]), 190, 14)
	text.custom_minimum_size.y = 62
	content.add_child(text)
	content.add_child(UiTheme.label("Main stat: " + str(def["main"]).to_upper(), 14, UiTheme.INK_SOFT))
	var choose: Button = UiTheme.button("Coming soon" if def.get("locked", false) else "Become a " + str(def["name"]), _choose.bind(id))
	choose.disabled = def.get("locked", false)
	content.add_child(choose)
	return frame


func _choose(id: String) -> void:
	if Game.advance_job(id):
		Game.toast("You are now a %s!" % DB.classes[id]["name"], Color("ffe07a"))
		closed.emit()
