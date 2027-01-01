extends NucleusTestCase

var main: Node


func before() -> void:
	main = open("res://game/main.tscn")
	await frames(3)


func test_it_plays_scores_and_keeps_the_best() -> void:
	press(&"ui_accept")
	await frames(2)
	var arena: Arena = main._game
	check(arena != null and not main._menus.visible, "The first choice has the focus and plays")
	arena.points = 7
	for blow: int in 3:
		arena.spawn(arena.player.position + Vector2(40.0, 0.0))
	check(await until(func() -> bool: return arena == null or not is_instance_valid(arena), 8.0),
		"Three enemies end it")
	check(NucleusSave.load_data("arena")["best"] >= 7, "The best is kept")
	check(main._menus.visible and not tree.paused, "And the menu is back")


func test_the_dash_is_an_effect_of_the_game() -> void:
	main._play()
	await frames(2)
	var arena: Arena = main._game
	arena.player.velocity = Vector2(100.0, 0.0)
	equal(arena.dash.try_execute(), OK, "It can")
	await tree.physics_frame
	await tree.physics_frame
	check(arena.player.velocity.x > 300.0, "It pushes")
	check(arena.dash.try_execute() != OK, "And then it rests")


func test_the_whole_way_through_the_pause() -> void:
	main._play()
	await frames(2)
	press(&"pause")
	await frames(2)
	check(tree.paused and main._pauses.visible, "It stops")
	press(&"ui_down")
	press(&"ui_accept")
	await frames(2)
	equal(main._pauses.depth(), 2, "Options over the pause")
	press(&"ui_cancel")
	await frames(2)
	check(main._pauses.depth() == 1 and tree.paused, "Back to the pause")
	press(&"ui_cancel")
	await frames(2)
	check(not tree.paused and not main._pauses.visible, "And to the game")
	press(&"pause")
	press(&"pause")
	check(not tree.paused, "The same action closes it")
	press(&"pause")
	main._leave()
	await frames(2)
	check(not tree.paused and main._menus.visible, "Leaving does not freeze the menu")
	press(&"pause")
	check(not tree.paused, "Where there is nothing to stop")


func test_its_own_setting_counts() -> void:
	NucleusSettings.set_value(&"game/difficulty", 1)
	main._play()
	await frames(3)
	check(main._game._next <= Arena.SECONDS_BETWEEN[1], "They come faster")
