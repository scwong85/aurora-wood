class_name HeroMark
extends Node2D
## A task a boss gives a party, drawn as a ring around heroes: "share" a blow by standing together, or stand "apart".
## "burst" hits everybody at once. Each game works out what its own hero gets.

const NEAR: float = 100.0
## What they cost, as a share of the hero's own health, so that armour and level do not make them harmless.
const SHARE: float = 0.8  # split between everybody in the ring
const APART: float = 0.35
const BURST: float = 0.3

var kind: String = "share"
var ids: PackedInt32Array = []
var seconds: float = 3.0
var _time: float = 0.0


func _ready() -> void:
	z_index = 5


## This game's hero or a friend, if they are here and stand.
static func hero(id: int) -> Node2D:
	if id == Party.me:
		return Game.player if not Game.player.dead else null
	var friend: Ally = Game.world.shared.ally(id) if Game.world.shared != null else null
	return friend if friend != null and not friend.dead else null


static func standing() -> Array[int]:
	var found: Array[int] = []
	for id: int in Party.members:
		if hero(id) != null:
			found.append(id)
	return found


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if Array(ids).all(func(id: int) -> bool: return hero(id) == null):
		queue_free()
	elif _time >= seconds:
		_strike()
		queue_free()


func _strike() -> void:
	var player: Player = Game.player
	Game.world.shake(6.0)
	Sound.play("root")
	for id: int in ids:
		if hero(id) != null and kind != "burst":
			Game.world.vfx("impact", hero(id).center(), _tint(), 1, 1.4)
	if player.dead:
		return
	match kind:
		"burst":
			if Party.me in ids:
				player.party_blow(BURST, player.global_position.x)
		"share":
			var target: Node2D = hero(ids[0])
			var close: int = standing().filter(func(id: int) -> bool: return hero(id).center().distance_to(target.center()) <= NEAR).size()
			if player.center().distance_to(target.center()) <= NEAR:
				player.party_blow(SHARE / maxi(1, close), target.global_position.x)
		"apart":
			for id: int in ids:
				if id != Party.me and hero(id) != null and hero(id).center().distance_to(player.center()) <= NEAR:
					player.party_blow(APART, hero(id).global_position.x)
					return


func _tint() -> Color:
	return Color("7ee0a0") if kind == "share" else Color("ff9a5c")


func _draw() -> void:
	if kind == "burst":
		return
	var share: float = clampf(_time / seconds, 0.0, 1.0)
	for id: int in ids:
		var target: Node2D = hero(id)
		if target == null:
			continue
		var spot: Vector2 = target.center()
		draw_circle(spot, NEAR, Color(_tint(), 0.12))
		draw_arc(spot, NEAR, 0.0, TAU, 48, Color("3a2a22", 0.7), 5.0, true)
		draw_arc(spot, NEAR, 0.0, TAU, 48, _tint(), 3.0, true)
		draw_arc(spot, NEAR * (1.0 - share), 0.0, TAU, 40, Color(_tint(), 0.8), 2.0, true)
		# Arrows say which way to go: in for a shared blow, out to stand apart.
		for i: int in 4:
			var way: Vector2 = Vector2.from_angle(TAU * i / 4.0 + PI / 4.0)
			var tip: Vector2 = spot + way * (NEAR - 26.0 if kind == "share" else NEAR + 4.0)
			var back: Vector2 = way * (18.0 if kind == "share" else -18.0)
			var wide: Vector2 = way.orthogonal() * 11.0
			draw_colored_polygon([tip, tip + back + wide, tip + back - wide], _tint())
