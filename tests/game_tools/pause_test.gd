extends NucleusTestCase
## The pause and the screens that are one column.

var pause: NucleusUIPause
var stack: NucleusUIScreenStack


func before() -> void:
	stack = NucleusUIScreenStack.new()
	stack.push(NucleusUIListScreen.new("Pause"))
	add(stack)
	pause = NucleusUIPause.new()
	pause.screen = stack
	# Any action of the project will do.
	pause.action = &"ui_menu"
	add(pause)


func test_it_opens_closes_and_tells() -> void:
	var told: Array[String] = []
	pause.paused.connect(func() -> void: told.append("paused"))
	pause.resumed.connect(func() -> void: told.append("resumed"))
	check(not stack.visible, "Hidden until then")
	press(&"ui_menu")
	check(tree.paused and stack.visible, "It stops and shows the screen")
	press(&"ui_menu")
	check(not tree.paused and not stack.visible, "The same action goes on")
	pause.pause()
	stack.push(NucleusUIListScreen.new("Options"))
	press(&"ui_cancel")
	equal(stack.depth(), 1, "Back from the options")
	check(tree.paused, "Is not back to the game")
	press(&"ui_cancel")
	check(not tree.paused, "From the first screen it is")
	equal(told, ["paused", "resumed", "paused", "resumed"] as Array[String], "Once each")


func test_it_respects_the_pause_of_others() -> void:
	tree.paused = true
	press(&"ui_menu")
	check(not pause.is_paused(), "Something else stopped the game")
	pause.pause()
	pause.resume()
	check(tree.paused, "And its pause survives")
	tree.paused = false
	pause.enabled = false
	press(&"ui_menu")
	check(not tree.paused, "Nothing to stop in the main menu")


func test_it_never_leaves_the_game_frozen() -> void:
	pause.pause()
	stack.push(NucleusUIListScreen.new("Options"))
	pause.free()
	check(not tree.paused, "Leaving goes on")
	equal(stack.depth(), 1, "And the screens are as at the beginning")


func test_it_can_have_no_screen_or_a_single_one() -> void:
	var bare := NucleusUIPause.new()
	add(bare)
	bare.pause()
	check(tree.paused, "Without a screen")
	bare.resume()
	var single := NucleusUIListScreen.new("Pause")
	var resume: Button = single.add_choice("Resume", bare.resume)
	add(single)
	var other := NucleusUIPause.new()
	other.screen = single
	add(other)
	other.pause()
	check(resume.has_focus(), "The first choice has the focus")
	press(&"ui_cancel")
	check(not tree.paused, "Back from it goes on")


func test_a_list_has_choices_settings_and_back() -> void:
	var list := NucleusUIListScreen.new()
	add(list)
	check(not (list.column.get_child(0) as Label).visible, "No title, no space")
	list.set_title("OPTIONS")
	var presses: Array = []
	list.add_choice("Play", func() -> void: presses.append("play"))
	var row: NucleusUISettingRow = list.add_setting(&"audio/music_volume", "Music")
	list.back_requested.connect(func() -> void: presses.append("back"))
	var back: Button = list.add_back("Back")
	check(row.control is HSlider, "The setting brings its control")
	(list.column.get_child(1) as Button).pressed.emit()
	back.pressed.emit()
	equal(presses, ["play", "back"], "Each one does its own")


func test_a_long_list_scrolls_with_the_focus() -> void:
	var list := NucleusUIListScreen.new("Long")
	for index: int in 60:
		list.add_choice("Choice %d" % index, func() -> void: pass)
	add(list)
	await frames(2)
	var last := list.column.get_child(60) as Button
	last.grab_focus()
	await frames(3)
	check(tree.root.get_visible_rect().encloses(last.get_global_rect()), "The last one is seen")
