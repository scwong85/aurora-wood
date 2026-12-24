class_name Loot
extends RefCounted
## Rolls a monster's drop table. Each entry is an independent chance; a "pool"
## entry guarantees exactly one item from a list (boss chests).


static func roll(table: Dictionary, rng: RandomNumberGenerator, charm_mult: float = 1.0) -> Dictionary:
	var result: Dictionary = {"coins": 0, "items": []}
	var coins: Array = table.get("coins", [0, 0])
	if rng.randf() < float(table.get("coin_chance", 0.7)):
		result["coins"] = rng.randi_range(int(coins[0]), int(coins[1]))
	var items: Array = result["items"]
	for entry: Dictionary in table.get("items", []):
		var chance: float = float(entry["chance"])
		if entry["id"] == "protection_charm":
			chance *= charm_mult
		if rng.randf() < chance:
			var qty: Array = entry.get("qty", [1, 1])
			items.append({"id": entry["id"], "qty": rng.randi_range(int(qty[0]), int(qty[1]))})
	for pool: Array in table.get("pools", []):
		items.append({"id": pool[rng.randi_range(0, pool.size() - 1)], "qty": 1})
	return result
