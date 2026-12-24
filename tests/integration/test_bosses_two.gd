extends WorldTest
## Chapter three bosses, in a file of their own so they run beside the others.


func test_the_reflection() -> void:
	var kinds: Dictionary = await run_boss("mirror_halls", MapData.feet(72, 26))
	assert_true(kinds.has_all(["beam", "eclipse", "comet", "shot"]), str(kinds))


func test_old_sunback() -> void:
	var kinds: Dictionary = await run_boss("sunback_hollow", MapData.feet(28, 20))
	assert_true(kinds.has_all(["spout", "sunstone", "dune", "shot"]), str(kinds))


func test_nimbus() -> void:
	var kinds: Dictionary = await run_boss("eye_of_the_storm", MapData.feet(28, 20))
	assert_true(kinds.has_all(["lightning", "hail", "gust", "shot"]), str(kinds))


func test_the_stargazer() -> void:
	var kinds: Dictionary = await run_boss("the_observatory", MapData.feet(28, 20))
	assert_true(kinds.has_all(["beam", "comet", "eclipse", "shot"]), str(kinds))
