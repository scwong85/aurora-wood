extends Node
## The running session: current hero, difficulty rules, save slot and shared actions.

const AUTOSAVE_SECONDS: float = 5.0
const RESPEC_COST_PER_LEVEL: int = 50
const TRAVEL_COST_PER_LEVEL: int = 8

var hero: CharacterData = null
var rules: DifficultyRules = null
var slot: int = -1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var world: World = null
var player: Player = null

var _derived: Dictionary = {}
var _dirty: bool = true
var _autosave: float = 0.0
var _saved: int = 0  # what the hero looked like at the last save
var _trouble: String = ""  # said once, not every few seconds
var _fall: Dictionary = {}  # what the last fall cost, in case a friend helps


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS  # what happens in a menu is saved as well
	rng.randomize()
	Events.stats_changed.connect(mark_dirty)


func begin(new_hero: CharacterData, save_slot: int) -> void:
	hero = new_hero
	slot = save_slot
	rules = DifficultyRules.load_mode(hero.difficulty)
	_autosave = 0.0
	_saved = 0
	_trouble = ""
	if hero.born == "":
		hero.born = "%x%08x" % [int(Time.get_unix_time_from_system()), randi()]
	mark_dirty()
	Daily.state(hero)
	Deeds.check(hero, true)


func mark_dirty() -> void:
	_dirty = true


## Cached derived stats. Anything that changes them emits Events.stats_changed.
func stats() -> Dictionary:
	if _dirty:
		_derived = hero.derived()
		_dirty = false
	return _derived


func _process(delta: float) -> void:
	if hero == null or world == null:
		return
	if not get_tree().paused:
		hero.playtime += delta
	_autosave += delta
	if _autosave >= AUTOSAVE_SECONDS:
		_autosave = 0.0
		if _likeness() != _saved:
			save()
		_watch_folder()


## Closing the window or switching away may be the end, so the last seconds are kept too.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and hero != null and world != null:
		save()


func save() -> void:
	_autosave = 0.0
	if hero == null or slot < 0:
		return
	if SaveManager.save(slot, hero):
		_saved = _likeness()
		_say_trouble("")
	else:
		_say_trouble("Could not save the game. Is the disk full?")


func _likeness() -> int:
	var data: Dictionary = hero.to_dict()
	data.erase("playtime")
	return data.hash()


func _watch_folder() -> void:
	if SaveFolder.state() == SaveFolder.LOST:
		_say_trouble("The save folder cannot be reached. This browser still keeps your hero.")
	elif _trouble.begins_with("The save folder"):
		_trouble = ""
		toast("The save folder is back", Color("c9f0a8"))


func _say_trouble(text: String) -> void:
	if text == "" and _trouble.begins_with("The save folder"):
		return
	if text != "" and text != _trouble:
		toast(text, Color("ff8a7a"))
	_trouble = text


func toast(text: String, color: Color = Color("fff3d6")) -> void:
	Events.toast.emit(text, color)


func give_exp(amount: int) -> void:
	if amount <= 0 or hero.level >= DB.level_cap():
		return
	var gained: int = hero.gain_exp(amount)
	Events.exp_gained.emit(amount)
	if gained > 0:
		Events.stats_changed.emit()
		Events.skills_changed.emit()
		Events.quests_changed.emit()
		Events.level_up.emit(hero.level)
		Deeds.check(hero)
		save()


func record_quest(type: String, target: String) -> void:
	if QuestLog.record(hero, type, target):
		Events.quests_changed.emit()
	Deeds.note(hero, type, target)


func turn_in_quest(id: String) -> bool:
	var problem: String = QuestLog.turn_in(hero, id)
	if problem != "":
		toast(problem)
		return false
	Sound.play("quest")
	_cheer()
	toast("Quest complete: " + str(DB.quests[id]["name"]), Color("ffe07a"))
	Events.inventory_changed.emit()
	Events.quests_changed.emit()
	give_exp(int(DB.quests[id]["rewards"].get("exp", 0)))
	Deeds.check(hero)
	save()
	return true


func advance_job(class_id: String) -> bool:
	var gift: String = str(DB.classes[class_id]["starter"])
	if not hero.inventory.can_add(gift, 1):
		toast("Make room in your bag first")
		return false
	if not hero.advance_job(class_id):
		return false
	hero.inventory.add_id(gift)
	for signal_ref: Signal in [Events.stats_changed, Events.skills_changed, Events.inventory_changed, Events.hotkeys_changed]:
		signal_ref.emit()
	Sound.play("level_up")
	_cheer()
	Deeds.check(hero)
	save()
	return true


func _cheer() -> void:
	if is_instance_valid(player):
		player.doll.face.express("happy", 2.5)


## Coins for a wagon ride between towns.
func travel_cost() -> int:
	return hero.level * TRAVEL_COST_PER_LEVEL


func respec_cost() -> int:
	return hero.level * RESPEC_COST_PER_LEVEL


func respec() -> void:
	hero.reset_ap()
	hero.reset_skills()
	for signal_ref: Signal in [Events.stats_changed, Events.skills_changed, Events.hotkeys_changed]:
		signal_ref.emit()
	toast("Your points have been refunded", Color("c9f0a8"))


## Uses one consumable from the bag. Returns true when it was consumed.
func use_item(id: String) -> bool:
	var use: Dictionary = DB.item(id).get("use", {})
	if use.is_empty() or hero.inventory.count(id) <= 0 or hero.hp <= 0:
		return false
	var total: Dictionary = stats()
	var hp_gain: int = int(use.get("hp", 0)) + floori(float(total["max_hp"]) * float(use.get("hp_pct", 0)) / 100.0)
	var mp_gain: int = int(use.get("mp", 0)) + floori(float(total["max_mp"]) * float(use.get("mp_pct", 0)) / 100.0)
	if hp_gain + mp_gain > 0:
		var hp_full: bool = hp_gain == 0 or hero.hp >= int(total["max_hp"])
		var mp_full: bool = mp_gain == 0 or hero.mp >= int(total["max_mp"])
		if hp_full and mp_full:
			return false
	if use.has("mount"):
		return player != null and player.toggle_mount()
	if use.has("respec"):
		if rules.respec == "none":
			toast("Hardcore heroes cannot respec")
			return false
		respec()
	if use.has("town") and (world == null or hero.map_id == hero.town_id):
		toast("You are already in town")
		return false
	hero.inventory.remove(id)
	record_quest("use", id)
	if hp_gain + mp_gain > 0 and player != null:
		player.restore(hp_gain, mp_gain)
	if use.has("cure") and player != null:
		player.status.cure(use["cure"])
	if use.has("buff"):
		hero.buffs[id] = {"time": float(use["duration"]), "stats": use["buff"]}
		Events.stats_changed.emit()
	Sound.play("potion")
	Events.inventory_changed.emit()
	if use.has("town"):
		world.travel.call_deferred(hero.town_id, "")
	return true


## Called by the player when HP reaches zero.
func handle_death() -> void:
	var report: Dictionary = {"exp": 0, "item": "", "charm": false}
	if world != null and world.run != null and not hero.permadeath:
		hero.buffs.clear()  # the wood only takes a revive
		mark_dirty()
		Events.player_died.emit(0, "")
		return
	report = hero.apply_death(rules, rng)
	_fall = report
	if hero.permadeath:
		SaveManager.delete(slot)
		slot = -1
	else:
		hero.hp = maxi(1, floori(float(hero.derived()["max_hp"]) * 0.5))
		hero.map_id = hero.town_id
		save()
		hero.hp = 0
	if report["charm"]:
		toast("Your Respawn Charm crumbled and took the penalty", Color("ffe07a"))
	Events.inventory_changed.emit()
	Events.player_died.emit(int(report["exp"]), str(report["item"]))


## A friend came in time: the hero stays on the map and keeps everything.
func undo_death(map_id: String) -> void:
	hero.exp_points += int(_fall.get("exp", 0))
	if _fall.get("charm", false):
		hero.inventory.add_id("respawn_charm")
	if not (_fall.get("gone", {}) as Dictionary).is_empty():
		hero.inventory.add(_fall["gone"])
	_fall = {}
	hero.map_id = map_id
	Events.inventory_changed.emit()
