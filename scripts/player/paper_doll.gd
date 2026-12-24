class_name PaperDoll
extends Node2D
## Layered chibi sprite. Every layer is an 8x4 sheet rendered from the same rig and
## camera, so any combination of equipment lines up frame by frame.

const DIR: String = "res://assets/sprites/hero/"
const SCALE: float = 0.625
## Back to front. Shield and cape sit behind the body.
const LAYERS: Array[String] = [
	"cape", "shield", "body", "bottom", "shoes", "top", "gloves", "face", "hair", "hat", "weapon",
]
const ANIMS: Dictionary = {
	"idle": {"frames": [0, 1, 2, 1], "fps": 4.0, "loop": true},
	"walk": {"frames": [3, 4, 5, 6], "fps": 8.0, "loop": true},
	"jump": {"frames": [7], "fps": 1.0, "loop": true},
	"crouch": {"frames": [8], "fps": 1.0, "loop": true},
	"climb": {"frames": [9, 10], "fps": 5.0, "loop": true},
	"swing": {"frames": [11, 12, 13, 14], "fps": 10.0, "loop": false},
	"stab": {"frames": [15, 16, 17, 18], "fps": 11.0, "loop": false},
	"shoot": {"frames": [19, 20, 21, 22], "fps": 10.0, "loop": false},
	"cast": {"frames": [23, 24, 25, 26], "fps": 9.0, "loop": false},
	"hit": {"frames": [27], "fps": 1.0, "loop": true},
	"death": {"frames": [28, 29, 30, 31], "fps": 6.0, "loop": false},
}
const SKINS: Array[Color] = [Color("ffe0c2"), Color("f5c79a"), Color("c98f64"), Color("8a5a3f")]
const HAIR_COLORS: Array[Color] = [
	Color("6b3f2a"), Color("2f2b3d"), Color("e8b04a"), Color("d9603f"), Color("5f8fd9"), Color("e9e4f2"),
]
const HAIR_STYLES: int = 4

var anim: String = "idle"
var speed: float = 1.0
var playing: bool = true
var _time: float = 0.0
var _sprites: Dictionary = {}


func _init() -> void:
	for layer: String in LAYERS:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.hframes = 8
		sprite.vframes = 4
		sprite.scale = Vector2(SCALE, SCALE)
		# Feet sit 10 px above the bottom edge of the 128 px frame.
		sprite.position.y = -54.0 * SCALE
		sprite.visible = false
		add_child(sprite)
		_sprites[layer] = sprite


## look = {skin, hair, hair_color}; gear = {slot: item id}.
func dress(look: Dictionary, gear: Dictionary) -> void:
	for layer: String in LAYERS:
		_set_layer(layer, "", Color.WHITE)
	_set_layer("body", "body", SKINS[clampi(int(look.get("skin", 0)), 0, SKINS.size() - 1)])
	_set_layer("face", "face", Color.WHITE)
	var hair_color: Color = HAIR_COLORS[clampi(int(look.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)]
	_set_layer("hair", "hair_%d" % clampi(int(look.get("hair", 0)), 0, HAIR_STYLES - 1), hair_color)
	_set_layer("top", "top_shirt", Color("cfc8ba"))
	_set_layer("bottom", "bottom", Color("8d8577"))
	for slot: String in gear:
		if slot in LAYERS:
			var def: Dictionary = DB.item(str(gear[slot]))
			if def.has("look"):
				_set_layer(slot, str(def["look"]), Color(str(def.get("tint", "ffffff"))))


func dress_hero(hero: CharacterData) -> void:
	var gear: Dictionary = {}
	for slot: String in hero.equipment:
		gear[slot] = hero.equipment[slot]["id"]
	dress(hero.look, gear)


func _set_layer(layer: String, look: String, tint: Color) -> void:
	var sprite: Sprite2D = _sprites[layer]
	var path: String = DIR + look + ".png"
	sprite.visible = look != "" and ResourceLoader.exists(path)
	if sprite.visible:
		sprite.texture = load(path)
		sprite.modulate = tint


func play(id: String, restart: bool = false, rate: float = 1.0) -> void:
	speed = rate
	if id == anim and not restart:
		return
	anim = id
	_time = 0.0
	var climbing: bool = id == "climb"
	_sprites["weapon"].self_modulate.a = 0.0 if climbing else 1.0
	_sprites["shield"].self_modulate.a = 0.0 if climbing else 1.0
	_sprites["cape"].z_index = 1 if climbing else 0
	for layer: String in ["hair", "hat"]:
		_sprites[layer].z_index = 1 if climbing else 0
	_show_frame()


func length(id: String) -> float:
	return (ANIMS[id]["frames"] as Array).size() / float(ANIMS[id]["fps"])


func set_flash(amount: float) -> void:
	modulate = Color(1.0 + amount, 1.0 + amount, 1.0 + amount, modulate.a)


func _process(delta: float) -> void:
	if playing:
		_time += delta * speed
	_show_frame()


func _show_frame() -> void:
	var def: Dictionary = ANIMS[anim]
	var frames: Array = def["frames"]
	var index: int = floori(_time * float(def["fps"]))
	index = index % frames.size() if def["loop"] else mini(index, frames.size() - 1)
	for layer: String in _sprites:
		_sprites[layer].frame = frames[index]
