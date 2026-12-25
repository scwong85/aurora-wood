class_name Trade
extends RefCounted
## Two heroes swap things. Each side lays out an offer; when both have agreed to the very same offers, everything
## changes hands at once. The friend with the lower number starts the swap and is the second to change their bag. If the
## line breaks in that moment, nobody can know how far the other got. Then that friend keeps their things and gets the
## others as well: something may be there twice, but nothing is ever lost.

const MOST: int = 8  # things in one offer
const PATIENCE: float = 10.0
const COINS: int = 999999999

signal changed
signal ended(why: String)

var friend: int = 0
## Each offer is {coins, items}. Items of this hero also know their place: {tab, index, item}.
var coins: int = 0
var items: Array[Dictionary] = []
var their_coins: int = 0
var their_items: Array[Dictionary] = []
var agreed: bool = false
var they_agree: bool = false
var sealing: bool = false
var done: bool = false
## Offers are numbered, so nobody agrees to something that has just changed.
var _mine: int = 0
var _theirs: int = 0
var _wait: float = 0.0


func _init(with: int = 0) -> void:
	friend = with


func _say(what: String, parts: Array = []) -> void:
	Party.send("trade", [what, parts], friend)


# --- This hero's offer -------------------------------------------------------------------------------

func offers(tab: String, index: int) -> Dictionary:
	for entry: Dictionary in items:
		if entry["tab"] == tab and entry["index"] == index:
			return entry
	return {}


## Adds some of a stack, or a piece of gear. Returns "" or what is wrong.
func add(tab: String, index: int, amount: int) -> String:
	var slot: Dictionary = Game.hero.inventory.slots(tab)[index]
	if sealing or slot.is_empty():
		return ""
	if tab == "quest":
		return "Quest items stay with you"
	var entry: Dictionary = offers(tab, index)
	if entry.is_empty():
		if items.size() >= MOST:
			return "No more than %d things at once" % MOST
		entry = {"tab": tab, "index": index, "item": slot.duplicate(true)}
		entry["item"]["qty"] = 0
		items.append(entry)
	entry["item"]["qty"] = mini(int(slot["qty"]), int(entry["item"]["qty"]) + (int(slot["qty"]) if amount < 0 else amount))
	_offer()
	return ""


func take_back(at: int) -> void:
	if not sealing and at < items.size():
		items.remove_at(at)
		_offer()


func set_coins(amount: int) -> void:
	if not sealing:
		coins = clampi(amount, 0, mini(COINS, Game.hero.coins))
		_offer()


func _offer() -> void:
	_mine += 1
	agreed = false
	they_agree = false
	_say("offer", [_mine, coins, items.map(func(entry: Dictionary) -> Dictionary: return entry["item"])])
	changed.emit()


## Why the swap cannot happen now, or nothing.
func problem() -> String:
	if coins == 0 and items.is_empty() and their_coins == 0 and their_items.is_empty():
		return "Nothing is on the table"
	if coins > Game.hero.coins or not items.all(_still_there):
		return "Something you offer is gone"
	var bag: Inventory = Inventory.new()
	bag.from_dict(Game.hero.inventory.to_dict())
	_take_from(bag)
	return "" if their_items.all(func(item: Dictionary) -> bool: return bag.add(item)) else "Your bag is too full"


func _still_there(entry: Dictionary) -> bool:
	var slot: Dictionary = Game.hero.inventory.slots(entry["tab"])[entry["index"]]
	return slot.get("id", "") == entry["item"]["id"] and int(slot["qty"]) >= int(entry["item"]["qty"]) and slot.get("bonus", {}) == entry["item"].get("bonus", {})


func _take_from(bag: Inventory) -> void:
	for entry: Dictionary in items:
		var slot: Dictionary = bag.slots(entry["tab"])[entry["index"]]
		if slot.is_empty():
			continue
		slot["qty"] = int(slot["qty"]) - int(entry["item"]["qty"])
		if int(slot["qty"]) <= 0:
			bag.slots(entry["tab"])[entry["index"]] = {}


# --- Agreeing ------------------------------------------------------------------------------------------

func agree(on: bool) -> void:
	if sealing or on and problem() != "":
		return
	agreed = on
	_say("agree", [_mine, _theirs, on])
	_check()
	changed.emit()


func _check() -> void:
	if agreed and they_agree and Party.me < friend and not sealing:
		if problem() != "":
			agree(false)
			return
		sealing = true
		_wait = PATIENCE
		_say("take", [_mine, _theirs])


func hear(what: String, parts: Array) -> void:
	match what:
		"offer":
			_hear_offer(parts)
		"agree":
			if parts.size() == 3 and parts[2] is bool:
				they_agree = parts[2] and parts[0] == _theirs and parts[1] == _mine
				_check()
		"take":
			if Party.me > friend and agreed and parts == [_theirs, _mine] and problem() == "":
				_say("done")
				_swap(true)
				return
			agreed = false
			they_agree = false
			_say("not")
		"done":
			if sealing:
				_swap(true)
				return
		"not":
			sealing = false
			agreed = false
			they_agree = false
		"close":
			if sealing:
				_swap(false)
			else:
				_end("%s has stopped trading" % Party.members[friend]["name"])
			return
	changed.emit()


func _hear_offer(parts: Array) -> void:
	if parts.size() != 3 or not parts[0] is int or not parts[1] is int or not parts[2] is Array or parts[2].size() > MOST:
		return
	sealing = false  # they changed their mind before the swap reached them
	_theirs = parts[0]
	their_coins = clampi(parts[1], 0, COINS)
	their_items.clear()
	for raw: Variant in parts[2]:
		var item: Dictionary = ItemFactory.tidy(raw)
		if not item.is_empty():
			their_items.append(item)
	agreed = false
	they_agree = false


## `give` is false when the line broke while it was changing hands.
func _swap(give: bool) -> void:
	var hero: CharacterData = Game.hero
	if give:
		_take_from(hero.inventory)
		hero.coins = maxi(0, hero.coins - coins)
	hero.coins += their_coins
	for item: Dictionary in their_items:
		hero.inventory.add(item)
	Game.save()
	done = true
	if give:
		Game.record_quest("do", "trade")
	Sound.play("coin")
	Events.inventory_changed.emit()
	Events.quests_changed.emit()
	_end("You have traded with %s" % Party.members[friend]["name"] if give else "The line broke while you traded. You keep your things.")


# --- The end ----------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if sealing:
		_wait -= delta
		if _wait <= 0.0:
			lost()


## The friend is gone.
func lost() -> void:
	if sealing:
		_swap(false)
	else:
		_end("The trade is off")


## Returns false while things are changing hands.
func close() -> bool:
	if done:
		return true
	if sealing:
		return false
	_say("close")
	_end("")
	return true


func _end(why: String) -> void:
	done = true
	sealing = false
	Party.trade = null
	if why != "":
		Game.toast(why, Color("ffe07a"))
	ended.emit(why)
