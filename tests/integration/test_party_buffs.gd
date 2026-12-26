extends WorldTest
## What reaches a hero from the buffs of a friend.


func test_a_friend_gives_half_of_a_buff() -> void:
	await start("sunpetal_meadow", "spellweaver", 20)
	var before: Dictionary = Game.stats().duplicate()
	player.receive("blessing", 15)
	assert_almost_eq(float(Game.stats()["ma"]) - float(before["ma"]), 10.0, 1.1)
	assert_gt(float(Game.stats()["def"]), float(before["def"]))
	player.receive("rally", 15)
	assert_gt(float(Game.hero.buffs["rally"]["stats"]["ma"]), 0.0, "Rally helps spells too")


func test_the_better_buff_stays_and_never_adds_up() -> void:
	await start("sunpetal_meadow", "vanguard", 20)
	player.receive("hyper_body", 10)
	var strong: Dictionary = Game.hero.buffs["hyper_body"]["stats"]
	player.receive("hyper_body", 3)
	assert_eq(Game.hero.buffs["hyper_body"]["stats"], strong, "a weaker one changes nothing")
	Game.hero.buffs["hyper_body"] = {"time": 50.0, "stats": {"hp_pct": 12.0}}
	player.receive("hyper_body", 15)
	assert_eq(Game.hero.buffs["hyper_body"]["stats"], {"hp_pct": 12.0}, "the hero's own buff stays")


func test_only_party_skills_can_be_given() -> void:
	await start("sunpetal_meadow", "vanguard", 20)
	for id: String in ["haste", "no_such_skill", "thousand_swords"]:
		player.receive(id, 5)
	assert_true(Game.hero.buffs.is_empty())
	player.receive("rally", 9999)
	assert_eq(Game.hero.buffs["rally"]["stats"]["wa"], 18.0, "no more than the highest level gives")


func test_aegis_washes_and_shields_a_friend() -> void:
	await start("sunpetal_meadow", "vanguard", 20)
	player.status.apply("poison", 9.0, 1.0)
	player.receive("aegis_of_dawn", 10)
	assert_false(player.status.has("poison"))
	var held: int = Game.hero.buffs["aegis_of_dawn"]["shield"]
	assert_almost_eq(held, int(float(Game.stats()["max_hp"]) * 0.2), 1)
	var full: int = Game.hero.hp
	assert_eq(player._spend_lent_shield(held - 1), 0)
	assert_eq(player._spend_lent_shield(11), 10, "what is left takes a part")
	assert_false(Game.hero.buffs.has("aegis_of_dawn"), "used up")
	assert_eq(Game.hero.hp, full)


func test_a_party_blow_takes_a_share_of_the_health() -> void:
	await start("sunpetal_meadow", "vanguard", 30)
	var most: int = int(Game.stats()["max_hp"])
	Game.hero.hp = most
	player.invulnerable = 0.5
	player.party_blow(0.3, player.global_position.x)
	assert_eq(most - Game.hero.hp, ceili(most * 0.3), "whatever the armour, and even right after another hit")
	Game.hero.hp = most
	player.invulnerable = 3.0
	player.party_blow(0.3, player.global_position.x)
	assert_eq(Game.hero.hp, most, "but not a hero who has just got up")


func test_effects_of_friends_are_lighter() -> void:
	FxBase.for_friend = true
	var theirs: Fx = autofree(Fx.new())
	theirs.setup({"shape": "motes", "n": 10}, Color.WHITE)
	FxBase.for_friend = false
	var mine: Fx = autofree(Fx.new())
	mine.setup({"shape": "motes", "n": 10}, Color.WHITE)
	assert_eq([theirs._count(8), mine._count(8)], [5, 10])
