class_name Inventory
extends RefCounted
## Four fixed tabs of slots. An empty slot is an empty dictionary.

const TABS: Array[String] = ["equip", "use", "misc", "quest"]
const START_SLOTS: int = 24
const MAX_SLOTS: int = 96

var tabs: Dictionary = {}


func _init() -> void:
	for tab: String in TABS:
		var slots: Array = []
		for i: int in START_SLOTS:
			slots.append({})
		tabs[tab] = slots


static func tab_of(id: String) -> String:
	return str(DB.item(id).get("tab", "misc"))


static func stack_limit(id: String) -> int:
	return 1 if tab_of(id) == "equip" else int(DB.item(id).get("stack", 100))


func slots(tab: String) -> Array:
	return tabs[tab]


func count(id: String) -> int:
	var total: int = 0
	for slot: Dictionary in slots(tab_of(id)):
		if slot.get("id", "") == id:
			total += int(slot["qty"])
	return total


## Room for all of these at once, as {id, qty}. Counts a slot for each, even if some would fit on a stack.
func has_room(items: Array) -> bool:
	var needed: Dictionary = {}
	for one: Dictionary in items:
		if not can_add(str(one["id"]), int(one.get("qty", 1))):
			return false
		var tab: String = tab_of(str(one["id"]))
		needed[tab] = int(needed.get(tab, 0)) + 1
	return needed.keys().all(func(tab: String) -> bool: return free_slots(tab) >= int(needed[tab]))


func free_slots(tab: String) -> int:
	return slots(tab).count({})


func can_add(id: String, qty: int = 1) -> bool:
	return room_for(slots(tab_of(id)), id) >= qty


static func room_for(list: Array, id: String) -> int:
	var limit: int = stack_limit(id)
	var room: int = 0
	for slot: Dictionary in list:
		if slot.is_empty():
			room += limit
		elif slot["id"] == id and limit > 1:
			room += limit - int(slot["qty"])
	return room


## All or nothing: returns false and changes nothing when there is no room.
func add(item: Dictionary) -> bool:
	return place(slots(tab_of(str(item["id"]))), item)


## Puts an item into any list of slots, topping up stacks first. All or nothing.
static func place(list: Array, item: Dictionary) -> bool:
	var id: String = str(item["id"])
	var qty: int = int(item.get("qty", 1))
	if room_for(list, id) < qty:
		return false
	var limit: int = stack_limit(id)
	if limit > 1:
		for slot: Dictionary in list:
			if qty > 0 and slot.get("id", "") == id:
				var moved: int = mini(qty, limit - int(slot["qty"]))
				slot["qty"] = int(slot["qty"]) + moved
				qty -= moved
	for i: int in list.size():
		if qty <= 0:
			break
		if (list[i] as Dictionary).is_empty():
			var placed: Dictionary = item.duplicate(true)
			placed["qty"] = mini(qty, limit)
			list[i] = placed
			qty -= limit
	return true


func add_id(id: String, qty: int = 1) -> bool:
	if stack_limit(id) == 1:
		if free_slots(tab_of(id)) < qty:
			return false
		for i: int in qty:
			add(ItemFactory.create(id))
		return true
	return add(ItemFactory.create(id, qty))


func remove(id: String, qty: int = 1) -> bool:
	if count(id) < qty:
		return false
	var list: Array = slots(tab_of(id))
	for i: int in range(list.size() - 1, -1, -1):
		var slot: Dictionary = list[i]
		if qty > 0 and slot.get("id", "") == id:
			var taken: int = mini(qty, int(slot["qty"]))
			qty -= taken
			slot["qty"] = int(slot["qty"]) - taken
			if int(slot["qty"]) <= 0:
				list[i] = {}
	return true


func take_slot(tab: String, index: int) -> Dictionary:
	var item: Dictionary = slots(tab)[index]
	slots(tab)[index] = {}
	return item


func sort(tab: String, order: String = "type") -> void:
	tabs[tab] = BagSorter.sorted(slots(tab), order)


func expand(tab: String, amount: int) -> void:
	for i: int in amount:
		if slots(tab).size() < MAX_SLOTS:
			slots(tab).append({})


func to_dict() -> Dictionary:
	return tabs.duplicate(true)


func from_dict(data: Dictionary) -> void:
	for tab: String in TABS:
		if data.has(tab):
			var restored: Array = []
			for slot: Dictionary in data[tab]:
				# Items removed from the game data are dropped instead of crashing the save.
				restored.append(slot if DB.items.has(slot.get("id", "")) else {})
			while restored.size() < START_SLOTS:
				restored.append({})
			tabs[tab] = restored
