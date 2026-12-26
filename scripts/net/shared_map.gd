class_name SharedMap
extends Node
## Keeps one map the same for everybody in the party who is on it. One game, the one that was there first, runs its
## monsters; the others show them. When that game leaves or falls silent, the next one takes the map over.
## Each game decides for itself what hits its own hero, and how hard its own hero hits, so nobody waits for the line.
## Damage travels as a share of a monster's health, because every hero fights monsters of at least their own level.

const MOVES: float = 1.0 / 15.0
const SNAPS: float = 1.0 / 12.0
const BEAT: float = 0.5  # a hero who stands still is heard this often
const WHOLE: float = 1.0  # and all monsters, moving or not, this often
const SILENCE: float = 2.5  # then the map needs somebody else
const TURN: float = 1.5  # more for each hero who may take it over before this one
const ROW: int = 10  # bytes for a monster

var world: World = null
var place: int = 0
var here: Array = []  # friends on this map
var allies: Dictionary = {}  # number -> Ally
## Whether this game runs the map, else who does (0: not known yet). The higher `term` is right if two claim it.
var mine: bool = true
var owner_id: int = 0
var term: int = 0
var _filled: bool = false  # the list of monsters has arrived
var _quiet: float = 0.0
var _monsters: Dictionary = {}  # number -> Monster
var _next: int = 1
var _due: Dictionary = {}  # friends for whom the boss of this map is back
var _was_due: bool = false
var _move: float = 0.0
var _still: float = 0.0
var _snap: float = 0.0
var _whole: float = 0.0
var _last_move: PackedFloat32Array = []
var _last_rows: Dictionary = {}
var _last_extra: Array = []


## Called on every new map, before anything lives on it, and when a party `begins`. Whoever joins a party then gives
## way to the friends who are already on the map.
func arrived(begins: bool = false) -> void:
	allies.clear()
	_monsters.clear()
	_due.clear()
	_last_rows.clear()
	here = []
	_next = 1
	place = _place()
	owner_id = 0
	_quiet = _patience()
	mine = _is_first()
	term = 1 if mine and not begins else 0
	_filled = mine
	if mine:
		for monster: Monster in world.monsters():
			spawned(monster)
	_was_due = world.boss_is_back()
	_announce(0)
	_count_heads()
	world.company_changed()


## Trials, races and lone dungeon runs are nobody else's.
func _place() -> int:
	var id: String = str(world.map.def["id"])
	return key_of(id if world.run == null and not World.is_solo(id) else "%s#%d" % [id, Party.me])


static func key_of(text: String) -> int:
	return text.hash()


func _is_first() -> bool:
	return not Party.places.values().has(place)


## Negative numbers give the game that runs the map longer to answer.
func _patience() -> float:
	return 0.0


func _announce(target: int) -> void:
	Party.send("here", [place, mine, term, _was_due], target)


# --- Friends on this map --------------------------------------------------------------------------

## Friends the hero is with, for everything that is different in company.
func company() -> int:
	return here.size()


func _may_be_here(_id: int) -> bool:
	return true


func _count_heads() -> void:
	var now: Array = Party.places.keys().filter(func(id: int) -> bool: return Party.places[id] == place and Party.members.has(id) and _may_be_here(id))
	now.sort()
	if now == here:
		return
	here = now
	_last_move = []
	for id: int in allies.keys():
		if not id in here:
			if ally(id) != null:
				ally(id).queue_free()
			allies.erase(id)
	world.company_changed()


func ally(id: int) -> Ally:
	return allies[id] if allies.has(id) and is_instance_valid(allies[id]) else null


func dress(id: int) -> void:
	if ally(id) != null:
		ally(id).dress(Party.members[id])


## Heroes a monster can go after.
func prey() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for id: int in allies:
		var friend: Ally = ally(id)
		if friend != null and not friend.dead and not friend.unseen():
			found.append(friend)
	return found


## Somebody left the party.
func gone(id: int) -> void:
	_due.erase(id)
	_owner_left(id)
	_count_heads()


## The party is no more.
func alone() -> void:
	if not mine:
		_take_over()
	_count_heads()


func _owner_left(id: int) -> void:
	if not mine and id == owner_id:
		owner_id = 0
		_quiet = SILENCE


# --- Messages -------------------------------------------------------------------------------------

## To friends on this map, or to one of them.
func _say(kind: String, parts: Array = [], target: int = 0) -> void:
	if target != 0 or here.size() == Party.friends().size():
		if not here.is_empty() or target != 0:
			Party.send(kind, parts, target)
		return
	for id: int in here:
		Party.send(kind, parts, id)


func ask_owner(kind: String, parts: Array) -> void:
	if not mine and owner_id != 0:
		Party.send(kind, parts, owner_id)


func hear(from: int, m: Array) -> void:
	if from == owner_id:
		_quiet = minf(_quiet, 0.0)
	match str(m[0]):
		"here":
			_hear_here(from, m[1], m[2], m[3], m[4])
		"move":
			_hear_move(from, m[1], m[2])
		"all":
			if m[1] == place and _outranks(from, m[2]):
				_hear_all(from, m[2], m[3], m[4])
		"snap":
			if m[1] == place:
				_hear_snap(from, m[2], m[3], m[4], m[5])
		"heal":
			if from in here and (m[2] as Rect2).intersects(Game.player.hurt_rect()) and not Game.player.dead and not world._travelling:
				Game.player.restore(ceili(clampf(m[1], 0.0, 1.0) * float(Game.stats()["max_hp"])), 0)
		"boon":
			if from in here and (m[3] as Rect2).intersects(Game.player.hurt_rect()) and not Game.player.dead and not world._travelling:
				Game.player.receive(m[1], m[2])
		"help":
			if ally(from) != null and Game.player.dead and ally(from).position.distance_to(Game.player.global_position) < 200.0:
				world.helped_up(ally(from).hero_name)
		"swing", "look", "fly", "pillar":
			FxBase.for_friend = true
			_hear_art(from, m)
			FxBase.for_friend = false
		_:
			if mine and from in here:
				_hear_as_owner(m)
			elif from == owner_id and _filled:
				_hear_as_guest(m)


func _hear_here(from: int, at: int, owns: bool, its_term: int, due: bool) -> void:
	_due[from] = due and at == place
	if at != place:
		_owner_left(from)
		_count_heads()
		return
	_count_heads()
	if mine and not owns:
		_send_all(from)
	elif mine and not _outranks(from, its_term):
		_announce(from)
	elif owns and _outranks(from, its_term):
		_follow(from, its_term)
	elif not owns and from == owner_id:
		owner_id = 0


## True if the other game is right to run this map.
func _outranks(from: int, its_term: int) -> bool:
	var now: int = Party.me if mine else owner_id
	return its_term > term or its_term == term and (now == 0 or from <= now)


## Somebody else runs the map from now on. Its monsters arrive with the next "all".
func _follow(id: int, its_term: int) -> void:
	term = its_term
	_quiet = minf(_quiet, 0.0)
	if id == owner_id:
		return
	owner_id = id
	if mine:
		mine = false
		_filled = false
		_monsters.clear()
		world.forget_monsters()
		_announce(0)


func _take_over() -> void:
	mine = true
	owner_id = 0
	term += 1
	_filled = true
	_last_rows.clear()
	for number: int in _monsters:
		_next = maxi(_next, number + 1)
		if _monster(number) != null:
			_monster(number).come_alive()
	_announce(0)
	for id: int in here:
		_send_all(id)


# --- Monsters -----------------------------------------------------------------------------------------

func _monster(number: int) -> Monster:
	return _monsters[number] if _monsters.has(number) and is_instance_valid(_monsters[number]) and _monsters[number].is_hittable() else null


static func _entry(monster: Monster) -> Array:
	return [monster.number, monster.id, monster.home, monster.def.has("champion"), monster.slot]


func _send_all(id: int) -> void:
	var list: Array = []
	for number: int in _monsters:
		if _monster(number) != null:
			list.append(_entry(_monsters[number]))
	Party.send("all", [place, term, list, world.waiting_slots()], id)
	_whole = 0.0


## The map as the game that runs it sees it. What is known already stays, so a change of hands is not noticed.
func _hear_all(from: int, its_term: int, list: Array, slots: PackedInt32Array) -> void:
	_follow(from, its_term)
	_filled = true
	world.keep_slots(slots)
	var known: Dictionary = {}
	for row: Variant in list:
		if row is Array and row.size() == 5 and row[0] is int and row[1] is String and row[2] is Vector2 and row[2].is_finite() and row[3] is bool and row[4] is int:
			known[row[0]] = true
			if _monster(row[0]) == null or _monster(row[0]).id != row[1]:
				_forget(row[0])
				_make(row[0], row[1], row[2], row[3], row[4])
	for number: int in _monsters.keys():
		if not known.has(number):
			_forget(number)


func _forget(number: int) -> void:
	if _monster(number) != null:
		world.forget(_monsters[number])
	_monsters.erase(number)


## A monster has appeared. Counts only where the map is run.
func spawned(monster: Monster) -> void:
	if not mine:
		return
	monster.number = _next
	_monsters[_next] = monster
	_next += 1
	_say("spawn", _entry(monster))


func _make(number: int, id: String, feet: Vector2, champion: bool, slot: int) -> void:
	if not DB.monsters.has(id) or _monsters.has(number) or _monsters.size() > 200:
		return
	var monster: Monster = world.spawn_monster(id, feet, champion, slot)
	monster.puppet = true
	monster.number = number
	_monsters[number] = monster


func died(monster: Monster) -> void:
	if mine:
		_say("die", [monster.number])
	_monsters.erase(monster.number)
	if monster.def.has("boss"):
		_due.clear()


func hurt(monster: Monster, damage: int, direction: int) -> void:
	ask_owner("hit", [monster.number, float(damage) / float(monster.def["hp"]), direction])


## A boss waits for the first hero on the map who has not beaten it lately.
func somebody_is_due() -> bool:
	return here.any(func(id: int) -> bool: return _due.get(id, false))


## The three places a monster keeps its shots. A number is sent instead of the shot itself.
static func shot_of(monster: Monster, at: int) -> Dictionary:
	var shot_def: Variant = [monster.def, monster.def.get("move", {}), monster.def.get("script", {})][clampi(at, 0, 2)].get("shot", {})
	return shot_def if shot_def is Dictionary else {}


func shot(monster: Monster, direction: Vector2, shot_def: Dictionary, spot: Vector2, goal: Vector2, side: float, power: float) -> void:
	if not mine or here.is_empty():
		return
	for at: int in 3:
		if is_same(shot_of(monster, at), shot_def):
			var from: Vector2 = spot if spot != Vector2.INF else monster.center()
			_say("shot", [monster.number, at, direction, from, goal if goal != Vector2.INF else from, side, power * monster.status.attack_mult()])
			return


func hazard(monster: Monster, kind: String, area: Rect2, delay: float, attack: float, direction: int) -> void:
	if mine:
		_say("hazard", [monster.number, kind, area, delay, attack / float(monster.def["attack"]), direction])


## A task of a boss for the party.
func task(monster: Monster, kind: String, ids: PackedInt32Array, seconds: float) -> void:
	if mine:
		_say("task", [monster.number, kind, ids, seconds])


## Number, place in quarter pixels, health, state with bits for moving and facing, boss phase and see-through.
static func pack_row(monster: Monster) -> PackedByteArray:
	var row: PackedByteArray = []
	row.resize(ROW)
	row.encode_u16(0, monster.number & 0xffff)
	row.encode_s16(2, clampi(roundi(monster.position.x * 4.0), -32768, 32767))
	row.encode_s16(4, clampi(roundi(monster.position.y * 4.0), -32768, 32767))
	row.encode_u16(6, clampi(ceili(monster.hp / float(monster.def["hp"]) * 65535.0), 1, 65535))
	row[8] = monster.state + (8 if monster._moving else 0) + (16 if monster.facing > 0 else 0) + (((monster as Boss).phase if monster is Boss else 0) << 5)
	row[9] = roundi(clampf(monster.modulate.a, 0.0, 1.0) * 255.0)
	return row


## Back to what Monster.follow reads: number, x, y, state (10 more if it moves), facing, share of health, phase, see-through.
static func unpack_row(rows: PackedByteArray, at: int) -> PackedFloat32Array:
	var bits: int = rows[at + 8]
	return [rows.decode_u16(at), rows.decode_s16(at + 2) / 4.0, rows.decode_s16(at + 4) / 4.0, (bits & 7) + (10 if bits & 8 else 0), 1 if bits & 16 else -1,
		rows.decode_u16(at + 6) / 65535.0, bits >> 5, rows[at + 9] / 255.0]


## Only what has changed, and everything once a second.
func _send_snap() -> void:
	_whole -= SNAPS
	var whole: bool = _whole <= 0.0
	if whole:
		_whole = WHOLE
	var rows: PackedByteArray = []
	for number: int in _monsters:
		if _monster(number) != null:
			var row: PackedByteArray = pack_row(_monsters[number])
			if whole or _last_rows.get(number) != row:
				_last_rows[number] = row
				rows.append_array(row)
	var extra: Array = _extra()
	if whole or not rows.is_empty() or extra != _last_extra:
		_last_extra = extra
		_say("snap", [place, term, whole, rows, extra])


func _extra() -> Array:
	return []


func _hear_extra(_parts: Array) -> void:
	pass


func _hear_snap(from: int, its_term: int, whole: bool, rows: PackedByteArray, extra: Array) -> void:
	if not _outranks(from, its_term):
		if mine:
			_announce(from)
		return
	if from != owner_id:
		_follow(from, its_term)
	if not _filled:
		if whole:
			_announce(from)
		return
	_hear_extra(extra)
	var strangers: bool = false
	var seen: Dictionary = {}
	for at: int in range(0, rows.size() - ROW + 1, ROW):
		var row: PackedFloat32Array = unpack_row(rows, at)
		seen[int(row[0])] = true
		if _monster(int(row[0])) != null:
			_monster(int(row[0])).follow(row)
		else:
			strangers = true
	if whole:
		# A stuck line can lose messages. Then the lists differ, and the whole one is asked for again.
		for number: int in _monsters.keys():
			if not seen.has(number):
				_forget(number)
		if strangers:
			_announce(from)


func _hear_as_owner(m: Array) -> void:
	var monster: Monster = _monster(m[1]) if m.size() > 1 and m[1] is int else null
	if monster == null:
		return
	match str(m[0]):
		"hit":
			monster.struck_from_afar(clampf(m[2], 0.0, 1.0), signi(m[3]))
		"afflict":
			if DB.statuses.has(m[2]):
				monster.inflict(m[2], clampf(m[3], 0.0, 30.0), 0.0)  # the friend's own game counts the damage
		"push":
			monster.shove(clampf(m[2], -900.0, 900.0))
		"daze":
			monster.daze(clampf(m[2], 0.0, 10.0), 1 if m[3] > 0 else -1)


func _hear_as_guest(m: Array) -> void:
	if m[0] == "spawn":
		_make(m[1], m[2], m[3], m[4], m[5])
		return
	var monster: Monster = _monster(m[1]) if m.size() > 1 and m[1] is int else null
	if monster == null:
		return
	match str(m[0]):
		"die":
			monster.hp = 0
			monster._die()
		"shot":
			var shot_def: Dictionary = shot_of(monster, m[2])
			if not shot_def.is_empty():
				world.shoot_from_monster(monster, m[3], shot_def, m[4], m[5], m[6], clampf(m[7], 0.0, 4.0))
		"task":
			if m[2] in ["share", "apart", "burst", "lantern", "snare"] and not (m[3] as PackedInt32Array).is_empty():
				world.mark_heroes(monster, m[2], Array(m[3]), clampf(m[4], 0.0, 10.0))
		"hazard":
			if Hazard.SHAPES.has(m[2]):
				world.add_hazard(m[2], m[3], clampf(m[4], 0.0, 10.0), monster, float(monster.def["attack"]) * clampf(m[5], 0.0, 4.0), signi(m[6]))


# --- Heroes ----------------------------------------------------------------------------------------------

func _hear_move(from: int, at: int, parts: PackedFloat32Array) -> void:
	if at != place or not from in here:
		return
	if ally(from) == null:
		var friend: Ally = Ally.new()
		friend.id = from
		allies[from] = friend
		world._actors.add_child(friend)
	ally(from).hear_move(parts)
	world.reached(ally(from))


func _send_move(delta: float) -> void:
	_still += delta
	_move -= delta
	if _move > 0.0 or here.is_empty():
		return
	_move = MOVES
	var now: PackedFloat32Array = Ally.report(Game.player)
	if now != _last_move or _still > BEAT:
		_last_move = now
		_still = 0.0
		_say("move", [place, now])


func help(id: int) -> void:
	Party.send("help", [], id)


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


## A buff or shield that friends near the hero get a part of.
func boon(id: String, level: int, area: Rect2) -> void:
	_say("boon", [id, level, area])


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
			# "skycut:slash" is one of the looks of Skycut.
			var skill: Dictionary = DB.skills.get(str(m[1]).get_slice(":", 0), {})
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


# --- Every frame ---------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if world._travelling:
		return
	_send_move(delta)
	if world.boss_is_back() != _was_due:
		_was_due = not _was_due
		_announce(0)
	if not mine:
		_quiet += delta
		var turn: int = here.filter(func(id: int) -> bool: return id != owner_id and id < Party.me).size()
		if _quiet >= SILENCE + turn * TURN:
			_take_over()
		return
	_snap -= delta
	if _snap <= 0.0:
		_snap = SNAPS
		if not here.is_empty():
			_send_snap()
