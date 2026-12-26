class_name TitleScreen
extends CanvasLayer
## Save-slot select and character creation.

signal start_requested(hero: CharacterData, slot: int)

const NAME_LENGTH: int = 14
const PER_PAGE: int = 4
const NAMES: Array[String] = ["Fern", "Rowan", "Juniper", "Wren", "Alder", "Hazel", "Sorrel", "Linden", "Briar", "Aster"]

var _root: Control = Control.new()
var _center: CenterContainer = CenterContainer.new()
var _slot: int = 0
var _slot_page: int = 0
var _draft: Dictionary = {}
var _time: float = 0.0
var _clouds: Array[TextureRect] = []
var _install: Button = null  # these two only on the web
var _update: Button = null
var _look: float = 0.0
var _opening: float = 0.0  # seconds left to wait for the save folder
var _asking: bool = false  # one of the two pages about the save folder is open
var _back: Callable = Callable()  # what Escape or the back button does on this page


func _ready() -> void:
	Switches.ask(self)
	add_child(_root)
	_root.theme = UiTheme.shared()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for art: String in ["village_sky", "village_far", "village_mid", "village_near"]:
		var layer: TextureRect = TextureRect.new()
		layer.texture = load("res://assets/backgrounds/%s.png" % art)
		layer.stretch_mode = TextureRect.STRETCH_TILE if art != "village_sky" else TextureRect.STRETCH_SCALE
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if art != "village_sky":
			layer.anchor_top = 1.0
			layer.offset_top = -layer.texture.get_height()
			layer.offset_right = layer.texture.get_width()
			_clouds.append(layer)
		_root.add_child(layer)
	var banner: VBoxContainer = UiTheme.column(0)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 34
	var logo: Label = UiTheme.label("Aurora Wood", 76, Color("fff3d6"), true)
	logo.add_theme_constant_override("outline_size", 20)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(logo)
	_root.add_child(banner)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.offset_top = 120
	_root.add_child(_center)
	add_child(PadMenu.create(func() -> Control: return _center.get_child(-1) if _center.get_child_count() > 0 else null,
		func() -> String: return "Back" if _back.is_valid() else ""))
	SaveFolder.begin()
	if OS.has_feature("web") and not SaveFolder.is_settled():
		_wait_for_folder()
	else:
		_show_slots()


## Call before adding to the tree: starts on the page that holds this slot.
func open_at(slot: int) -> void:
	_slot_page = floori(float(slot) / PER_PAGE)


func _process(delta: float) -> void:
	_time += delta
	_watch_folder(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 1.0  # the browser decides when it offers these
		if is_instance_valid(_install):
			_install.visible = WebApp.can_install()
		if is_instance_valid(_update):
			_update.visible = WebApp.has_update()
	for i: int in _clouds.size():
		_clouds[i].position.x = -fmod(_time * (6.0 + i * 9.0), _clouds[i].texture.get_width())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _back.is_valid():
		get_viewport().set_input_as_handled()
		Sound.play("click")
		_back.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _back.is_valid():
			_back.call()
		else:
			get_tree().quit()


func _page() -> VBoxContainer:
	UiTheme.clear(_center)
	_back = _show_slots
	_asking = false
	var panel: PanelContainer = PanelContainer.new()
	var column: VBoxContainer = UiTheme.column(10)
	panel.add_child(FitScroll.new(column, Vector2(60, 180)))
	_center.add_child(panel)
	return column


# --- Slots ----------------------------------------------------------------------------------

func _show_slots() -> void:
	var page: VBoxContainer = _page()
	_back = Callable()
	var heading: HBoxContainer = UiTheme.row(6)
	var title: Label = UiTheme.label("Choose a hero", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var tabs: HBoxContainer = UiTheme.row(6)
	tabs.add_to_group(PadMenu.TABS)
	for index: int in ceili(float(SaveManager.SLOTS) / PER_PAGE):
		var first: int = index * PER_PAGE
		var last: int = mini(first + PER_PAGE, SaveManager.SLOTS)
		var tab: Button = UiTheme.button("%d-%d" % [first + 1, last], _open_slot_page.bind(index), 74)
		tab.toggle_mode = true
		tab.set_pressed_no_signal(index == _slot_page)
		tab.tooltip_text = "%d heroes here" % range(first, last).filter(SaveManager.exists).size()
		tabs.add_child(tab)
	heading.add_child(tabs)
	page.add_child(heading)
	var cards: HBoxContainer = UiTheme.row(14)
	for slot: int in range(_slot_page * PER_PAGE, mini((_slot_page + 1) * PER_PAGE, SaveManager.SLOTS)):
		cards.add_child(_slot_card(slot))
	page.add_child(cards)
	if OS.has_feature("web"):
		var place: Label = UiTheme.label("Saving in this browser only", 15, UiTheme.INK_SOFT)
		if SaveFolder.is_settled():
			var works: bool = SaveFolder.state() == SaveFolder.READY
			place = UiTheme.label(("Saving in your folder:  %s" if works else "Your folder cannot be reached:  %s") % SaveFolder.folder_name().left(60), 15, UiTheme.good() if works else UiTheme.bad())
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(place)
	var tools: HBoxContainer = UiTheme.row()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_child(UiTheme.button("Settings", _open_settings, 130))
	tools.add_child(UiTheme.button("Credits", _show_credits, 130))
	if OS.has_feature("web"):
		tools.add_child(UiTheme.button("Save folder", _show_places, 150))
	if OS.has_feature("web"):
		_install = UiTheme.button("Install", func() -> void: WebApp.install(), 130)
		_update = UiTheme.button("Get the new version", func() -> void: WebApp.update(), 200)
		_look = 0.0
		for button: Button in [_install, _update]:
			button.visible = false
			tools.add_child(button)
	if not OS.has_feature("web"):
		tools.add_child(UiTheme.button("Quit", func() -> void: get_tree().quit(), 130))
	page.add_child(tools)
	UiTheme.focus_first(cards)


func _open_slot_page(index: int) -> void:
	_slot_page = index
	_show_slots()


func _slot_card(slot: int) -> PanelContainer:
	var frame: PanelContainer = UiTheme.card()
	var card: VBoxContainer = UiTheme.column(6)
	card.custom_minimum_size = Vector2(230, 300)
	frame.add_child(card)
	var hero: CharacterData = SaveManager.load_slot(slot) if SaveManager.exists(slot) else null
	if hero == null:
		var text: Label = UiTheme.label("Unreadable save" if SaveManager.exists(slot) else "Empty slot", 18, UiTheme.INK_SOFT)
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(text)
		card.add_child(UiTheme.button("New hero", _begin_creation.bind(slot)))
		card.add_child(UiTheme.button("Import save", _import.bind(slot)))
		return frame
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(230, 130)
	var doll: PaperDoll = PaperDoll.new()
	doll.dress_hero(hero)
	doll.scale = Vector2(1.7, 1.7)
	doll.position = Vector2(110, 124)
	holder.add_child(doll)
	card.add_child(holder)
	card.add_child(UiTheme.label(hero.name, 20))
	if Deeds.title(hero) != "":
		card.add_child(UiTheme.label(Deeds.title(hero), 14, UiTheme.INK_SOFT))
	card.add_child(UiTheme.label("Level %d %s" % [hero.level, hero.class_def()["name"]], 15))
	card.add_child(UiTheme.label(("Test hero  ·  " if TestBench.active(hero) else "") + "%s  ·  %s" % [DifficultyRules.load_mode(hero.difficulty).display_name, DB.maps[hero.map_id]["name"]], 13, UiTheme.INK_SOFT))
	card.add_child(UiTheme.button("Play", func() -> void: start_requested.emit(hero, slot)))
	var tools: HBoxContainer = UiTheme.row(6)
	tools.add_child(UiTheme.button("Export", SaveTransfer.export_slot.bind(self, slot)))
	tools.add_child(UiTheme.button("Delete", _confirm_delete.bind(slot, hero.name)))
	card.add_child(tools)
	return frame


func _import(slot: int) -> void:
	SaveTransfer.import_slot(self, slot, func(worked: bool) -> void:
		if worked:
			_show_slots()
		else:
			_message("That file is not an Aurora Wood save, or it was made by a newer version."))


# --- Where the web version saves --------------------------------------------------------------

## The browser looks for the folder of last time, or shows its own question, and answers when it is done.
func _wait_for_folder(picking: bool = false, again: bool = false) -> void:
	_opening = 600.0 if picking else 6.0
	var page: VBoxContainer = _page()
	_back = Callable()
	_asking = true
	if not picking:
		page.add_child(UiTheme.wrapped("Opening your save folder...", 420, 17))
		return
	if again:
		page.add_child(UiTheme.label("A question from your browser", 24))
		page.add_child(UiTheme.wrapped("Press \"Allow on every visit\", and it will not ask again. If you only see \"Allow\", press that.", 520, 17))
	else:
		page.add_child(UiTheme.label("Two questions from your browser", 24))
		page.add_child(UiTheme.wrapped("1.  Choose a folder.", 520, 17))
		page.add_child(UiTheme.wrapped("2.  Press \"Allow\" when it asks if this site may edit files.", 520, 17))
	page.add_child(UiTheme.wrapped("Your heroes appear here right after that.", 520, 15, UiTheme.INK_SOFT))
	page.add_child(UiTheme.button("Nothing happens? Go back", _show_places, 300))


func _watch_folder(delta: float) -> void:
	var now: int = SaveFolder.state()
	if _opening <= 0.0 and not (_asking and now == SaveFolder.READY and not SaveFolder.is_settled()):
		return
	_opening -= delta
	if now == SaveFolder.WAITING and _opening > 0.0:
		return
	_opening = 0.0
	if now == SaveFolder.READY:
		var note: String = SaveFolder.open()
		Settings.set_value("save_place", "folder")
		if note != "":
			_message(note)
		else:
			_show_slots()
	elif now == SaveFolder.OFF and Settings.get_value("save_place") == "browser":
		_show_slots()
	else:
		_show_places()


func _show_places() -> void:
	var now: int = SaveFolder.state()
	var page: VBoxContainer = _page()
	_opening = 0.0
	_asking = true
	if not SaveFolder.is_settled() and Settings.get_value("save_place") != "browser":
		_back = Callable()
	page.add_child(UiTheme.label("Where should your heroes be saved?", 24))
	if not SaveFolder.possible():
		page.add_child(UiTheme.wrapped("The game saves every few seconds in this browser. It cannot use a folder here: Chrome and Edge can, on a page of its own.", 560, 16))
		page.add_child(UiTheme.wrapped("Clearing the browser's site data deletes your heroes, so use Export under a hero now and then.", 560, 16, UiTheme.INK_SOFT))
		page.add_child(UiTheme.button("Go on", _keep_in_browser, 260))
		UiTheme.focus_first(page)
		return
	if now in [SaveFolder.READY, SaveFolder.LOST]:
		page.add_child(UiTheme.wrapped("Your heroes are saved every few seconds in the folder \"%s\"%s" % [SaveFolder.folder_name(), "." if now == SaveFolder.READY \
			else ", but it cannot be reached right now. Choose it again if this stays."], 560, 16))
	elif now == SaveFolder.ASK:
		page.add_child(UiTheme.wrapped("Your heroes are in the folder \"%s\". The browser wants to know if the game may still use it." % SaveFolder.folder_name(), 560, 16))
		page.add_child(UiTheme.button("Continue with this folder", func() -> void:
			SaveFolder.resume()
			_wait_for_folder(true, true), 300))
	else:
		page.add_child(UiTheme.wrapped("In a folder on this device they are safe when the browser is cleared. If you have played before, choose the same folder and your heroes come back.", 560, 16))
		page.add_child(UiTheme.wrapped("Choose the folder, then press \"Allow\" when the browser asks if this site may edit files.", 560, 16))
	if SaveFolder.problem() == "closed":
		page.add_child(UiTheme.wrapped("The folder is not connected. The browser asks if this site may edit files: press \"Allow\" there. Please try again.", 560, 16, UiTheme.bad()))
	elif SaveFolder.problem() != "":
		page.add_child(UiTheme.wrapped("The browser could not use that folder. Please try another one, for example a new one inside your documents. (%s)" % SaveFolder.problem().left(160), 560, 15, UiTheme.bad()))
	page.add_child(UiTheme.button("Choose a folder" if now in [SaveFolder.OFF, SaveFolder.WAITING] else "Choose another folder", func() -> void:
		SaveFolder.pick()
		_wait_for_folder(true), 300))
	page.add_child(UiTheme.button("Only in this browser", _keep_in_browser, 300))
	if _back.is_valid():
		page.add_child(UiTheme.button("Back", _show_slots, 300))
	page.add_child(UiTheme.wrapped("The game saves by itself every few seconds, wherever you choose.", 560, 14, UiTheme.INK_SOFT))
	UiTheme.focus_first(page)
	_update = UiTheme.button("Get the new version", func() -> void: WebApp.update(), 300)
	_update.visible = false
	page.add_child(_update)
	_look = 0.0


func _keep_in_browser() -> void:
	SaveFolder.forget()
	SaveFolder.protect()
	Settings.set_value("save_place", "browser")
	_show_slots()


func _message(text: String) -> void:
	var page: VBoxContainer = _page()
	page.add_child(UiTheme.wrapped(text, 420, 16))
	page.add_child(UiTheme.button("Back", _show_slots))
	UiTheme.focus_first(page)


func _confirm_delete(slot: int, hero_name: String) -> void:
	var page: VBoxContainer = _page()
	page.add_child(UiTheme.wrapped("Delete %s for good? This cannot be undone." % hero_name, 420, 17))
	var line: HBoxContainer = UiTheme.row()
	line.add_child(UiTheme.button("Keep", _show_slots, 120))
	line.add_child(UiTheme.button("Delete " + hero_name, func() -> void:
		SaveManager.delete(slot)
		_show_slots()))
	page.add_child(line)
	UiTheme.focus_first(line)


func _show_credits() -> void:
	var page: VBoxContainer = _page()
	page.add_child(UiTheme.label("Credits", 24))
	page.add_child(UiTheme.scroll(UiTheme.wrapped(FileAccess.get_file_as_string("res://data/credits.txt"), 600, 15), Vector2(620, 300)))
	page.add_child(UiTheme.button("Back", _show_slots))
	UiTheme.focus_first(page)


func _open_settings() -> void:
	UiTheme.clear(_center)
	_back = _show_slots
	_asking = false
	var window: SettingsWindow = SettingsWindow.new()
	window.top_space = 124.0
	window.closed.connect(_show_slots)
	_center.add_child(window)


# --- Creation ----------------------------------------------------------------------------------

func _begin_creation(slot: int) -> void:
	_slot = slot
	_draft = {"name": "", "skin": 0, "hair": 0, "hair_color": 0, "mode": "relaxed", "permadeath": false, "test": false,
		"stats": {"str": 4, "dex": 4, "int": 4, "luk": 4}, "ap": 9}
	_show_creation()


func _show_creation() -> void:
	var page: VBoxContainer = _page()
	page.add_child(UiTheme.label("New hero", 24))
	var columns: HBoxContainer = UiTheme.row(20)
	page.add_child(columns)

	var looks: VBoxContainer = UiTheme.column(6)
	columns.add_child(looks)
	var frame: PanelContainer = UiTheme.card()
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(220, 150)
	var doll: PaperDoll = PaperDoll.new()
	doll.scale = Vector2(2.0, 2.0)
	doll.position = Vector2(105, 144)
	var redress: Callable = func() -> void:
		doll.dress(_draft, {"top": "linen_shirt", "bottom": "linen_trousers", "shoes": "plain_shoes", "weapon": "wooden_sword"})
	redress.call()
	holder.add_child(doll)
	frame.add_child(holder)
	looks.add_child(frame)
	for option: Array in [["Skin", "skin", PaperDoll.SKINS.size()], ["Hair", "hair", PaperDoll.HAIR_STYLES], ["Hair colour", "hair_color", PaperDoll.HAIR_COLORS.size() - 1]]:
		looks.add_child(UiTheme.button("Change " + str(option[0]).to_lower(), func() -> void:
			_draft[option[1]] = (int(_draft[option[1]]) + 1) % int(option[2])
			redress.call()))

	var details: VBoxContainer = UiTheme.column(6)
	columns.add_child(details)
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "Name your hero"
	name_edit.max_length = NAME_LENGTH
	name_edit.text = _draft["name"]
	name_edit.custom_minimum_size = Vector2(300, 40)
	name_edit.text_changed.connect(func(text: String) -> void: _draft["name"] = text)
	details.add_child(name_edit)
	var letters: Button = UiTheme.button("Pick letters", _show_letters)
	letters.visible = Settings.using_gamepad
	Events.input_device_changed.connect(letters.set_visible)
	details.add_child(letters)
	var points: Label = UiTheme.label("", 15)
	details.add_child(points)
	var stat_labels: Dictionary = {}
	var show_stats: Callable = func() -> void:
		points.text = "Points to spend: %d (or keep them for later)" % int(_draft["ap"])
		for stat: String in stat_labels:
			stat_labels[stat].text = "%s  %d" % [stat.to_upper(), int(_draft["stats"][stat])]
	for stat: String in CharacterData.STATS:
		var line: HBoxContainer = UiTheme.row()
		var text: Label = UiTheme.label("", 16)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_labels[stat] = text
		line.add_child(text)
		for amount: int in [-1, 1]:
			line.add_child(UiTheme.button("-" if amount < 0 else "+", func() -> void:
				var next: int = int(_draft["stats"][stat]) + amount
				if next >= 4 and int(_draft["ap"]) - amount >= 0:
					_draft["stats"][stat] = next
					_draft["ap"] = int(_draft["ap"]) - amount
					show_stats.call(), 44))
		details.add_child(line)
	show_stats.call()

	var modes: VBoxContainer = UiTheme.column(6)
	columns.add_child(modes)
	modes.add_child(UiTheme.label("Difficulty", 18))
	var about: Label = UiTheme.wrapped("", 300, 14, UiTheme.INK_SOFT)
	about.custom_minimum_size.y = 84
	var perma: CheckButton = CheckButton.new()
	perma.text = "Permadeath"
	perma.toggled.connect(func(on: bool) -> void: _draft["permadeath"] = on)
	var buttons: Dictionary = {}
	var show_mode: Callable = func() -> void:
		var rules: DifficultyRules = DifficultyRules.load_mode(_draft["mode"])
		about.text = rules.description
		perma.visible = rules.allows_permadeath
		for mode: String in buttons:
			buttons[mode].set_pressed_no_signal(mode == _draft["mode"])
	var taken: bool = SaveManager.hardcore_slot() >= 0
	for mode: String in DifficultyRules.IDS:
		var rules: DifficultyRules = DifficultyRules.load_mode(mode)
		var button: Button = UiTheme.button(rules.display_name, func() -> void:
			_draft["mode"] = mode
			show_mode.call())
		button.toggle_mode = true
		if rules.single_slot and taken:
			button.disabled = true
			button.text += " (one hero at a time)"
		buttons[mode] = button
		modes.add_child(button)
	modes.add_child(about)
	modes.add_child(perma)
	show_mode.call()
	if Switches.test_hero:
		var test: CheckButton = CheckButton.new()
		test.text = "Test hero"
		test.tooltip_text = "Adds Test Tools to the pause menu: pick any level, class and map."
		test.toggled.connect(func(on: bool) -> void: _draft["test"] = on)
		modes.add_child(test)
		modes.add_child(UiTheme.wrapped("For trying builds. Pick any level, class and map from the pause menu.", 300, 14, UiTheme.INK_SOFT))

	var actions: HBoxContainer = UiTheme.row()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_child(UiTheme.button("Back", _show_slots, 120))
	actions.add_child(UiTheme.button("Begin", _create, 160))
	page.add_child(actions)
	if Settings.using_gamepad:
		letters.grab_focus()
	elif not Settings.touch_active():
		name_edit.grab_focus()  # on a phone this would open the keyboard over the page


## Letters to pick with a pad, for players without a keyboard at hand.
func _show_letters() -> void:
	var page: VBoxContainer = _page()
	_back = _show_creation
	page.add_child(UiTheme.label("Name your hero", 24))
	var shown: Label = UiTheme.label("", 26)
	shown.custom_minimum_size.y = 40
	page.add_child(shown)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 9
	page.add_child(grid)
	var keys: Array[Button] = []
	var show_name: Callable = func() -> void:
		var text: String = _draft["name"]
		shown.text = text + "_" if text.length() < NAME_LENGTH else text
		for key: Button in keys:  # a capital first, and after a space
			key.text = key.text.to_upper() if text == "" or text.ends_with(" ") else key.text.to_lower()
	var write: Callable = func(text: String) -> void:
		_draft["name"] = text.left(NAME_LENGTH)
		show_name.call()
	for letter: String in "ABCDEFGHIJKLMNOPQRSTUVWXYZ'":
		var key: Button = UiTheme.button(letter, func() -> void: pass, 52)
		key.pressed.connect(func() -> void: write.call(str(_draft["name"]) + key.text))
		keys.append(key)
		grid.add_child(key)
	var tools: HBoxContainer = UiTheme.row(8)
	tools.add_child(UiTheme.button("Space", func() -> void: write.call(str(_draft["name"]) + " "), 100))
	tools.add_child(UiTheme.button("Delete", func() -> void: write.call(str(_draft["name"]).left(-1)), 100))
	tools.add_child(UiTheme.button("Suggest", func() -> void: write.call(NAMES[(NAMES.find(_draft["name"]) + 1) % NAMES.size()]), 100))
	tools.add_child(UiTheme.button("Done", _show_creation, 120))
	page.add_child(tools)
	show_name.call()
	UiTheme.focus_first(grid)


func _create() -> void:
	var hero_name: String = str(_draft["name"]).strip_edges()
	var hero: CharacterData = CharacterData.create(hero_name if hero_name != "" else "Hero", _draft["mode"],
		{"skin": _draft["skin"], "hair": _draft["hair"], "hair_color": _draft["hair_color"]})
	hero.stats = _draft["stats"]
	hero.ap = _draft["ap"]
	hero.permadeath = _draft["permadeath"] and DifficultyRules.load_mode(_draft["mode"]).allows_permadeath
	if _draft["test"]:
		hero.flags[TestBench.FLAG] = true
	hero.full_heal()
	start_requested.emit(hero, _slot)
