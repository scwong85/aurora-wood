class_name Playstyle
extends RefCounted
## What makes one job line play differently from the others. The `style` entry of a job in classes.json picks the
## subclass; jobs without one use this class, which changes nothing. SkillCaster and Player call these hooks.

var player: Player = null
var job: String = ""
var _later: Array[Dictionary] = []  # things still to come: {"time", "run"}


static func create(hero: Player) -> Playstyle:
	var made: Playstyle = null
	match str(Game.hero.class_def().get("style", "")):
		"sky": made = SkyStyle.new()
		"earth": made = EarthStyle.new()
		"heat": made = HeatStyle.new()
		"frost": made = FrostStyle.new()
		"light": made = LightStyle.new()
		"aim": made = AimStyle.new()
		"moon": made = MoonStyle.new()
		"ghost": made = GhostStyle.new()
		"wind": made = WindStyle.new()
		"feather": made = FeatherStyle.new()
		_: made = Playstyle.new()
	made.player = hero
	made.job = Game.hero.class_id
	made.begin()
	return made


## Called once when the hero takes up this style.
func begin() -> void:
	pass


## Drops everything in progress: death, a new map or another job.
func clear() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Short text shown beside the gauge.
func note() -> String:
	return str(player.gauge.rules().get("name", ""))


## Colour of the gauge.
func tone() -> Color:
	return Color(str(player.gauge.rules().get("c", "ffc94a")))


## Asked when jump is pressed in the air. Returns true if the style made the hero jump again.
func hop() -> bool:
	return false


## True while the style itself moves or holds the hero, so no other action may start.
func busy() -> bool:
	return false


## How long before the end of an attack the next skill may already be pressed.
func early() -> float:
	return 0.0


## Walking speed, as a share of the usual.
func pace() -> float:
	return 1.0


# --- Casting ----------------------------------------------------------------------------------

## May refuse an attack, for example with an empty crossbow. Basic attacks pass an empty skill.
func allows(_skill: Dictionary) -> bool:
	return true


## Key pressed for a skill. Returns true if the style takes over, for example to charge it up.
func press(_id: String, _action: String) -> bool:
	return false


## Takes what a `spends` skill uses up, and returns how much that was.
func spend() -> int:
	var spent: int = player.gauge.spend()
	player.gauge.value = mini(spent, int(Game.stats()["gauge_keep"]))
	return spent


## What a skill with `fills` does: the gauge is full at once.
func fill() -> void:
	player.gauge.gain(player.gauge.most())


## Last changes to an attack before it is made.
func prepare(_spec: Dictionary) -> void:
	pass


## Runs at the moment of the strike, before it is resolved.
func striking(_spec: Dictionary) -> void:
	pass


## Resolves skill kinds that only this style knows.
func strike(_spec: Dictionary) -> void:
	pass


## Skill types that only this style knows.
func act(_skill: Dictionary, _level: int) -> void:
	pass


## A movement skill. Returns true if the style has moved the hero, so no dash follows.
func move(_skill: Dictionary, _level: int) -> bool:
	return false


# --- Hitting ----------------------------------------------------------------------------------

func reach(area: Rect2, _spec: Dictionary) -> Rect2:
	return area


## An area was struck, whether or not a monster stood in it.
func struck(_area: Rect2, _spec: Dictionary) -> void:
	pass


func damage_mult(_monster: Monster, _spec: Dictionary) -> float:
	return 1.0


func sharpen(_stats: Dictionary, _spec: Dictionary) -> void:
	pass


func landed(_monster: Monster, _spec: Dictionary) -> void:
	pass


# --- Being hit and healed ---------------------------------------------------------------------

## Damage left after what the style takes away.
func soften(damage: int, _attacker: Node2D) -> int:
	return damage


## True if a hit does not interrupt or push the hero.
func steady() -> bool:
	return false


## True if monsters cannot see the hero.
func hidden() -> bool:
	return false


func overheal(_amount: int) -> void:
	pass


# --- Shared helpers ---------------------------------------------------------------------------

func _soon(time: float, run: Callable) -> void:
	_later.append({"time": time, "run": run})


## Call this in `tick` if the style uses `_soon`.
func _run_later(delta: float) -> void:
	for thing: Dictionary in _later.duplicate():
		thing["time"] = float(thing["time"]) - delta
		if float(thing["time"]) <= 0.0:
			_later.erase(thing)
			(thing["run"] as Callable).call()


func rank() -> int:
	return int(Game.hero.class_def()["tier"])


func show_fx(id: String, part: String, spot: Vector2, facing: int = 1) -> void:
	var layers: Array = (DB.effects.get(id, {}) as Dictionary).get(part, [])
	Game.world.fx(layers, spot, Color(str(DB.skills[id]["tint"])), facing)
	if Game.world.shared != null:
		Game.world.shared.look(id, 0, part, spot, facing)


func say(text: String, color: String, big: bool = false) -> void:
	Game.world.number(player.center() + Vector2(0, -34), text, Color(color), big)


## The closest monster in front of the hero, or null.
func ahead(range_px: float, height: float = 110.0) -> Monster:
	var best: Monster = null
	for monster: Monster in Game.world.monsters():
		var offset: Vector2 = monster.center() - player.center()
		if monster.is_hittable() and offset.x * player.facing > -10.0 and absf(offset.y) < height and offset.length() < range_px:
			range_px = offset.length()
			best = monster
	return best


## Moves the hero in one step. The camera glides after instead of jumping.
func jump_to(spot: Vector2) -> void:
	player.global_position = spot
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
