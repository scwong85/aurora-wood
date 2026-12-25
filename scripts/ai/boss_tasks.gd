class_name BossTasks
extends RefCounted
## What a boss of the Shifting Wood asks of a party of two to four: share a blow, stand apart, break lanterns, cut a
## friend free. Which boss gives which is in data/dungeons.json. Only the game that runs the map gives tasks; the
## others hear of them as marks, and of wards as monsters.

const EVERY: float = 17.0
const TEXT: Dictionary = {
	"share": "The blow is meant for %s. Stand together to share it!", "apart": "Stand apart from each other!",
	"lantern": "Heart lanterns keep it safe. Break them all!", "snare": "Roots hold %s. Cut them free!",
}

var boss: Monster = null
var wait: float = 9.0
var _done: int = 0


func _init(owner: Monster = null) -> void:
	boss = owner


func tick(delta: float) -> void:
	if Game.world.run == null or not Game.world.in_company() or boss.aggro <= 0.0 and boss.hp >= int(boss.def["hp"]):
		return
	wait -= delta
	if wait <= 0.0 and boss.state == Monster.State.ROAM:
		var tasks: Array = DB.dungeons["together"][boss.id]
		wait = EVERY
		give(str(tasks[_done % tasks.size()]))
		_done += 1


func give(kind: String) -> void:
	var heroes: Array[int] = HeroMark.standing()
	if heroes.size() < 2:
		return
	Sound.play("roar")
	_hold_back({"share": 4.4, "apart": 3.4}.get(kind, 2.0))
	var chosen: int = heroes[Game.rng.randi_range(0, heroes.size() - 1)]
	match kind:
		"share":
			Game.world.mark_heroes(boss, "share", [chosen], 3.6)
		"apart":
			Game.world.mark_heroes(boss, "apart", heroes, 2.8)
		"lantern":
			for i: int in heroes.size():
				var x: float = lerpf(boss.span.x + 70.0, boss.span.y - 70.0, (i + 0.5) / heroes.size())
				boss.minions.append(Game.world.spawn_monster("heart_ward", Vector2(x, boss.home.y)))
			Game.world.mark_heroes(boss, "lantern", heroes, 0.0)
		"snare":
			var victim: Node2D = HeroMark.hero(chosen)
			var spot: Vector2 = Vector2(clampf(victim.global_position.x, boss.span.x + 40.0, boss.span.y - 40.0), 0.0)
			spot.y = Game.world.map.floor_below(Vector2(spot.x, victim.global_position.y - 24.0))
			var roots: Monster = Game.world.spawn_monster("root_snare", spot)
			boss.minions.append(roots)
			Game.world.mark_heroes(roots, "snare", [chosen], 0.0)


## A task that needs everybody to move leaves them time for it.
func _hold_back(seconds: float) -> void:
	boss.cooldown = maxf(boss.cooldown, seconds)
	if boss is Boss:
		(boss as Boss)._timer = maxf((boss as Boss)._timer, seconds)


## Too late: a lantern gives the boss new strength and bursts, roots squeeze the hero they hold.
func ran_out(ward: Ward) -> void:
	if ward.shields():
		boss.hp = mini(int(boss.def["hp"]), boss.hp + ceili(float(boss.def["hp"]) * 0.05))
		Game.world.number(boss.center(), "+5%", Color("8ff08a"), true)
	Game.world.mark_heroes(boss, "burst", HeroMark.standing() if ward.shields() else [ward.holds], 0.25)


static func is_warded() -> bool:
	return Game.world.monsters().any(func(m: Monster) -> bool: return m is Ward and m.shields() and m.is_hittable())
