class_name SharedRun
extends Node
## Keeps one dungeon run the same for everybody in it. The host's game moves the monsters; the others show them.
## Each game decides for itself what hits its own hero, and how hard its own hero hits, so nobody waits for the line.
## Damage travels as a share of a monster's health, because every hero fights monsters of their own level.

const MOVES: float = 1.0 / 15.0
const SNAPS: float = 1.0 / 12.0
const LEAVING: float = 5.0  # time to pick things up before the party moves on
const ROW: int = 8

var world: World = null
var run: DungeonRun = null
var host: bool = true
var allies: Dictionary = {}  # number -> Ally, for friends in the same area
var others: Array = []  # friends who are in this run
var countdown: float = -1.0
var _welcomed: Array = []
var _here: Dictionary = {}
var _asked: Dictionary = {}
var _monsters: Dictionary = {}  # number -> Monster
var _next: int = 1
var _move: float = 0.0
var _snap: float = 0.0
var _ready_to_play: bool = false
var _wanted: int = 0  # area the host is in, for a game that is still loading the last one


## A new area is built. Friends' heroes appear as soon as their games report from it.
func arrived() -> void:
	allies.clear()
	_monsters.clear()
	_welcomed.clear()
	_asked.clear()
	_next = 1
	countdown = -1.0
	run.party = others.size() + 1
	_ready_to_play = host
	if host:
		for id: int in others:
			_welcome(id)
	else:
		_say("here", [run.number])


func dress(id: int) -> void:
	if ally(id) != null:
		ally(id).dress(Party.members[id])


func ally(id: int) -> Ally:
	return allies[id] if allies.has(id) and is_instance_valid(allies[id]) else null


## Heroes a monster can go after.
func prey() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for id: int in allies:
		var friend: Ally = ally(id)
		if friend != null and not friend.dead and not friend.unseen():
			found.append(friend)
	return found


# --- Coming and going -----------------------------------------------------------------------------

func gone(id: int) -> void:
	others.erase(id)
	_welcomed.erase(id)
	_here.erase(id)
	_asked.erase(id)
	if ally(id) != null:
		ally(id).queue_free()
	allies.erase(id)
	if id == Party.HOST and not run.cleared:
		send_home("The host has left the wood")


## The party is no more. A host goes on alone, the others have nobody who moves the monsters.
func alone() -> void:
	others.clear()
	for id: int in allies:
		if ally(id) != null:
			ally(id).queue_free()
	allies.clear()
	if not host and not run.cleared:
		send_home("The wood closes behind you")


func leave() -> void:
	_say("left")


func send_home(why: String) -> void:
	Game.toast(why, Color("ffd9a0"))
	Events.hero_rose.emit()
	world.keep_drops()
	world.revive(false)


# --- Messages ---------------------------------------------------------------------------------------

func _say(kind: String, parts: Array = [], target: int = 0) -> void:
	Party.send(kind, parts, target)


## Host: to friends who have the current area on their screen.
func _tell(kind: String, parts: Array) -> void:
	for id: int in _welcomed:
		_say(kind, parts, id)


func hear(from: int, m: Array) -> void:
	if m[0] == "left":
		gone(from)
		return
	if not from in others:
		return
	if m[0] == "here" and host:
		_here[from] = m[1]
		_welcome(from)
	elif m[0] == "move":
		_hear_move(from, m[1], m[2])
	elif m[0] == "heal":
		if (m[2] as Rect2).intersects(Game.player.hurt_rect()) and not Game.player.dead and not world._travelling:
			Game.player.restore(ceili(clampf(m[1], 0.0, 1.0) * float(Game.stats()["max_hp"])), 0)
	elif m[0] in ["swing", "look", "fly", "pillar"]:
		_hear_art(from, m)
	elif host:
		_hear_as_host(from, m)
	else:
		_hear_as_guest(m)


func _welcome(id: int) -> void:
	if not host or _here.get(id, -1) != run.number or id in _welcomed:
		return
	_welcomed.append(id)
	var list: Array = []
	for number: int in _monsters:
		var monster: Monster = _monsters[number]
		if is_instance_valid(monster) and monster.is_hittable():
			list.append([number, monster.id, monster.home, monster.def.has("champion")])
	_say("all", [run.number, list], id)


func _hear_as_host(from: int, m: Array) -> void:
	match str(m[0]):
		"hit":
			var monster: Monster = _monster(m[1])
			if monster != null and from in _welcomed:
				monster.struck_from_afar(clampf(m[2], 0.0, 1.0), signi(m[3]))
		"afflict":
			var monster: Monster = _monster(m[1])
			if monster != null and DB.statuses.has(m[2]):
				monster.inflict(m[2], clampf(m[3], 0.0, 30.0), 0.0)  # the friend's own game counts the damage
		"push":
			var monster: Monster = _monster(m[1])
			if monster != null:
				monster.shove(clampf(m[2], -900.0, 900.0))
		"daze":
			var monster: Monster = _monster(m[1])
			if monster != null:
				monster.daze(clampf(m[2], 0.0, 10.0), 1 if m[3] > 0 else -1)
		"onward":
			ask_onward(from)
		"rise":
			_raise(from)


func _hear_as_guest(m: Array) -> void:
	match str(m[0]):
		"all":
			if m[1] != run.number or _ready_to_play:
				return
			_ready_to_play = true
			for row: Variant in m[2]:
				if row is Array and row.size() == 4 and row[0] is int and row[1] is String and row[2] is Vector2 and row[3] is bool:
					_make(row[0], row[1], row[2], row[3])
		"spawn":
			if _ready_to_play:
				_make(m[1], m[2], m[3], m[4])
		"snap":
			if _ready_to_play and m[1] == run.number:
				_hear_snap(m[2], m[3], m[4], m[5], m[6])
		"die":
			var monster: Monster = _monster(m[1])
			if monster != null:
				monster.hp = 0
				monster._die()
		"shot":
			var monster: Monster = _monster(m[1])
			var shot: Dictionary = shot_of(monster, m[2]) if monster != null else {}
			if not shot.is_empty():
				world.shoot_from_monster(monster, m[3], shot, m[4], m[5], m[6], clampf(m[7], 0.0, 4.0))
		"hazard":
			var monster: Monster = _monster(m[1])
			if monster != null and Hazard.SHAPES.has(m[2]):
				world.add_hazard(m[2], m[3], clampf(m[4], 0.0, 10.0), monster, float(monster.def["attack"]) * clampf(m[5], 0.0, 4.0), signi(m[6]))
		"countdown":
			_count(m[1])
		"area":
			_go(m[1])
		"risen":
			run.revives = m[2]
			if m[1] == Party.me:
				rise()
		"over":
			_lost()


# --- Monsters -----------------------------------------------------------------------------------------

func _monster(number: int) -> Monster:
	return _monsters[number] if _monsters.has(number) and is_instance_valid(_monsters[number]) and _monsters[number].is_hittable() else null


## Host: a monster has appeared.
func spawned(monster: Monster) -> void:
	if not host:
		return
	monster.number = _next
	_monsters[_next] = monster
	_next += 1
	_tell("spawn", [monster.number, monster.id, monster.home, monster.def.has("champion")])


func _make(number: int, id: String, feet: Vector2, champion: bool) -> void:
	if not DB.monsters.has(id) or _monsters.has(number) or _monsters.size() > 200:
		return
	var monster: Monster = world.spawn_monster(id, feet, champion)
	monster.puppet = true
	monster.number = number
	_monsters[number] = monster


func died(monster: Monster) -> void:
	if host:
		_tell("die", [monster.number])


func hurt(monster: Monster, damage: int, direction: int) -> void:
	_say("hit", [monster.number, float(damage) / float(monster.def["hp"]), direction], Party.HOST)


## The three places a monster keeps its shots. A number is sent instead of the shot itself.
static func shot_of(monster: Monster, place: int) -> Dictionary:
	var shot: Variant = [monster.def, monster.def.get("move", {}), monster.def.get("script", {})][clampi(place, 0, 2)].get("shot", {})
	return shot if shot is Dictionary else {}


func shot(monster: Monster, direction: Vector2, shot_def: Dictionary, spot: Vector2, goal: Vector2, side: float, power: float) -> void:
	if not host:
		return
	for place: int in 3:
		if is_same(shot_of(monster, place), shot_def):
			var from: Vector2 = spot if spot != Vector2.INF else monster.center()
			_tell("shot", [monster.number, place, direction, from, goal if goal != Vector2.INF else from, side, power * monster.status.attack_mult()])
			return


func hazard(monster: Monster, kind: String, area: Rect2, delay: float, attack: float, direction: int) -> void:
	if host:
		_tell("hazard", [monster.number, kind, area, delay, attack / float(monster.def["attack"]), direction])


func _send_snap() -> void:
	var rows: PackedFloat32Array = []
	for number: int in _monsters:
		var monster: Monster = _monster(number)
		if monster != null:
			var phase: int = (monster as Boss).phase if monster is Boss else 0
			rows.append_array([number, monster.position.x, monster.position.y, monster.state + (10 if monster._moving else 0), monster.facing,
				monster.hp / float(monster.def["hp"]), phase, monster.modulate.a])
	_tell("snap", [run.number, world.area.left(), world.area.open, run.revives, run.time, rows])


func _hear_snap(left: int, open: bool, revives: int, time: float, rows: PackedFloat32Array) -> void:
	run.revives = revives
	run.time = time
	world.area.hear(left, open)
	for i: int in rows.size() / ROW:
		var row: PackedFloat32Array = rows.slice(i * ROW, (i + 1) * ROW)
		var monster: Monster = _monster(int(row[0]))
		if monster != null and Array(row).all(func(n: float) -> bool: return is_finite(n)):
			monster.follow(row)


# --- Heroes ----------------------------------------------------------------------------------------------

func _hear_move(from: int, number: int, parts: PackedFloat32Array) -> void:
	if number != run.number:
		if ally(from) != null:
			ally(from).queue_free()
			allies.erase(from)
		return
	if ally(from) == null:
		var friend: Ally = Ally.new()
		friend.id = from
		allies[from] = friend
		world._actors.add_child(friend)
	ally(from).hear_move(parts)


func swing(anim: String, duration: float) -> void:
	_say("swing", [anim, duration])


## `key` is a skill or "weapon:<type>", `part` one of its lists of layers.
func look(key: String, step: int, part: String, spot: Vector2, facing: int) -> void:
	_say("look", [key, step, part, spot, facing])


func fly(spec: Dictionary, spot: Vector2, direction: Vector2, reach: float) -> void:
	if spec.has("key"):
		_say("fly", [spec["key"], spec.get("step", 0), spot, direction, reach])


func pillar(spot: Vector2) -> void:
	_say("pillar", [spot])


## Healing reaches friends as the same share of their own health.
func heal(share: float, area: Rect2) -> void:
	_say("heal", [share, area])


func _hear_art(from: int, m: Array) -> void:
	var friend: Ally = ally(from)
	if friend == null:
		return
	match str(m[0]):
		"swing":
			friend.swing(m[1], m[2])
		"look":
			var layers: Variant = _recipe(m[1], m[2]).get(m[3], [])
			if layers is Array and m[3] == "field":
				world.show_field(layers, m[4], _tint(m[1]), clampf(_life(m[1]), 0.5, 20.0))
			elif layers is Array:
				world.fx(layers, m[4], _tint(m[1]), 1 if m[5] >= 0 else -1, friend if m[3] in ["cast", "strike", "charged"] and friend.position.distance_to(m[4]) < 90.0 else null)
		"fly":
			var recipe: Dictionary = _recipe(m[1], m[2])
			var skill: Dictionary = DB.skills.get(m[1], {})
			var art: String = str(skill.get("projectile", "")) if not skill.is_empty() else str(DB.weapon_types.get(str(m[1]).trim_prefix("weapon:"), {}).get("projectile", ""))
			if recipe.has("shot") or art != "":
				world.show_shot(recipe, art, _tint(m[1]), m[3], (m[4] as Vector2).normalized(), clampf(m[5], 40.0, 900.0), int(Scaling.value(skill.get("targets", 1), 10)))
		"pillar":
			var spot: Vector2 = m[1]
			if world.pillars.size() < 12:
				var rock: RockPillar = RockPillar.new()
				rock.position = spot
				world._fx.add_child(rock)


static func _recipe(key: String, step: int) -> Dictionary:
	var recipe: Dictionary = DB.effects.get(key, {})
	if recipe.has("combo"):
		recipe = recipe["combo"][posmod(step, recipe["combo"].size())]
	return recipe


static func _tint(key: String) -> Color:
	return Color(str(DB.skills[key]["tint"])) if DB.skills.has(key) else Color.WHITE


static func _life(key: String) -> float:
	return Scaling.value(DB.skills[key].get("duration", 4.0), 1) if DB.skills.has(key) else 4.0


# --- Falling and getting up ---------------------------------------------------------------------------------

func ask_rise() -> void:
	if host:
		_raise(Party.me)
	else:
		_say("rise", [], Party.HOST)


func _raise(id: int) -> void:
	if run.revives <= 0:
		return
	run.revives -= 1
	_say("risen", [id, run.revives])
	if id == Party.me or others.is_empty():
		rise()


func rise() -> void:
	if Game.player.dead:
		world.stand_up()
		Events.hero_rose.emit()


func _lost() -> void:
	if Game.player.dead:
		send_home("The wood sends the party home")


## With no revives left and nobody standing the run is over.
func _check_lost() -> void:
	if run.revives > 0 or not Game.player.dead or run.cleared:
		return
	for id: int in others:
		if ally(id) == null or not ally(id).dead:
			return
	_say("over")
	_lost()


# --- Moving on ----------------------------------------------------------------------------------------------

## Somebody stands in the open gate. The party follows after a moment, or at once when everybody has asked.
func ask_onward(id: int) -> void:
	if not host:
		if countdown < 0.0:
			_say("onward", [], Party.HOST)
		return
	if not world.area.open or run.number + 1 >= run.areas.size():
		return
	_asked[id] = true
	if countdown < 0.0:
		_say("countdown", [LEAVING])
		_count(LEAVING)
	if _asked.size() > others.size():
		countdown = 0.0


func _count(seconds: float) -> void:
	countdown = clampf(seconds, 0.0, 30.0)
	Game.toast("The party moves on in %d seconds" % roundi(countdown), Color("ffe07a"))


func _go(number: int) -> void:
	_wanted = clampi(number, 0, run.areas.size() - 1)
	if number <= run.number or number >= run.areas.size() or world._travelling:
		return
	countdown = -1.0
	if host:
		_say("area", [number])
	if Game.player.dead:
		rise()
	world.keep_drops()
	Events.run_moves_on.emit()
	world.travel(run.map_id(number), "")


func _physics_process(delta: float) -> void:
	if world._travelling:
		return
	if not host and _wanted > run.number:
		_go(_wanted)
		return
	if countdown >= 0.0:
		countdown = maxf(0.0, countdown - delta)
		if host and countdown <= 0.0:
			_go(run.number + 1)
			return
	_move -= delta
	if _move <= 0.0:
		_move = MOVES
		_say("move", [run.number, Ally.report(Game.player)])
	if not host:
		return
	_snap -= delta
	if _snap <= 0.0:
		_snap = SNAPS
		_send_snap()
		_check_lost()
