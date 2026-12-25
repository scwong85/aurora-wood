class_name FrostStyle
extends Playstyle
## Frostcaller and Stormsage: ice piles Chill on an enemy until it freezes, and lightning shatters what is frozen.
## Every shatter feeds the Storm gauge, which Skybreak spends.

const FULL: int = 5
const CHILL_TIME: float = 6.0
const FROZEN_TIME: float = 3.2
const SHATTER: float = 2.0
const PER_CHILL: float = 0.07
const SPLASH: Vector2 = Vector2(320, 190)


func damage_mult(monster: Monster, spec: Dictionary) -> float:
	if spec["element"] != "lightning":
		return 1.0
	if monster.status.has("frozen"):
		return SHATTER * (1.0 + float(Game.stats()["shatter_power"]) / 100.0)
	return 1.0 + PER_CHILL * stacks(monster)


static func stacks(monster: Monster) -> int:
	return int(monster.status.active["chill"]["power"]) if monster.status.has("chill") else 0


func landed(monster: Monster, spec: Dictionary) -> void:
	if spec["element"] == "ice":
		chill(monster, int((spec.get("skill", {}) as Dictionary).get("chill", 1)))
	elif spec["element"] == "lightning" and monster.status.has("frozen"):
		_shatter(monster, spec)
	elif spec["element"] == "lightning" and (spec.get("skill", {}) as Dictionary).has("chill"):
		chill(monster, int(spec["skill"]["chill"]))


func chill(monster: Monster, amount: int) -> void:
	if not monster.is_hittable() or monster.status.has("frozen"):
		return
	var total: int = stacks(monster) + amount
	if total < FULL:
		monster.status.apply("chill", CHILL_TIME, total)
		return
	monster.status.cure(["chill"])
	monster.status.apply("frozen", FROZEN_TIME)
	monster.inflict("stun", FROZEN_TIME, 0.0)  # bosses only turn brittle
	show_fx("deep_freeze", "frozen", monster.global_position)
	Sound.play("ice_big")


func _shatter(monster: Monster, spec: Dictionary) -> void:
	monster.status.cure(["frozen", "stun"])
	player.gauge.gain(1)
	if int(Game.stats()["refreeze"]) > 0:
		chill(monster, int(Game.stats()["refreeze"]))
	# Splinters: every shatter carries further, and brings Skybreak closer.
	var splinters: int = Game.hero.skill_level("splinters")
	if player.cooldowns.has("skybreak"):
		player.cooldowns["skybreak"] = maxf(0.1, float(player.cooldowns["skybreak"]) - 0.3 * splinters)
	Game.world.number(monster.center() - Vector2(0, monster.size().y * 0.5 + 22.0), "SHATTER", Color("bfeaff"), true)
	show_fx("deep_freeze", "shatter", monster.center())
	Game.world.shake(5.0)
	Sound.play("glass_burst")
	var shards: Dictionary = spec.duplicate()
	shards.merge({"percent": float(spec["percent"]) * int(spec["hits"]) * 0.45, "hits": 1, "element": "ice", "targets": 6, "follow_up": false, "status": {}, "skill": {"chill": 1 + ceili(splinters * 0.6)}}, true)
	for near: Monster in Game.world.monsters().duplicate():
		if near != monster and near.is_hittable() and Rect2(monster.center() - SPLASH * 0.5, SPLASH).intersects(near.hurt_rect()):
			SkillCaster.hit_monster(player, near, shards)


## Skating past enemies chills them.
func move(skill: Dictionary, level: int) -> bool:
	var distance: float = Scaling.value(skill["dash"], level)
	var from: Vector2 = player.center() - Vector2(0 if player.facing > 0 else distance, 50)
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and Rect2(from, Vector2(distance, 90)).intersects(monster.hurt_rect()):
			chill(monster, int(skill["chill"]))
	return false


func soften(damage: int, attacker: Node2D) -> int:
	if attacker is Monster and Game.hero.buffs.has("frost_armor"):
		chill(attacker as Monster, 3)
	return damage
