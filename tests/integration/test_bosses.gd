extends WorldTest
## Every boss runs through its three phases with a hero who cannot fall.


func test_tidemother() -> void:
	var kinds: Dictionary = await run_boss("drowned_shrine", MapData.feet(28, 18))
	assert_true(kinds.has_all(["geyser", "bubble", "tide", "shot"]), str(kinds))


func test_aurora_king() -> void:
	var kinds: Dictionary = await run_boss("aurora_throne", MapData.feet(28, 20))
	assert_true(kinds.has_all(["ice", "icicle", "frostwave", "shot"]), str(kinds))
