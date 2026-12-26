extends "res://tools/balance/bot.gd"
## The hero of tools/balance/bot.gd in the last area of the Shifting Wood, who also does what the boss asks of a party.
## A bot would do that at once, so it takes `slow` seconds to notice.

var falls: int = 0
var potions: int = 0
var slow: float = 0.7
var _seen: float = 0.0


func _ready() -> void:
	if OS.get_environment("DEAF") != "":
		slow = 999.0


func dress(job: String, level: int) -> CharacterData:
	fight = {"job": job, "level": level, "mode": "boss"}
	_count = {"hp_potions": 0, "mp_potions": 0}
	_dress_hero()
	return hero


func enter() -> void:
	world = Game.world
	player = Game.player
	hero.skill_keys.fill("")
	hero.item_keys.fill("")
	ground = player.global_position.y
	var bounds: Rect2 = world.map.bounds()
	edges = Vector2(bounds.position.x + 50.0, bounds.end.x - 50.0)
	_distance = _best_distance()


## Lanterns and roots come first, because the boss cannot be hurt or a friend is held.
func _targets() -> Array:
	var all: Array = super()
	var wards: Array = all.filter(func(m: Monster) -> bool: return m is Ward and (m as Ward).holds != Party.me)
	foe = world.party_boss() if world.party_boss() != null else world.boss()
	return wards if not wards.is_empty() and slow < 99.0 else all


func live() -> void:
	if player.dead:
		_let_go()
		_move(0)
		return
	var list: Array = _targets()
	if not _party_task() and not _dodge():
		_walk(list)
		_act(list)
	_potion_wait -= TICK
	if _potion_wait <= 0.0:
		_drink(float(Game.stats()["max_hp"]), float(Game.stats()["max_mp"]))
	potions = _count["hp_potions"]


## True while the hero is on the way to the others, or away from them.
func _party_task() -> bool:
	var marks: Array = world._fx.get_children().filter(func(n: Node) -> bool: return n is HeroMark and (n as HeroMark).kind in ["share", "apart"] and not n.is_queued_for_deletion())
	if marks.is_empty():
		_seen = 0.0
		return false
	_seen += TICK
	if _seen < slow or player.style.busy():
		return false
	var mark: HeroMark = marks[0]
	var here: float = player.global_position.x
	if mark.kind == "share":
		var goal: Node2D = HeroMark.hero(mark.ids[0])
		if goal == null or mark.ids[0] == Party.me or absf(goal.global_position.x - here) < 45.0:
			return false
		_let_go()
		_move(1 if goal.global_position.x > here else -1)
		return true
	# Everybody goes to a place of their own, in the order they stand now.
	var heroes: Array = HeroMark.standing()
	heroes.sort_custom(func(a: int, b: int) -> bool: return HeroMark.hero(a).global_position.x < HeroMark.hero(b).global_position.x)
	var middle: float = 0.0
	for id: int in heroes:
		middle += HeroMark.hero(id).global_position.x / heroes.size()
	var wide: float = 150.0
	middle = clampf(middle, edges.x + wide * heroes.size() * 0.5, edges.y - wide * heroes.size() * 0.5)
	var spot: float = middle + (heroes.find(Party.me) - (heroes.size() - 1) * 0.5) * wide
	if absf(spot - here) < 12.0:
		return false
	_let_go()
	_move(1 if spot > here else -1)
	return true
