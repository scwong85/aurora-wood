class_name Drop
extends Node2D
## Loot on the ground. An empty item_id means coins.

const LIFETIME: float = 60.0
const FLIGHT: float = 0.55

var item_id: String = ""
var qty: int = 1
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _taken: bool = false
var _warned: float = 0.0
var _sprite: Sprite2D = Sprite2D.new()


func launch(from: Vector2, to: Vector2) -> void:
	_from = from
	_to = to
	position = from


func _ready() -> void:
	var def: Dictionary = DB.item(item_id)
	_sprite.texture = load("res://assets/ui/icons/%s.png" % ("coin" if item_id == "" else str(def["icon"])))
	_sprite.modulate = Color.WHITE if item_id == "" else Color(str(def.get("tint", "ffffff")))
	GearSprite.paint_icon(_sprite, def)
	_sprite.scale = Vector2.ONE * 26.0 / _sprite.texture.get_width()
	_sprite.position.y = -12
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_time += delta
	_warned = maxf(0.0, _warned - delta)
	if _time < FLIGHT:
		var t: float = _time / FLIGHT
		position = _from.lerp(_to, t) - Vector2(0, sin(t * PI) * 46.0)
		_sprite.rotation = t * TAU
		return
	position = _to
	_sprite.rotation = 0.0
	_sprite.position.y = -13.0 + sin(_time * 3.0) * 2.0
	if _time > LIFETIME - 5.0:
		modulate.a = 0.5 + 0.5 * sin(_time * 12.0)
	if _time > LIFETIME:
		queue_free()
	elif Settings.get_value("auto_pickup") and Game.player != null and not Game.player.dead \
			and Game.player.hurt_rect().grow(6.0).has_point(position + Vector2(0, -8)):
		collect()


func is_ready_to_take() -> bool:
	return not _taken and _time >= FLIGHT


func collect() -> void:
	if _taken or _time < FLIGHT:
		return
	if item_id == "":
		Game.hero.coins += qty
		Game.world.number(position + Vector2(0, -24), "+%d coins" % qty, Color("ffd257"))
		Sound.play("coin")
	else:
		if Party.trade != null and Party.trade.sealing:
			return  # the bag must stay as it was agreed
		if not Game.hero.inventory.add_id(item_id, qty):
			if _warned <= 0.0:
				_warned = 4.0
				Game.toast("Your bag is full")
			return
		var text: String = DB.item_name(item_id) + ("" if qty == 1 else " x%d" % qty)
		Game.toast("Got " + text, ItemFactory.rarity_color(item_id))
		Sound.play("pickup")
		Events.quests_changed.emit()
	_taken = true
	Events.inventory_changed.emit()
	queue_free()
