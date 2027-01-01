extends NucleusTestCase

var main: Node


func before() -> void:
	NucleusSettings.set_value(&"game/rival_speed", 1)
	main = open("res://game/main.tscn")
	await frames(3)


func test_a_whole_game_with_the_focus() -> void:
	press(&"ui_accept")
	await frames(2)
	var duel: Duel = main._game
	check(duel.is_yours(), "You begin")
	press(&"ui_accept")
	equal(duel.lives[duel.rival].value, 18.0, "The focused card is played")
	check(not duel.is_yours(), "Now the rival")
	check(await until(duel.is_yours), "It answers alone")
	check(duel.lives[duel.you].value < 20.0, "And it hurts")
	duel.lives[duel.rival].set_value(1.0)
	duel.play(duel.you, 2)
	equal(NucleusSave.load_data("cards"), {"won": 1, "lost": 0}, "The record is kept")
	await frames(2)
	check(main._menus.visible, "And the menu is back")


func test_the_pause_stops_the_rival() -> void:
	main._play()
	await frames(2)
	var duel: Duel = main._game
	duel.play(duel.you, 0)
	press(&"pause")
	await wait(0.3)
	check(not duel.is_yours(), "It does not play in pause")
	press(&"pause")
	check(await until(duel.is_yours), "And it goes on")


func test_it_saves_as_the_game_wants() -> void:
	var saved: NucleusSaveResult = NucleusSave.save_manual("cards", {"won": 2, "lost": 1})
	equal(saved.path.get_extension(), "json", "With its own profile, outside the addon")
