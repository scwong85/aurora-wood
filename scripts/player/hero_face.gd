class_name HeroFace
extends RefCounted
## Picks the face a paper doll wears: what the pose asks for, short reactions, a lasting mood, and blinks.
## The strongest wish wins. Art and frame positions come from art/render_scripts/hero_face.py.

const PATH: String = "res://assets/sprites/hero/face.json"
## Weak to strong. "half", "tired" and most uses of "shut" are only seen while blinking.
const RANK: Dictionary = {
	"calm": 0, "happy": 1, "worried": 2, "shut": 3, "fierce": 3, "shout": 4, "hurt": 5, "out": 6,
}
## Faces with open eyes that blink: the picture while the lids move, and the one with eyes closed.
const BLINKS: Dictionary = {"calm": ["half", "shut"], "worried": ["tired", "tired"]}
const BLINK_TIME: float = 0.15
const LID_TIME: float = 0.035
const DOUBLE_GAP: float = 0.1

static var _art: Dictionary = {}

## Worn whenever nothing stronger is going on.
var mood: String = "calm"
## The picture shown right now.
var shown: String = "calm"
## Worn whatever the pose asks for, during a gesture.
var worn: String = ""
var _wishes: Dictionary = {}
var _next_blink: float = 0.0
var _blink: float = 0.0
var _double: bool = false
## Own dice: every doll blinks at its own time, and combat rolls stay repeatable.
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	if _art.is_empty():
		_art = DB.read_json(PATH)
	_dice.randomize()
	_next_blink = _dice.randf_range(0.5, 5.0)


## Wears expression `id` for `seconds`, unless something stronger is showing.
func express(id: String, seconds: float) -> void:
	assert(RANK.has(id), "Unknown expression " + id)
	_wishes[id] = maxf(float(_wishes.get(id, 0.0)), seconds)


func is_blinking() -> bool:
	return _blink > 0.0


func advance(delta: float) -> void:
	for id: String in _wishes.keys():
		_wishes[id] = float(_wishes[id]) - delta
		if float(_wishes[id]) <= 0.0:
			_wishes.erase(id)
	if _blink > 0.0:
		_blink -= delta
		if _blink <= 0.0:
			_double = not _double and _dice.randf() < 0.2
			_next_blink = DOUBLE_GAP if _double else _dice.randf_range(2.0, 6.0)
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = BLINK_TIME


## The strongest of the pose's own face, the reactions and the mood.
func wanted(frame: int) -> String:
	if worn != "":
		return worn
	var best: String = str(_art["poses"][frame])
	for id: String in _wishes.keys() + [mood]:
		if int(RANK[id]) > int(RANK[best]):
			best = id
	return best


## Puts the right picture on `sprite`, or hides it when the pose shows the back of the head.
func draw(sprite: Sprite2D, frame: int, size: float) -> void:
	var spot: Variant = _art["spots"][frame]
	sprite.visible = spot != null
	if spot == null:
		return
	shown = wanted(frame)
	if _blink > 0.0 and BLINKS.has(shown):
		var moving: bool = _blink > BLINK_TIME - LID_TIME or _blink < LID_TIME
		shown = BLINKS[shown][0 if moving else 1]
	var columns: int = int(_art["columns"])
	var blocks: int = int(_art["blocks"])
	var names: Array = _art["names"]
	sprite.hframes = columns
	sprite.vframes = blocks * names.size()
	sprite.frame = (names.find(shown) * blocks + floori(frame / float(columns))) * columns + frame % columns
	sprite.offset = Vector2(float(spot[0]), float(spot[1]))
	sprite.scale = Vector2(size, size)
