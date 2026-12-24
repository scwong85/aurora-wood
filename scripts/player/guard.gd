class_name Guard
extends RefCounted
## The parry of the sword line. A hit that arrives while the sword is up does no harm, and is answered at once.

const REST: float = 0.6  # safe time after a parry, so one attack cannot hit twice
const HOLD_REST: float = 0.4
const SHOVE: float = 330.0  # sends the attacker back about three steps
const RECOVERY: float = 0.16

var player: Player = null
var id: String = ""
var spec: Dictionary = {}
var time: float = 0.0
## While above zero every hit is ignored.
var safe: float = 0.0
var holding: bool = false


func is_up() -> bool:
	return time > 0.0


func raise(skill_id: String, seconds: float, hold: bool, counter: Dictionary) -> void:
	id = skill_id
	spec = counter
	time = seconds
	holding = hold
	player.attack_lock = seconds + RECOVERY


func drop() -> void:
	time = 0.0


func tick(delta: float) -> void:
	safe = maxf(0.0, safe - delta)
	if time > 0.0:
		time = maxf(0.0, time - delta)
		if time == 0.0 and holding:
			safe = maxf(safe, REST * 0.5)


## Real attacks (charges, shots, hazards, boss strikes) are worth twice as much as being bumped into.
func parry(from_x: float, attacker: Node2D) -> void:
	var monster: Monster = attacker as Monster
	var heavy: bool = monster == null or monster.state == Monster.State.CHARGE
	safe = HOLD_REST if holding else REST
	player.facing = 1 if from_x >= player.global_position.x else -1
	player.gauge.gain(2 if heavy else 1)
	if not holding:
		# Leaning on a boss is no attack, so it does not make the next parry free.
		if heavy or not monster.def.has("boss"):
			player.cooldowns.erase(id)
		time = 0.0
		player.swing("back", 0.26)
	var healing: float = float(Game.stats()["parry_heal"])
	if healing > 0.0:
		player.restore(ceili(float(Game.stats()["max_hp"]) * healing / 100.0), 0)
	Game.world.number(player.center() + Vector2(0, -34), "PERFECT!" if heavy else "PARRY", Color("ffe07a"), heavy)
	Sound.play("parry")
	SkillCaster.counter(player, spec, heavy, attacker)
	if monster != null:
		monster.shove(player.facing * SHOVE)
