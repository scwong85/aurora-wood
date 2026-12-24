class_name CutIn
extends Control
## The band that sweeps across the screen for the strongest skill of a fourth job: the hero's face and the skill's name.
## The fight goes on behind it, so it stays in the upper third and is gone within a second and a bit.

const TALL: float = 132.0
const SLANT: float = 46.0
const IN: float = 0.16
const STAY: float = 0.75
const OUT: float = 0.2

var _skill: Dictionary = {}
var _clock: float = 0.0
var _doll: PaperDoll = PaperDoll.new()


static func create(skill: Dictionary) -> CutIn:
	var made: CutIn = CutIn.new()
	made._skill = skill
	return made


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	offset_top = 96.0
	offset_bottom = 96.0 + TALL
	z_index = 5
	if Fx.full():
		_doll.scale = Vector2(4.6, 4.6)
		add_child(_doll)
		_doll.dress_hero(Game.hero)
		_doll.play("cast")
		_doll.face.express("fierce", 3.0)
	var title: Label = UiTheme.label(str(_skill["name"]), 44, Color("fffbe8"), true)
	title.name = "Title"
	add_child(title)
	_move()


func _process(delta: float) -> void:
	_clock += delta / maxf(Engine.time_scale, 0.05)
	if _clock > IN + STAY + OUT:
		queue_free()
		return
	_move()
	queue_redraw()


## 0 outside the screen, 1 in place.
func _shown() -> float:
	var share: float = minf(_clock / IN, (IN + STAY + OUT - _clock) / OUT)
	return 1.0 - pow(1.0 - clampf(share, 0.0, 1.0), 3.0)


func _move() -> void:
	var drift: float = _clock * 26.0
	_doll.position = Vector2(lerpf(-160.0, 210.0, _shown()) + drift, TALL * 0.5 + 212.0)
	var title: Label = get_node("Title")
	title.position = Vector2(lerpf(size.x, size.x * 0.5 - title.size.x * 0.36, _shown()) - drift, TALL * 0.5 - title.size.y * 0.5)


func _draw() -> void:
	var shown: float = _shown()
	var tint: Color = Color(str(_skill["tint"]))
	var half: float = TALL * 0.5 * shown
	for band: Array in [[1.0, Color("fff6d8"), 0.95], [0.93, tint.darkened(0.55), 0.92], [0.66, tint.darkened(0.3), 0.85]]:
		var tall: float = half * float(band[0])
		var middle: float = TALL * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(0, middle - tall + SLANT * 0.3), Vector2(size.x, middle - tall), Vector2(size.x, middle + tall - SLANT * 0.3), Vector2(0, middle + tall)]),
			Color(band[1] as Color, float(band[2]) * shown))
	for i: int in 14:
		var y: float = TALL * 0.5 + (fposmod(i * 0.618, 1.0) - 0.5) * half * 1.6
		var x: float = fposmod(i * 197.0 + _clock * (1500.0 + 260.0 * (i % 4)), size.x + 300.0) - 300.0
		draw_line(Vector2(x, y), Vector2(x + 120.0 + 40.0 * (i % 3), y - 2.0), Color(1, 1, 1, 0.35 * shown), 2.0 + i % 2)
