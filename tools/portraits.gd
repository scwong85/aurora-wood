extends SceneTree
## Makes the portraits of the play guide: each line at level 30, 60 and 90, in its own gear and with what belongs to it.
## tools/guide.sh portraits

const OUT: String = "res://docs/media/guide/"
const SIZE: Vector2i = Vector2i(1200, 460)
const LEVELS: Array[int] = [45, 75, 100]
const GROWTH: Array[float] = [0.8, 0.95, 1.1]
## skin, hair and hair colour; the background; how the third and the fourth job stand; and layers as in data/effects/,
## `behind` or in front of the hero.
const LINES: Dictionary = {
	"blade_sovereign": {"look": [0, 1, 0], "back": "5a6a8c", "pose": ["draw", "cross"], "layers": [
		{"shape": "orbit", "n": 5, "r": 52, "sq": 0.3, "len": 38, "y": -24, "c": "d4e0f2", "edge": "b9801c"}]},
	"wyrmlord": {"look": [1, 3, 4], "back": "2f6f9c", "pose": ["rise", "dive"], "layers": [
		{"shape": "twister", "y": 4, "n": 6, "w": 110, "h": 100, "thick": 9, "c": "dff4ff", "edge": "1f4a8a"}]},
	"titan": {"look": [2, 5, 1], "back": "8a5a34", "pose": ["smash", "pound"], "layers": [
		{"shape": "spikes", "kind": "rock", "n": 5, "w": 112, "h": 84, "y": 4, "c": "d9a86a", "edge": "4a2f1c", "core": "ffe0a8"}]},
	"sunheart": {"look": [0, 6, 3], "back": "9c3f28", "pose": ["cast", "raise"], "layers": [
		{"shape": "flames", "n": 9, "w": 112, "h": 92, "y": 4, "c": "ff9a3c", "edge": "a8281c", "core": "fffbd0"}]},
	"stormcrown": {"look": [0, 7, 5], "back": "3a5aa8", "pose": ["blast", "raise"], "layers": [
		{"shape": "spikes", "kind": "ice", "n": 5, "w": 112, "h": 70, "y": 4, "c": "a9dcff", "edge": "3a6a9a"},
		{"shape": "motes", "kind": "snow", "n": 10, "w": 150, "h": 130, "y": -40, "size": 8, "sink": true, "c": "e6f6ff"}]},
	"dawnkeeper": {"look": [1, 2, 2], "back": "a8803c", "pose": ["cast", "raise"], "layers": [
		{"shape": "sigil", "r": 58, "points": 8, "y": 2, "c": "ffe9a0", "edge": "b98a3c"},
		{"shape": "pillar", "w": 78, "h": 190, "y": 4, "c": "fff0b8"},
		{"shape": "halo", "r": 20, "y": -82, "w": 3, "c": "ffe07a", "edge": "a87a2c", "front": true}]},
	"wildheart": {"look": [2, 0, 9], "back": "3f7a48", "pose": ["shoot", "rapid"], "layers": [
		{"shape": "vines", "n": 5, "w": 112, "h": 96, "y": 4, "c": "7ac05a", "edge": "2f5a34"}]},
	"starpiercer": {"look": [0, 4, 10], "back": "6a6248", "pose": ["kneel", "shoot"], "layers": [
		{"shape": "reticle", "r": 50, "y": -34, "speed": 30, "c": "ffd86b", "edge": "8a5a1c"}]},
	"seraph": {"look": [0, 2, 7], "back": "3c4a88", "pose": ["back", "shoot"], "layers": []},
	"nightweaver": {"look": [1, 1, 8], "back": "3f2f70", "pose": ["cast", "back"], "layers": [
		{"shape": "moon", "r": 50, "y": -52, "c": "a98cff", "edge": "241c44", "core": "e6d9ff"},
		{"shape": "motes", "kind": "star", "n": 6, "w": 150, "h": 120, "y": -30, "size": 7, "c": "e6d9ff", "edge": "241c44"}]},
	"wraithdancer": {"look": [0, 6, 6], "back": "7a3f6a", "pose": ["cross", "spin"], "layers": [
		{"shape": "panes", "n": 6, "r": 48, "h": 88, "w": 18, "y": -30, "speed": 40, "c": "ffc0e0", "edge": "7a2a5a"},
		{"shape": "motes", "kind": "petal", "n": 8, "w": 150, "h": 120, "y": -30, "size": 7, "sink": true, "c": "ff9fd0", "front": true}]},
	"skyreaver": {"look": [1, 0, 11], "back": "2c7a78", "pose": ["back", "cross"], "layers": []},
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var db: Node = root.get_node("DB")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var all: Image = Image.create_empty(1200, 1000, false, Image.FORMAT_RGB8)
	var at: int = 0
	for line: String in LINES:
		var second: String = db.classes[db.classes[line]["from"]]["from"]
		var picture: Image = await _card([second, db.classes[line]["from"], line], LEVELS, LINES[line])
		_save(picture, second)
		# The fourth job of each line, together on one picture.
		var tile: Image = picture.get_region(Rect2i(800, 0, 400, SIZE.y))
		tile.resize(300, 345, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(tile, Rect2i(50, 0, 200, 345), Vector2i((at % 6) * 200, (at / 6) * 345))
		at += 1
	_save(all.get_region(Rect2i(0, 0, 1200, 690)), "classes", 1200)
	for job: String in ["vanguard", "spellweaver", "ranger", "shade"]:
		var plain: Dictionary = {"look": {"vanguard": [0, 1, 0], "spellweaver": [0, 6, 3], "ranger": [2, 0, 9], "shade": [1, 1, 8]}[job],
			"back": {"vanguard": "8c5a4a", "spellweaver": "5a4a9c", "ranger": "4a7a48", "shade": "46406a"}[job], "pose": ["idle"], "layers": []}
		var picture: Image = await _card([job], [25], plain)
		all.blit_rect(picture, Rect2i(400, 0, 300, SIZE.y), Vector2i(["vanguard", "spellweaver", "ranger", "shade"].find(job) * 300, 0))
	_save(all.get_region(Rect2i(0, 0, 1200, SIZE.y)), "first_jobs")
	quit()


func _card(jobs: Array, levels: Array, line: Dictionary) -> Image:
	var view: SubViewport = SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var tone: Color = Color(line["back"])
	var back: TextureRect = TextureRect.new()
	var fade: GradientTexture2D = GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([tone.darkened(0.55), tone])
	fade.fill_to = Vector2(0, 1)
	back.texture = fade
	back.size = SIZE
	view.add_child(back)
	var floor_line: ColorRect = ColorRect.new()
	floor_line.color = tone.darkened(0.4)
	floor_line.position = Vector2(0, 368)
	floor_line.size = Vector2(SIZE.x, 108)
	floor_line.z_index = 20
	view.add_child(floor_line)
	for i: int in jobs.size():
		_figure(view, jobs[i], levels[i], i, line, Vector2(200 + 400 * (i if jobs.size() > 1 else 1), 346) - Vector2(50 if jobs.size() == 1 else 0, 0))
	for i: int in 50:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	view.queue_free()
	return picture


func _figure(view: Node, job: String, level: int, rank: int, line: Dictionary, feet: Vector2) -> void:
	var db: Node = root.get_node("DB")
	var hero: RefCounted = load("res://scripts/stats/character_data.gd").create("Juniper", "relaxed",
		{"skin": line["look"][0], "hair": line["look"][1], "hair_color": line["look"][2]})
	load("res://scripts/stats/test_bench.gd").rebuild(hero, job, level, true, true)
	for group: Dictionary in db.sets.values():
		if rank == 2 and group.get("job", "") == db.classes[db.classes[job]["from"]]["from"]:
			for id: String in group["pieces"]:
				hero.equipment[db.item(id)["slot"]] = load("res://scripts/items/item_factory.gd").create(id)
	var stand: Node2D = Node2D.new()
	stand.position = feet
	stand.scale = Vector2.ONE * 2.7
	stand.z_index = 5
	view.add_child(stand)
	var doll: Node2D = load("res://scripts/player/paper_doll.gd").new()
	var front: Array = []
	for data: Dictionary in line["layers"]:
		var layer: Node2D = load("res://scripts/combat/fx.gd").new()
		layer.setup(data.merged({"loop": true}), Color.WHITE)
		layer.position = Vector2(0, float(data.get("y", 0)))
		layer.scale = Vector2.ONE * GROWTH[rank]
		if data.get("front", false):
			front.append(layer)
		else:
			stand.add_child(layer)
	stand.add_child(doll)
	for layer: Node2D in front:
		stand.add_child(layer)
	doll.dress_hero(hero)
	var pose: String = "idle" if rank == 0 else line["pose"][rank - 1]
	var style: String = str(db.classes[job].get("style", ""))
	if style == "wind":
		doll.surround(["stance:stoop", "stance:hover", "stance:both"][rank], 0.95)
		doll.hold(load("res://scripts/styles/wind_style.gd").blade_for(job, db.item(hero.equipment["weapon"]["id"]), rank > 0))
	elif style == "feather":
		var quiver: Node2D = load("res://scripts/player/quiver.gd").new()
		quiver.rank = rank + 2
		quiver.read(quiver.code_of([0, 1, 1][rank], 3, rank == 2, [6, 8, 12][rank]))
		stand.add_child(quiver)
	elif "wolf_bond" in hero.skills:
		_animal(stand, db.skills["wolf_bond"]["pet"], Vector2(-46, 0))
		if rank > 0:
			_animal(stand, db.skills["call_owl"]["pet"], Vector2(40, -74))
		if rank > 1:
			_animal(stand, db.skills["white_wolf"]["pet"], Vector2(42, 0))
	doll.play(pose)
	if pose != "idle":
		doll._time = doll.length(pose) * 0.62
		doll.playing = false
		doll._show_frame()
	for text: Array in [[db.classes[job]["name"], 30, 374, Color.WHITE], ["Level %d" % int(db.classes[job]["level"]), 19, 415, Color(1, 1, 1, 0.75)]]:
		var label: Label = Label.new()
		label.text = text[0]
		label.add_theme_font_override("font", load("res://assets/fonts/fredoka-600.woff2"))
		label.add_theme_font_size_override("font_size", text[1])
		label.add_theme_color_override("font_color", text[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(feet.x - 200, text[2])
		label.size.x = 400
		label.z_index = 21
		view.add_child(label)


func _animal(stand: Node2D, look: Dictionary, at: Vector2) -> void:
	var sprite: Sprite2D = Sprite2D.new()
	var lift: float = load("res://scripts/skills/pet.gd").picture(sprite, look)
	sprite.position = at + Vector2(0, lift)
	stand.add_child(sprite)


func _save(picture: Image, name: String, wide: int = 900) -> void:
	picture = picture.duplicate()
	picture.resize(wide, roundi(picture.get_height() * wide / float(picture.get_width())), Image.INTERPOLATE_LANCZOS)
	picture.save_jpg(ProjectSettings.globalize_path(OUT + "portrait_" + name + ".jpg"), 0.88)
