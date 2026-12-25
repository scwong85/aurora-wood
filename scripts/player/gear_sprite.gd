class_name GearSprite
extends Sprite2D
## One paper-doll layer. Body, face, hair and clothes are full 96-frame sheets. Weapons, hats, capes and shields are
## rigid, so they use a few pictures that poses.json places on every frame. See art/render_scripts/gear.py.

const DIR: String = "res://assets/sprites/hero/"
const SHADER: Shader = preload("res://scripts/player/gear.gdshader")
const MASK: Texture2D = preload("res://assets/sprites/hero/gear_mask.png")
const FRAME: float = 160.0
## Glint and halo strength by art tier, 1 to 6.
const SHINE: Array[float] = [0.0, 0.0, 0.25, 0.45, 0.6, 0.75]
const GLOW: Array[float] = [0.0, 0.0, 0.0, 0.45, 0.75, 1.0]

static var _poses: Dictionary = {}
static var _icon_paint: Dictionary = {}

var tier: int = 0
var gem: Color = Color.WHITE
## Weapon length in picture pixels, for the sparks along it. 0 for everything else.
var reach: float = 0.0
var _piece: Dictionary = {}
var _joint: String = ""
var _paint: ShaderMaterial = null
var _lively: bool = false
var _shown: int = -1
## Put away for a moment, although it is worn.
var stowed: bool = false:
	set(on):
		stowed = on
		visible = _here and not on
var _here: bool = false


static func poses() -> Dictionary:
	if _poses.is_empty():
		_poses = DB.read_json(DIR + "poses.json")
	return _poses


## Shows a sheet with one flat tint, or nothing when `look` is "".
func show_sheet(look: String, color: Color) -> void:
	_piece = {}
	_shown = -1
	_joint = ""
	_paint = null
	tier = 0
	gem = Color.WHITE
	reach = 0.0
	material = null
	hframes = 8
	vframes = 12
	centered = true
	offset = Vector2.ZERO
	# Feet sit 26 px above the bottom edge of the 160 px frame, which leaves room for long weapons.
	transform = Transform2D(0.0, Vector2.ONE * PaperDoll.SCALE, 0.0, Vector2(0, -54.0 * PaperDoll.SCALE))
	_here = look != "" and ResourceLoader.exists(DIR + look + ".png")
	visible = _here and not stowed
	if _here:
		texture = load(DIR + look + ".png")
		modulate = color


func wear(def: Dictionary) -> void:
	var look: String = str(def["look"])
	show_sheet(look, Color.WHITE)
	if not _here:
		return
	tier = int(def.get("art_tier", 1))
	_paint = paint(def)
	gem = _paint.get_shader_parameter("gem")
	material = _paint
	_lively = false
	_piece = poses()["pieces"].get(look, {})
	if _piece.is_empty():
		_paint.set_shader_parameter("cells", Vector2(8, 12))
		return
	_joint = str(_piece.get("joint", "hand"))
	var cells: Array = _piece.get("cells", [1, 1])
	frame = 0
	hframes = int(cells[0])
	vframes = int(cells[1])
	centered = false
	offset = -Vector2(_piece["pivot"][0], _piece["pivot"][1])
	reach = float(_piece.get("tip", 0.0)) * float(poses()["detail"]["stills"])
	_paint.set_shader_parameter("cells", Vector2(hframes, vframes))
	if _joint in ["hand", "head"]:
		_paint.set_shader_parameter("mask", MASK)
		_paint.set_shader_parameter("pick", Vector3(0, 0, 1) if _joint == "head" else Vector3(0, 1, 0) if look.begins_with("claw") else Vector3(1, 0, 0))


func show_frame(index: int) -> void:
	if _paint != null and _lively != FxBase.full():
		_lively = not _lively
		_paint.set_shader_parameter("shine", SHINE[tier - 1] if _lively else 0.0)
		_paint.set_shader_parameter("glow", GLOW[tier - 1] if _lively and reach > 0.0 else 0.0)
	if _joint == "":
		frame = index
		return
	if index == _shown:
		return
	_shown = index
	var pose: Array = poses()[_joint][index]
	var basis: Transform2D
	if _joint == "hand":  # a flat picture, foreshortened as the hand turns
		var size: float = float(poses()["detail"]["stills"])
		basis = Transform2D(Vector2(pose[0], pose[1]) / size, Vector2(pose[2], pose[3]) / size, Vector2(pose[4], pose[5]))
	else:
		frame = int(pose[0])
		basis = Transform2D(deg_to_rad(float(pose[1])), Vector2(pose[2], pose[3]))
	_paint.set_shader_parameter("axis_x", basis.x)
	_paint.set_shader_parameter("axis_y", basis.y)
	_paint.set_shader_parameter("spot", basis.origin)
	_paint.set_shader_parameter("cell", Vector2(index % 8, floori(index / 8.0)))
	transform = Transform2D(0.0, Vector2.ONE * PaperDoll.SCALE, 0.0, Vector2(0, -54.0 * PaperDoll.SCALE)) * basis


static func paint(def: Dictionary) -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("painted", def.get("painted", false))
	made.set_shader_parameter("tint", Color(str(def.get("tint", "ffffff"))))
	made.set_shader_parameter("trim", Color(str(def.get("trim", "f2c14b"))))
	made.set_shader_parameter("gem", Color(str(def.get("gem", "5fd0ff"))))
	return made


## Colours an inventory picture the way the worn piece is coloured. Other items keep their plain tint.
static func paint_icon(node: CanvasItem, def: Dictionary) -> void:
	if not def.has("slot"):
		return
	var key: String = "%s %s %s" % [def.get("tint", ""), def.get("trim", ""), def.get("gem", "")]
	if not _icon_paint.has(key):
		_icon_paint[key] = paint(def)
	node.modulate = Color.WHITE
	node.material = _icon_paint[key]
