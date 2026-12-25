class_name GoalsWindow
extends GameWindow
## Long-term goals: the tasks of the day, achievements with titles, the monster book and best times.

const PAGES: Dictionary = {"today": "Today", "deeds": "Achievements", "book": "Monster book", "times": "Best times"}
const WIDTH: float = 760.0
const HEIGHT: float = 400.0
const TILE: float = 72.0

static var _page: String = "today"
static var _monster: String = ""

var _tabs: HBoxContainer = UiTheme.row(6)
var _content: VBoxContainer = UiTheme.column(8)
var _scrolls: Dictionary = {}


func _build() -> void:
	set_title("Goals")
	_tabs.add_to_group(PadMenu.TABS)
	body.add_child(_tabs)
	body.add_child(_content)
	Events.goals_changed.connect(refresh)


func refresh() -> void:
	for id: String in _scrolls:
		if is_instance_valid(_scrolls[id]):
			_scrolls[id] = (_scrolls[id] as ScrollContainer).scroll_vertical
	rebuild(_tabs, _fill_tabs)
	rebuild(_content, Callable(self, "_fill_" + _page))


func _fill_tabs() -> void:
	for page: String in PAGES:
		var count: int = Daily.waiting(Game.hero) if page == "today" else Deeds.waiting(Game.hero) - Daily.waiting(Game.hero) if page == "deeds" else 0
		var button: Button = UiTheme.button(PAGES[page] + ("" if count == 0 else "  (%d)" % count), _open.bind(page))
		button.toggle_mode = true
		button.set_pressed_no_signal(page == _page)
		_tabs.add_child(button)


func _open(page: String) -> void:
	_page = page
	Sound.play("click")
	refresh()


## A list that stays where it was when a button in it changes the page.
func _listed(id: String, list: Control, room: Vector2) -> ScrollContainer:
	var scroll: ScrollContainer = UiTheme.scroll(list, room)
	var at: Variant = _scrolls.get(id, 0)
	_scrolls[id] = scroll
	if at is int and at > 0:
		scroll.set_deferred.call_deferred("scroll_vertical", at)
	return scroll


func _line(heading: String, about: String, have: int, need: int, pays: String) -> Array:
	var card: PanelContainer = UiTheme.card()
	var row: HBoxContainer = UiTheme.row(12)
	card.add_child(row)
	var text: VBoxContainer = UiTheme.column(1)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(UiTheme.label(heading, 17))
	var room: float = WIDTH - 250.0
	if about != "":
		text.add_child(UiTheme.wrapped(about, room, 14, UiTheme.INK_SOFT))
	text.add_child(UiTheme.wrapped(pays, room, 14))
	var side: VBoxContainer = UiTheme.column(4)
	side.custom_minimum_size.x = 170
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	if need > 1 and have < need:
		var bar: ProgressBar = ProgressBar.new()
		bar.max_value = need
		bar.value = have
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(160, 10)
		side.add_child(bar)
	return [card, side]


static func _said(text: String, color: Color = UiTheme.INK_SOFT) -> Label:
	var label: Label = UiTheme.label(text, 15, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


# --- Today ------------------------------------------------------------------------------------------

func _fill_today() -> void:
	var hero: CharacterData = Game.hero
	if hero.level < Daily.FROM_LEVEL:
		_content.add_child(UiTheme.wrapped("From level %d there are three small tasks here every day." % Daily.FROM_LEVEL, WIDTH, 16))
		return
	var now: Dictionary = Daily.state(hero)
	var list: VBoxContainer = UiTheme.column(8)
	var left: int = Daily.wait()
	list.add_child(UiTheme.wrapped("New tasks in %d h %02d min. Take your rewards before that." % [left / 3600, left / 60 % 60], WIDTH - 30.0, 15, UiTheme.INK_SOFT))
	for i: int in (now["tasks"] as Array).size():
		var task: Dictionary = now["tasks"][i]
		var parts: Array = _line(Daily.text(task), "", int(task["have"]), int(task["need"]), Deeds.reward_text(Daily.pay(now)))
		if task["paid"]:
			parts[1].add_child(_said("Done", UiTheme.good()))
		elif Daily.is_done(task):
			parts[1].add_child(UiTheme.button("Take reward", _take.bind(func() -> bool: return Daily.claim(hero, i))))
		else:
			parts[1].add_child(_said("%d / %d" % [int(task["have"]), int(task["need"])]))
		list.add_child(parts[0])
	var streak: int = int(now["streak"])
	var chest: Array = _line("All three", "Days in a row: %d. Every seventh day the chest is better." % streak, 0, 1, Deeds.reward_text(Daily.chest(now)))
	if now["chest"]:
		chest[1].add_child(_said("Done", UiTheme.good()))
	elif Daily.chest_ready(now):
		chest[1].add_child(UiTheme.button("Open the chest", _take.bind(func() -> bool: return Daily.claim_chest(hero))))
	else:
		chest[1].add_child(_said("%d / 3" % (now["tasks"] as Array).filter(Daily.is_done).size()))
	list.add_child(chest[0])
	if hero.level >= int(DungeonRun.steps()[0]["level"]):
		var time: float = Records.daily_time(hero)
		list.add_child(UiTheme.wrapped("Wood of the Day: the same paths and the same boss for everybody today, so you can compare times with friends. Ask Somni in any town. " \
			+ ("Your time today: %s." % Records.clock(time) if time > 0.0 else "You have not been there today."), WIDTH - 30.0, 15))
	_content.add_child(_listed("today", list, Vector2(WIDTH, HEIGHT)))


func _take(claim: Callable) -> void:
	if claim.call():
		Game.save()
	Deeds.check(Game.hero)


# --- Achievements ----------------------------------------------------------------------------------

func _fill_deeds() -> void:
	var hero: CharacterData = Game.hero
	var ready: Array = []
	var open: Dictionary = {}
	var done: Array = []
	for id: String in DB.deeds:
		if Deeds.is_paid(hero, id):
			done.append(id)
		elif Deeds.is_reached(hero, id):
			ready.append(id)
		else:
			var group: String = str(DB.deeds[id]["group"])
			open[group] = open.get(group, []) + [id]
	var title: String = Deeds.title(hero)
	_content.add_child(UiTheme.label("%d of %d%s" % [done.size() + ready.size(), DB.deeds.size(), "" if title == "" else "  ·  Your title: %s" % title], 15, UiTheme.INK_SOFT))
	var list: VBoxContainer = UiTheme.column(6)
	for id: String in ready:
		list.add_child(_deed(id))
	for group: String in open:
		list.add_child(UiTheme.label(group, 17))
		for id: String in open[group]:
			list.add_child(_deed(id))
	if not done.is_empty():
		list.add_child(UiTheme.label("Done", 17))
		for id: String in done:
			list.add_child(_deed(id))
	_content.add_child(_listed("deeds", list, Vector2(WIDTH, HEIGHT - 28.0)))


func _deed(id: String) -> PanelContainer:
	var hero: CharacterData = Game.hero
	var def: Dictionary = DB.deeds[id]
	var have: int = Deeds.progress(hero, id)
	var pays: String = Deeds.reward_text(def["reward"]) + ("" if not def.has("title") else "  ·  Title: %s" % def["title"])
	if Costumes.of_deed(id) != "":
		pays += "  ·  Costume: %s" % DB.costumes[Costumes.of_deed(id)]["name"]
	var parts: Array = _line(str(def["name"]), str(def["desc"]), have if not Deeds.is_reached(hero, id) else int(def["need"]), int(def["need"]), pays)
	if Deeds.is_paid(hero, id):
		if def.has("title"):
			parts[1].add_child(UiTheme.button("Take title off" if hero.flags.get("title", "") == id else "Wear title", _wear.bind(id)))
		else:
			parts[1].add_child(_said("Done", UiTheme.good()))
	elif Deeds.is_reached(hero, id):
		parts[1].add_child(UiTheme.button("Take reward", _take.bind(func() -> bool: return Deeds.claim(hero, id))))
	else:
		parts[1].add_child(_said("%s / %s" % [Deeds.grouped(have), Deeds.grouped(int(def["need"]))]))
	return parts[0]


func _wear(id: String) -> void:
	Sound.play("click")
	Deeds.wear(Game.hero, id)
	Game.save()


# --- Monster book ------------------------------------------------------------------------------------

func _fill_book() -> void:
	var hero: CharacterData = Game.hero
	var pages: Array[String] = MonsterBook.pages()
	if _monster == "":
		_monster = pages[0]
	_content.add_child(UiTheme.label("%d of %d met  ·  %d of %d stars  ·  Each star: 2%% more damage to that monster" % [MonsterBook.met(hero), pages.size(),
		MonsterBook.all_stars(hero), pages.size() * 3], 15, UiTheme.INK_SOFT))
	var row: HBoxContainer = UiTheme.row(12)
	_content.add_child(row)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	for id: String in pages:
		grid.add_child(_tile(id))
	row.add_child(_listed("book", grid, Vector2(TILE * 5.0 + 34.0, HEIGHT - 28.0)))
	row.add_child(UiTheme.scroll(_about(_monster), Vector2(WIDTH - TILE * 5.0 - 46.0, HEIGHT - 28.0)))


## The first frame of a monster, as a shadow until the hero has beaten one.
static func _portrait(id: String, side: float) -> TextureRect:
	var sheet: Texture2D = load(Monster.DIR + str(DB.monsters[id].get("sprite", id)) + ".png")
	var frame: AtlasTexture = AtlasTexture.new()
	frame.atlas = sheet
	var cell: float = sheet.get_width() / 6.0
	frame.region = Rect2(0, 0, cell, cell)
	var picture: TextureRect = TextureRect.new()
	picture.texture = frame
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(side, side)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.modulate = Color(DB.monsters[id].get("tint", "ffffff")) if MonsterBook.beaten(Game.hero, id) > 0 else Color(0.12, 0.08, 0.06, 0.55)
	return picture


func _tile(id: String) -> Button:
	var button: Button = UiTheme.button("", _look_at.bind(id))
	button.custom_minimum_size = Vector2(TILE, TILE)
	button.toggle_mode = true
	button.set_pressed_no_signal(id == _monster)
	button.tooltip_text = str(DB.monsters[id]["name"]) if MonsterBook.beaten(Game.hero, id) > 0 else "Not met yet"
	var picture: TextureRect = _portrait(id, TILE - 14.0)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	picture.offset_bottom = -12.0
	button.add_child(picture)
	var stars: HBoxContainer = _stars(MonsterBook.stars(Game.hero, id), 14.0)
	stars.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	stars.offset_top = -19.0
	stars.offset_bottom = -5.0
	button.add_child(stars)
	return button


static func _stars(count: int, side: float) -> HBoxContainer:
	var row: HBoxContainer = UiTheme.row(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for i: int in 3:
		var star: TextureRect = UiTheme.icon("star", Color("ffd35f") if i < count else Color(0.2, 0.14, 0.1, 0.3), side)
		star.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(star)
	return row


func _look_at(id: String) -> void:
	_monster = id
	Sound.play("click")
	refresh()


## Each star tells more: where it is weak, then what it carries.
func _about(id: String) -> VBoxContainer:
	var room: float = WIDTH - TILE * 5.0 - 74.0
	var page: VBoxContainer = UiTheme.column(5)
	var def: Dictionary = DB.monsters[id]
	var beaten: int = MonsterBook.beaten(Game.hero, id)
	var stars: int = MonsterBook.stars(Game.hero, id)
	var picture: TextureRect = _portrait(id, 120.0)
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	page.add_child(picture)
	page.add_child(UiTheme.label(str(def["name"]) if beaten > 0 else "Not met yet", 20))
	page.add_child(UiTheme.wrapped("Level %d%s" % [int(def["level"]), "  ·  Boss" if def.has("boss") else ""], room, 15, UiTheme.INK_SOFT))
	var homes: PackedStringArray = MonsterBook.homes(id)
	page.add_child(UiTheme.wrapped(("Lives in " + ", ".join(homes)) if not homes.is_empty() else "Waits in the Shifting Wood", room, 15))
	if beaten == 0:
		return page
	page.add_child(_stars(stars, 24.0))
	var steps: Array[int] = MonsterBook.steps(id)
	page.add_child(UiTheme.wrapped("Beaten %d %s%s" % [beaten, "time" if beaten == 1 else "times", "" if stars == 3 else ". Next star at %d" % steps[stars]], room, 15))
	if stars > 0:
		page.add_child(UiTheme.wrapped("You deal %d%% more damage to it" % (stars * 2), room, 15, UiTheme.good()))
		var weak: Array = def.get("weak", [])
		var strong: Array = def.get("resist", [])
		page.add_child(UiTheme.wrapped("%s HP%s%s" % [Deeds.grouped(int(def["hp"])), "" if weak.is_empty() else "\nWeak to " + ", ".join(weak), "" if strong.is_empty() else "\nResists " + ", ".join(strong)], room, 15))
	else:
		page.add_child(UiTheme.wrapped("The first star tells you where it is weak", room, 15, UiTheme.INK_SOFT))
	if stars > 1:
		page.add_child(UiTheme.wrapped("Carries " + _carries(id), room, 15))
	else:
		page.add_child(UiTheme.wrapped("The second star tells you what it carries", room, 15, UiTheme.INK_SOFT))
	return page


static func _carries(id: String) -> String:
	var parts: PackedStringArray = []
	for drop: Dictionary in DB.drops[id]["items"]:
		var chance: float = float(drop["chance"])
		parts.append("%s (%s)" % [DB.item_name(str(drop["id"])), "always" if chance >= 1.0 else "often" if chance >= 0.2 else "sometimes" if chance >= 0.02 else "rarely" if chance >= 0.004 else "very rarely"])
	return ", ".join(parts)


# --- Best times --------------------------------------------------------------------------------------

func _fill_times() -> void:
	var hero: CharacterData = Game.hero
	var list: VBoxContainer = UiTheme.column(6)
	list.add_child(UiTheme.label("%s in the Shifting Wood" % hero.name, 17))
	var any: bool = false
	for step: Dictionary in DungeonRun.steps():
		var deepest: int = int(hero.flags.get("deepest", 0)) if step["id"] == "endless" else 1
		for depth: int in range(deepest, 0, -1):
			var alone: float = Records.best(hero, str(step["id"]), depth)
			var party: float = Records.best(hero, str(step["id"]), depth, 2)
			if alone > 0.0 or party > 0.0:
				any = true
				var name_text: String = str(step["name"]) + (", depth %d" % depth if step["id"] == "endless" else "")
				list.add_child(_row([name_text, "alone  " + Records.clock(alone) if alone > 0.0 else "", "with friends  " + Records.clock(party) if party > 0.0 else ""], [320.0, 160.0, 200.0]))
	if not any:
		list.add_child(UiTheme.wrapped("No times yet. Somni, in every town, opens the Shifting Wood from level 30. The clock runs from the first area until the boss falls.", WIDTH - 30.0, 15, UiTheme.INK_SOFT))
	list.add_child(UiTheme.label("The Endless Wood, all heroes on this device", 17))
	var board: Array = Records.board()
	if board.is_empty():
		list.add_child(UiTheme.wrapped("Nobody has come back yet. The Endless Wood opens at level 100.", WIDTH - 30.0, 15, UiTheme.INK_SOFT))
	for i: int in mini(board.size(), 20):
		var one: Dictionary = board[i]
		var job: String = str(DB.classes[one["class"]]["name"]) if DB.classes.has(one["class"]) else ""
		list.add_child(_row(["%d.  %s" % [i + 1, one["name"]], job, "depth %d" % int(one["depth"]), Records.clock(float(one["time"])),
			"alone" if int(one["party"]) <= 1 else "party of %d" % int(one["party"])], [220.0, 150.0, 100.0, 90.0, 120.0]))
	_content.add_child(_listed("times", list, Vector2(WIDTH, HEIGHT)))


static func _row(cells: Array, widths: Array) -> HBoxContainer:
	var row: HBoxContainer = UiTheme.row(6)
	for i: int in cells.size():
		var label: Label = UiTheme.label(str(cells[i]), 15)
		label.custom_minimum_size.x = widths[i]
		row.add_child(label)
	return row
