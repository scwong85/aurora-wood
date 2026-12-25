class_name PaperDoll
extends Node2D
## Layered chibi sprite. Every layer is an 8x12 sheet rendered from the same rig and
## camera, so any combination of equipment lines up frame by frame.

const SCALE: float = 0.625
## Back to front. Shield and cape sit behind the body.
const LAYERS: Array[String] = [
	"cape", "shield", "body", "bottom", "shoes", "top", "gloves", "face", "hair", "hat", "weapon",
]
const ANIMS: Dictionary = {
	"idle": {"frames": [0, 1, 2, 1], "fps": 2.8, "loop": true},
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
	# Gestures. `beats` says at what share of the gesture each frame ends: a held wind-up, then a fast hit.
	"smash": {"frames": [32, 33, 34, 35, 36], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"spin": {"frames": [37, 38, 39, 40, 38, 39, 40, 41], "fps": 9.0, "loop": false, "beats": [0.2, 0.36, 0.46, 0.56, 0.66, 0.76, 0.88, 1.0]},
	"rise": {"frames": [42, 43, 44, 45, 46], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"draw": {"frames": [47, 48, 49, 50, 51], "fps": 9.0, "loop": false, "beats": [0.2, 0.4, 0.55, 0.86, 1.0]},
	"flurry": {"frames": [52, 53, 54, 55, 56], "fps": 9.0, "loop": false, "beats": [0.16, 0.36, 0.5, 0.7, 1.0]},
	"dive": {"frames": [57, 58, 59, 60, 61], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"pound": {"frames": [62, 63, 64, 65, 66], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"raise": {"frames": [67, 68, 69, 70, 71], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"blast": {"frames": [72, 73, 74, 75, 76], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"rapid": {"frames": [77, 78, 79, 80, 81], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"kneel": {"frames": [82, 83, 84, 85, 86], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"cross": {"frames": [87, 88, 89, 90, 91], "fps": 9.0, "loop": false, "beats": [0.24, 0.4, 0.56, 0.8, 1.0]},
	"back": {"frames": [92, 93, 94, 95], "fps": 9.0, "loop": false, "beats": [0.36, 0.5, 0.74, 1.0]},
	# For friends: held until the hero does something else. `mark` floats above the head, `face` is worn.
	"wave": {"frames": [24, 69, 24, 69], "fps": 4.0, "loop": true, "gesture": "Wave", "face": "happy"},
	"cheer": {"frames": [8, 70, 70, 7], "fps": 5.0, "loop": true, "gesture": "Cheer", "face": "happy", "mark": "star"},
	"dance": {"frames": [38, 37, 40, 39, 38, 67, 69, 67], "fps": 5.0, "loop": true, "gesture": "Dance", "face": "happy", "mark": "note"},
	"bow": {"frames": [0, 85, 85, 85, 85, 0, 0, 0], "fps": 4.0, "loop": true, "gesture": "Bow", "face": "shut"},
	"sit": {"frames": [8], "fps": 0.5, "loop": true, "gesture": "Sit", "face": "happy"},
	"nap": {"frames": [31], "fps": 0.5, "loop": true, "gesture": "Nap", "face": "shut", "mark": "sleep"},
	"laugh": {"frames": [18, 14], "fps": 6.0, "loop": true, "gesture": "Laugh", "face": "happy", "mark": "laugh"},
	"love": {"frames": [67, 68, 68, 67], "fps": 3.0, "loop": true, "gesture": "Love", "face": "happy", "mark": "heart"},
}
## Extra body motion on top of the frames: [share, x, y, degrees, width, height].
const MOTION: Dictionary = {
	"wave": [[0.0, 0, 0, -3, 1, 1], [0.5, 0, 0, 4, 1, 1], [1.0, 0, 0, -3, 1, 1]],
	"cheer": [[0.0, 0, 2, 0, 1.06, 0.92], [0.3, 0, -16, 0, 0.95, 1.06], [0.7, 0, -14, 0, 0.97, 1.03], [1.0, 0, 2, 0, 1.06, 0.92]],
	"dance": [[0.0, -8, 0, -6, 1, 1], [0.25, 0, -8, 0, 0.97, 1.04], [0.5, 8, 0, 6, 1.04, 0.96], [0.75, 0, -8, 0, 0.97, 1.04], [1.0, -8, 0, -6, 1, 1]],
	"bow": [[0.0, 0, 0, 0, 1, 1], [0.2, 4, 2, 28, 1, 0.97], [0.55, 4, 2, 28, 1, 0.97], [0.75, 0, 0, 0, 1, 1], [1.0, 0, 0, 0, 1, 1]],
	"sit": [[0.0, 0, 3, 0, 1.04, 0.94], [0.5, 0, 3, 0, 1.03, 0.96], [1.0, 0, 3, 0, 1.04, 0.94]],
	"nap": [[0.0, 0, 0, 0, 1, 1], [0.5, 0, 0, 0, 1.01, 1.06], [1.0, 0, 0, 0, 1, 1]],
	"laugh": [[0.0, 0, 0, -5, 1, 1], [0.5, 0, -3, -8, 0.98, 1.03], [1.0, 0, 0, -5, 1, 1]],
	"love": [[0.0, 0, 0, -3, 1, 1], [0.5, 0, -3, 3, 0.99, 1.02], [1.0, 0, 0, -3, 1, 1]],
	"swing": [[0.0, 0, 0, 0, 1, 1], [0.35, -3, 0, -6, 0.97, 1.03], [0.5, 5, 0, 7, 1.05, 0.96], [1.0, 0, 0, 0, 1, 1]],
	"stab": [[0.0, 0, 0, 0, 1, 1], [0.35, -5, 0, -3, 0.96, 1.02], [0.5, 9, 0, 4, 1.08, 0.95], [1.0, 0, 0, 0, 1, 1]],
	"back": [[0.0, 0, 0, 0, 1, 1], [0.35, -3, 1, 4, 0.98, 1.0], [0.5, 7, 0, -5, 1.05, 0.97], [1.0, 0, 0, 0, 1, 1]],
	"smash": [[0.0, 0, 0, 0, 1, 1], [0.36, -6, -9, -14, 0.94, 1.08], [0.44, 7, 2, 12, 1.1, 0.88], [0.8, 5, 1, 8, 1.03, 0.96], [1.0, 0, 0, 0, 1, 1]],
	"spin": [[0.0, 0, 0, 0, 1, 1], [0.2, 0, 2, 0, 1.06, 0.94], [0.45, 0, -7, 4, 0.98, 1.03], [0.7, 0, -7, -4, 0.98, 1.03], [1.0, 0, 0, 0, 1, 1]],
	"rise": [[0.0, 0, 0, 0, 1, 1], [0.38, -4, 4, 10, 1.08, 0.88], [0.52, 4, -14, -8, 0.93, 1.1], [0.75, 3, -10, -6, 0.97, 1.05], [1.0, 0, 0, 0, 1, 1]],
	"draw": [[0.0, 0, 0, 0, 1, 1], [0.38, -9, 3, 3, 1.04, 0.93], [0.44, 16, 0, 5, 1.14, 0.94], [0.85, 12, 0, 3, 1.02, 0.98], [1.0, 0, 0, 0, 1, 1]],
	"flurry": [[0.0, 0, 0, 0, 1, 1], [0.16, -4, 0, -3, 0.97, 1], [0.3, 7, 0, 3, 1.06, 0.97], [0.42, 0, 0, 0, 1, 1], [0.55, 10, 0, 4, 1.07, 0.96], [1.0, 0, 0, 0, 1, 1]],
	"dive": [[0.0, 0, 0, 0, 1, 1], [0.38, -2, -14, -12, 0.95, 1.06], [0.5, 4, 2, 12, 1.1, 0.9], [1.0, 0, 0, 0, 1, 1]],
	"pound": [[0.0, 0, 0, 0, 1, 1], [0.38, 0, -16, -6, 0.92, 1.1], [0.44, 2, 3, 4, 1.16, 0.84], [0.7, 2, 1, 2, 1.04, 0.95], [1.0, 0, 0, 0, 1, 1]],
	"raise": [[0.0, 0, 0, 0, 1, 1], [0.24, 0, 3, 0, 1.06, 0.92], [0.46, 0, -7, 0, 0.94, 1.08], [0.8, 0, -4, 0, 0.98, 1.03], [1.0, 0, 0, 0, 1, 1]],
	"blast": [[0.0, 0, 0, 0, 1, 1], [0.38, -7, 1, -5, 1.03, 0.96], [0.46, 8, 0, 6, 1.1, 0.94], [0.7, -3, 0, -3, 0.98, 1.01], [1.0, 0, 0, 0, 1, 1]],
	"rapid": [[0.0, 0, 0, 0, 1, 1], [0.3, 2, 0, 1, 1, 1], [0.42, -4, 0, -3, 1, 1], [0.6, 2, 0, 1, 1, 1], [0.72, -5, 0, -4, 1, 1], [1.0, 0, 0, 0, 1, 1]],
	"kneel": [[0.0, 0, 0, 0, 1, 1], [0.38, 0, 0, 0, 1, 1], [0.46, -11, 0, -7, 1, 1], [1.0, 0, 0, 0, 1, 1]],
	"cross": [[0.0, 0, 0, 0, 1, 1], [0.38, -6, 3, 3, 1.05, 0.92], [0.46, 13, 0, 6, 1.16, 0.92], [1.0, 0, 0, 0, 1, 1]],
}
const SKINS: Array[Color] = [Color("ffe0c2"), Color("f5c79a"), Color("c98f64"), Color("8a5a3f")]
const HAIR_COLORS: Array[Color] = [
	Color("6b3f2a"), Color("2f2b3d"), Color("e8b04a"), Color("d9603f"), Color("5f8fd9"), Color("e9e4f2"),
	Color("f28fb8"), Color("4fc4b0"), Color("9a6fd9"), Color("6fae5a"), Color("a8324a"), Color("7fe6d0"),
]
const HAIR_STYLES: int = 8
## The last colour shimmers through AURORA. Heroes earn it on the Moonbell Crossing.
const AURORA_FLAG: String = "aurora_hair"
const AURORA: Array[Color] = [Color("6ff0c0"), Color("6fc8ff"), Color("b79bff"), Color("ff9fdc"), Color("b79bff"), Color("6fc8ff")]
## These stand up too high for a hat and have a flat version for under it.
const TALL_HAIR: Array[int] = [6, 7]

var anim: String = "idle"
var speed: float = 1.0
var playing: bool = true
## Above zero the legs walk while the arms do something else. Set every frame by the player.
var stride: float = 0.0
## Expressions and blinking. Use `face.express("hurt", 0.5)`.
var face: HeroFace = HeroFace.new()
var _time: float = 0.0
var _worn: String = ""
var _weapon: Dictionary = {}
var _held: String = ""
var _stance: String = ""
var _around: Node2D = Node2D.new()  # what a stance looks like, behind the hero
var _steps: float = 0.0
var _shimmers: bool = false
var _shimmer: float = 0.0
var _sprites: Dictionary = {}
var _rig: Node2D = Node2D.new()
var _aura: GearSparks = GearSparks.new()
var _sparks: GearSparks = GearSparks.new()
var _marks: GestureMarks = GestureMarks.new()


func _init() -> void:
	add_child(_around)
	add_child(_aura)
	add_child(_rig)
	for layer: String in LAYERS:
		var sprite: GearSprite = GearSprite.new()
		sprite.show_sheet("", Color.WHITE)
		_rig.add_child(sprite)
		_sprites[layer] = sprite
	_sprites["weapon"].add_child(_sparks)
	add_child(_marks)


## look = {skin, hair, hair_color}; gear = {slot: item id}; costume = {part: costume id}, worn over the gear.
func dress(look: Dictionary, gear: Dictionary, costume: Dictionary = {}) -> void:
	# Picking up loot asks for this too, and loading the big sheets again would freeze the game for a moment.
	var worn: String = JSON.stringify([look, gear, costume])
	if worn == _worn:
		return
	_worn = worn
	var old: Array = _sprites.values().map(func(sprite: GearSprite) -> Texture2D: return sprite.texture)
	var shown: Dictionary = Costumes.dressed(gear, costume)
	for layer: String in LAYERS:
		_set_layer(layer, "", Color.WHITE)
	_set_layer("body", "body", SKINS[clampi(int(look.get("skin", 0)), 0, SKINS.size() - 1)])
	_set_layer("face", "face", Color.WHITE)
	var hair_color: Color = HAIR_COLORS[clampi(int(look.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)]
	var hair: int = clampi(int(look.get("hair", 0)), 0, HAIR_STYLES - 1)
	_set_layer("hair", Costumes.hair_under(hair, shown, costume), hair_color)
	_shimmers = hair_color == HAIR_COLORS[-1]
	if not shown.has("top"):
		_set_layer("top", "top_shirt", Color("cfc8ba"))
	if not shown.has("bottom"):
		_set_layer("bottom", "bottom", Color("8d8577"))
	for layer: String in shown:
		if layer in LAYERS:
			_sprites[layer].wear(shown[layer])
	_weapon = shown.get("weapon", {})
	_arm()
	_aura.setup(_sprites["top"].gem, GearSparks.OUTFIT.map(func(slot: String) -> int: return _sprites[slot].tier).min())
	old.clear()  # held until now so that sheets still in use stay in memory
	_show_frame()


## Draws the weapon as `look` instead, for a job whose weapon changes shape in its hands. "" shows the real one.
func hold(look: String) -> void:
	if look != _held:
		_held = look
		_arm()
		_show_frame()


## Keeps the looping `aura` of an entry in data/effects/ behind the hero, for as long as a stance lasts. "" shows none.
func surround(look: String, size: float = 1.0) -> void:
	if look == _stance:
		return
	_stance = look
	for layer: Fx in _around.get_children():
		layer.ending = true
	for data: Dictionary in (DB.effects.get(look, {}) as Dictionary).get("aura", []):
		var layer: Fx = Fx.new()
		layer.setup(data.merged({"loop": true}), Color.WHITE)
		layer.position = Vector2(float(data.get("x", 0)), float(data.get("y", 0)))
		layer.scale = Vector2.ONE * size
		_around.add_child(layer)


func _arm() -> void:
	var weapon: GearSprite = _sprites["weapon"]
	if _weapon.is_empty():
		weapon.show_sheet("", Color.WHITE)
	else:
		weapon.wear(_weapon if _held == "" else _weapon.merged({"look": _held, "painted": true}, true))
	_sparks.setup(weapon.gem, weapon.tier, weapon.reach)


func dress_hero(hero: CharacterData) -> void:
	var gear: Dictionary = {}
	for slot: String in hero.equipment:
		gear[slot] = hero.equipment[slot]["id"]
	dress(hero.look, gear, hero.costume)


func _set_layer(layer: String, look: String, tint: Color) -> void:
	_sprites[layer].show_sheet(look, tint)


func play(id: String, restart: bool = false, rate: float = 1.0) -> void:
	speed = rate
	if id == anim and not restart:
		return
	anim = id
	_time = 0.0
	var climbing: bool = id == "climb"
	var hands_free: bool = climbing or is_gesture(id)
	_sprites["weapon"].stowed = hands_free
	_sprites["shield"].stowed = hands_free
	_marks.show_kind(str(ANIMS[id].get("mark", "")))
	face.worn = str(ANIMS[id].get("face", ""))
	_sprites["cape"].z_index = 1 if climbing else 0
	for layer: String in ["hair", "hat"]:
		_sprites[layer].z_index = 1 if climbing else 0
	_show_frame()


static func is_gesture(id: String) -> bool:
	return ANIMS[id].has("gesture")


static func gestures() -> Array:
	return ANIMS.keys().filter(is_gesture)


func length(id: String) -> float:
	return (ANIMS[id]["frames"] as Array).size() / float(ANIMS[id]["fps"])


## True once an animation that plays only once has ended.
func done() -> bool:
	return _time >= length(anim)


func set_flash(amount: float) -> void:
	modulate = Color(1.0 + amount, 1.0 + amount, 1.0 + amount, modulate.a)


func _process(delta: float) -> void:
	face.advance(delta)
	if playing:
		_time += delta * speed
	_steps += delta * stride
	if _shimmers:
		_shimmer = fmod(_shimmer + delta * 0.7, AURORA.size())
		var from: int = floori(_shimmer)
		_sprites["hair"].modulate = AURORA[from].lerp(AURORA[(from + 1) % AURORA.size()], _shimmer - from)
	_show_frame()


func _show_frame() -> void:
	var def: Dictionary = ANIMS[anim]
	var frames: Array = def["frames"]
	var index: int = floori(_time * float(def["fps"]))
	var share: float = clampf(_time / length(anim), 0.0, 1.0)
	if def.has("beats"):
		index = 0
		while index < frames.size() - 1 and share >= float(def["beats"][index]):
			index += 1
	index = index % frames.size() if def["loop"] else mini(index, frames.size() - 1)
	var legs: int = 3 + floori(_steps * 8.0) % 4 if stride > 0.0 else int(frames[index])
	_move_rig(fmod(_time / length(anim), 1.0) if is_gesture(anim) else share)
	for layer: String in _sprites:
		if layer != "face":
			_sprites[layer].show_frame(legs if layer in ["shoes", "bottom"] else int(frames[index]))
	face.draw(_sprites["face"], int(frames[index]), SCALE)


func _move_rig(share: float) -> void:
	var keys: Array = MOTION.get(anim, [])
	var now: Array = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0]
	for i: int in keys.size() - 1:
		var from: Array = keys[i]
		var to: Array = keys[i + 1]
		if share >= float(from[0]) and share <= float(to[0]):
			var weight: float = smoothstep(float(from[0]), float(to[0]), share)
			for part: int in range(1, 6):
				now[part] = lerpf(float(from[part]), float(to[part]), weight)
	if anim == "idle":  # a soft breath in time with the frames
		var breath: float = sin(_time * float(ANIMS["idle"]["fps"]) * TAU / 4.0 + TAU / 8.0)
		now[4] -= breath * 0.006
		now[5] += breath * 0.009
	_rig.position = Vector2(now[1], now[2])
	_rig.rotation = deg_to_rad(now[3])
	_rig.scale = Vector2(now[4], now[5])


## A flat-coloured copy of the current pose, for after-images.
func ghost(color: Color) -> Node2D:
	var copy: Node2D = Node2D.new()
	copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for layer: String in LAYERS:
		var from: GearSprite = _sprites[layer]
		if from.visible and layer != "face":
			var sprite: Sprite2D = Sprite2D.new()
			sprite.texture = from.texture
			sprite.hframes = from.hframes
			sprite.vframes = from.vframes
			sprite.frame = from.frame
			sprite.centered = from.centered
			sprite.offset = from.offset
			sprite.material = from.material.duplicate() if from.material != null else null
			sprite.transform = _rig.transform * from.transform
			sprite.modulate = from.modulate.lerp(color, 0.75)
			copy.add_child(sprite)
	copy.scale = scale
	copy.modulate = Color(color, 0.55)
	return copy
