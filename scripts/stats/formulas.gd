class_name Formulas
extends RefCounted
## Pure combat and progression maths. No node or autoload state, so it is unit tested directly.

const CONTACT_DEF_FACTOR: float = 0.5
const LEVEL_GAP: int = 5


## EXP needed to go from `level` to the next one.
static func exp_to_next(level: int, table: Dictionary) -> int:
	var base: float = float(table.get("base", 15.0))
	var power: float = float(table.get("power", 2.2))
	var wall: int = int(table.get("soft_wall_level", 70))
	var needed: float = base * pow(level, power)
	if level > wall:
		needed = base * pow(wall, power) * pow(float(table.get("soft_wall_mult", 1.15)), level - wall)
	return maxi(1, roundi(needed * _ease(level, table)))


## The first levels keep their pace; from then on each needs less than the curve alone would ask.
static func _ease(level: int, table: Dictionary) -> float:
	var ease: Dictionary = table.get("ease", {})
	if ease.is_empty():
		return 1.0
	var way: float = clampf(inverse_lerp(float(ease["from"]), float(ease["to"]), level), 0.0, 1.0)
	return pow(float(ease["factor"]), way)


## Weapon damage range before skill percent. Returns Vector2(min, max).
static func damage_range(main: float, secondary: float, multiplier: float, attack: float, mastery: float) -> Vector2:
	var high: float = (main * multiplier + secondary) * attack / 100.0
	var low: float = (main * multiplier * 0.9 * clampf(mastery, 0.1, 1.0) + secondary) * attack / 100.0
	return Vector2(maxf(1.0, floorf(low)), maxf(1.0, floorf(high)))


static func hit_chance(accuracy: float, avoid: float, attacker_level: int = 1, target_level: int = 1) -> float:
	var chance: float = 1.0 if avoid <= 0.0 else accuracy / avoid
	var gap: int = target_level - attacker_level
	if gap >= LEVEL_GAP:
		chance = minf(chance, 1.0) - 0.05 * (gap - LEVEL_GAP + 1)
	return clampf(chance, 0.05, 1.0)


## Damage multiplier when the target is 5+ levels above the attacker.
static func level_damage_mult(attacker_level: int, target_level: int) -> float:
	var gap: int = target_level - attacker_level
	return 1.0 if gap < LEVEL_GAP else maxf(0.3, 1.0 - 0.05 * (gap - LEVEL_GAP + 1))


## EXP multiplier when the monster is 5+ levels below the player.
static func level_exp_mult(player_level: int, monster_level: int) -> float:
	var gap: int = player_level - monster_level
	return 1.0 if gap < LEVEL_GAP else maxf(0.1, 1.0 - 0.1 * (gap - LEVEL_GAP + 1))


static func element_mult(element: String, target: Dictionary) -> float:
	if element in target.get("weak", []):
		return 1.5
	if element in target.get("resist", []):
		return 0.5
	return 1.0


static func final_damage(rolled: float, skill_percent: float, defense: float, modifier: float = 1.0) -> int:
	return maxi(1, floori(rolled * skill_percent / 100.0 * modifier - defense * CONTACT_DEF_FACTOR))


static func contact_damage(attack: float, defense: float) -> int:
	return maxi(1, floori(attack - defense * CONTACT_DEF_FACTOR))


## Full player-to-monster hit. Returns {miss, crit, damage}.
static func roll_hit(stats: Dictionary, level: int, target: Dictionary, percent: float, element: String,
		rng: RandomNumberGenerator, bonus_crit: float = 0.0) -> Dictionary:
	var target_level: int = int(target["level"])
	if rng.randf() > hit_chance(float(stats["acc"]), float(target.get("avoid", 0)), level, target_level):
		return {"miss": true, "crit": false, "damage": 0}
	var rolled: float = rng.randf_range(float(stats["dmg_min"]), float(stats["dmg_max"]))
	var modifier: float = element_mult(element, target) * level_damage_mult(level, target_level)
	var crit: bool = rng.randf() * 100.0 < float(stats["crit_rate"]) + bonus_crit
	if crit:
		modifier *= 1.0 + float(stats["crit_damage"]) / 100.0
	var damage: int = final_damage(rolled, percent, float(target.get("defense", 0)), modifier)
	return {"miss": false, "crit": crit, "damage": damage}
