class_name HeatStyle
extends Playstyle
## Pyromancer and Emberlord: every fire spell builds Heat, which strengthens all of them. At full Heat spells are
## stronger still but burn the caster, until Vent, Phoenix or Supernova lets it out. Detonate blows up burning enemies.

const SCORCH: float = 0.04  # share of maximum HP lost by casting at full Heat
const SCORCH_BONUS: float = 1.25
const COOL: float = 0.03


func prepare(spec: Dictionary) -> void:
	var skill: Dictionary = spec["skill"]
	if spec["element"] != "fire" or skill.has("spends") or spec["kind"] == "detonate":
		if skill.has("spends") and int(spec["spent"]) > 0:
			var share: float = COOL * int(spec["spent"])
			player.restore(ceili(share * float(Game.stats()["max_hp"])) if skill["kind"] == "vent" else 0, ceili(share * float(Game.stats()["max_mp"])))
		return
	var white: int = Game.hero.skill_level("white_fire")
	if player.gauge.value == player.gauge.most():
		spec["percent"] = float(spec["percent"]) * (SCORCH_BONUS + 0.06 * white)
		player.scorch(ceili(float(Game.stats()["max_hp"]) * SCORCH * (1.0 - 0.14 * white)))
	player.gauge.gain(1)
	if player.gauge.value == player.gauge.most():
		say("Too hot!", "ff8a4c")


func strike(spec: Dictionary) -> void:
	if spec["kind"] == "vent":
		var size: Vector2 = Vector2(float(spec["aoe"]["w"]), float(spec["aoe"]["h"]))
		SkillCaster.hit_area(player, Rect2(player.center() - size * 0.5, size), spec)
		return
	_detonate(spec)


func _detonate(spec: Dictionary) -> void:
	var lit: Array[Monster] = []
	var others: Array[Monster] = []
	for monster: Monster in Game.world.monsters():
		if monster.is_hittable() and monster.center().distance_to(player.center()) < float(spec["range"]):
			(lit if monster.status.has("burn") else others).append(monster)
	if lit.is_empty():
		say("Nothing burns", "ffcf9f")
		return
	Game.world.shake(3.0 + lit.size())
	Sound.play("burst")
	var spread: bool = Game.hero.skill_level("chain_fire") > 0
	for monster: Monster in lit.slice(0, int(spec["targets"])):
		# The fire that was still to come goes off at once.
		var burn: Dictionary = monster.status.active["burn"]
		var blast: Dictionary = spec.duplicate()
		blast["percent"] = float(spec["percent"]) * (1.0 + 0.12 * float(burn["time"]))
		var power: float = float(burn["power"])
		var spot: Vector2 = monster.center()
		monster.status.cure(["burn"])
		Game.world.fx(spec["fx"]["land"], spot, Color(str(spec["tint"])))
		SkillCaster.hit_monster(player, monster, blast)
		if monster.is_hittable() and Game.rng.randf() * 100.0 < float(Game.stats()["relight"]):
			monster.inflict("burn", 4.0, power)
		for near: Monster in others.duplicate():
			if near.is_hittable() and near.center().distance_to(spot) < 150.0:
				others.erase(near)
				var part: Dictionary = spec.duplicate()
				part["percent"] = float(spec["percent"]) * 0.5
				SkillCaster.hit_monster(player, near, part)
				if spread and near.is_hittable():
					near.inflict("burn", 4.0, power)


## Flash Step throws the hero backwards and leaves an explosion behind.
func move(skill: Dictionary, level: int) -> bool:
	var spec: Dictionary = SkillCaster.spec_for(skill, level)
	SkillCaster.hit_area(player, Rect2(player.center() - Vector2(90, 70), Vector2(180, 130)), spec)
	return false
