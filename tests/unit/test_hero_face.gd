extends GutTest
## Expressions, their order of strength, and blinking.

const STEP: float = 1.0 / 60.0

var doll: PaperDoll = null


func before_each() -> void:
	doll = PaperDoll.new()
	doll.dress({}, {})
	add_child_autofree(doll)
	doll.set_process(false)
	_no_blink()


## Moves the doll on by hand and returns the faces it showed.
func _watch(seconds: float) -> Array[String]:
	var seen: Array[String] = []
	for i: int in roundi(seconds / STEP):
		doll._process(STEP)
		seen.append(doll.face.shown)
	return seen


func _no_blink() -> void:
	doll.face._next_blink = 1000.0


func _sprite() -> Sprite2D:
	return doll._sprites["face"]


func test_expression_ends_on_time() -> void:
	doll.face.express("hurt", 0.5)
	assert_does_not_have(_watch(0.45), "calm")
	_watch(0.1)
	assert_eq(doll.face.shown, "calm")


func test_stronger_faces_win() -> void:
	var order: Array[String] = ["happy", "worried", "fierce", "shout", "hurt"]
	for id: String in order:
		doll.face.express(id, 1.0)
		_watch(STEP)
		assert_eq(doll.face.shown, id)
	for id: String in order:
		doll.face.express(id, 2.0)
		_watch(STEP)
		assert_eq(doll.face.shown, "hurt", "stays hurt after " + id)
	doll.play("death")
	_watch(1.0)
	assert_eq(doll.face.shown, "out")


func test_mood_lasts_and_yields() -> void:
	doll.face.mood = "worried"
	_watch(3.0)
	assert_eq(doll.face.shown, "worried")
	doll.face.express("fierce", 0.3)
	_watch(0.1)
	assert_eq(doll.face.shown, "fierce")
	_watch(0.4)
	assert_eq(doll.face.shown, "worried")


func test_blinks_are_short_and_never_stick() -> void:
	doll.face._next_blink = 0.5
	var run: int = 0
	var blinks: int = 0
	var gap: int = 0
	for id: String in _watch(120.0):
		if id == "calm":
			blinks += int(run > 0)
			run = 0
			gap += 1
			assert_lt(gap * STEP, 6.1)
		else:
			assert_has(["half", "shut"], id)
			run += 1
			gap = 0
			assert_lt(run * STEP, 0.2)
	assert_between(blinks, 19, 75)


func test_dolls_do_not_blink_together() -> void:
	var times: Dictionary = {}
	for i: int in 8:
		times[HeroFace.new()._next_blink] = true
	assert_gt(times.size(), 6)


func test_no_blink_while_hurt_or_knocked_out() -> void:
	for id: String in ["hurt", "fierce", "happy"]:
		doll.face.express(id, 0.3)
		doll.face._next_blink = 0.0
		assert_eq(_watch(0.25).count(id), 15, id)
		_watch(0.5)
	doll.play("death")
	doll.face._next_blink = 0.7
	_watch(0.6)
	assert_eq(_watch(1.0).count("out"), 60)


func test_blinking_leaves_combat_rolls_alone() -> void:
	Game.rng.seed = 5
	var state: int = Game.rng.state
	HeroFace.new()
	doll.face._next_blink = 0.0
	_watch(10.0)
	assert_eq(Game.rng.state, state)


func test_back_views_have_no_face() -> void:
	doll.play("climb")
	_watch(STEP)
	assert_false(_sprite().visible)
	doll.play("idle")
	_watch(STEP)
	assert_true(_sprite().visible)
	var art: Dictionary = HeroFace._art
	assert_null(art["spots"][40], "the spin turns its back once")


func test_every_frame_has_its_face() -> void:
	var art: Dictionary = HeroFace._art
	assert_eq((art["spots"] as Array).size(), 96)
	assert_eq((art["poses"] as Array).size(), 96)
	var picture: Image = _sprite().texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	for frame: int in 96:
		assert_true(HeroFace.RANK.has(art["poses"][frame]), str(frame))
		if art["spots"][frame] == null:
			continue
		for id: String in HeroFace.RANK:
			doll.face._wishes = {}
			doll.face.mood = "calm"
			doll.face.draw(_sprite(), frame, 1.0)
			var cell: Vector2i = Vector2i(picture.get_width() / _sprite().hframes, picture.get_height() / _sprite().vframes)
			var spot: Rect2i = Rect2i(_sprite().frame_coords * cell, cell)
			assert_false(picture.get_region(spot).is_invisible(), "%s %d" % [id, frame])


func test_after_images_carry_no_face() -> void:
	doll.face.express("shout", 1.0)
	_watch(STEP)
	var copy: Node2D = autofree(doll.ghost(Color.RED))
	for sprite: Sprite2D in copy.get_children():
		assert_ne(sprite.texture, _sprite().texture)
