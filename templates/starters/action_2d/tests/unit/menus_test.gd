extends "res://tests/test_case.gd"
## Every action has a key and a pad button; the pause opens, closes and never leaks.

const ARENA := preload("res://game/arena/arena.tscn")
const TITLE := preload("res://game/title/title.tscn")
const SLOT := "test_menus"
const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_forward", &"move_back",
	&"look_left", &"look_right", &"look_up", &"look_down",
	&"primary_action", &"pause",
	&"ui_accept", &"ui_cancel", &"ui_up", &"ui_down",
]


func run() -> Dictionary:
	for action: StringName in ACTIONS:
		for source: int in [
			NucleusInputTypes.Source.KEYBOARD_MOUSE, NucleusInputTypes.Source.GAMEPAD,
		]:
			expect_false(
				NucleusInput.get_action_events(action, source).is_empty(),
				"%s works on device type %d." % [action, source],
			)
	var language: String = NucleusSettings.get_string(NucleusSettingIds.LOCALIZATION_LOCALE)
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, "en", false)
	_test_spanish()
	await _test_title()
	await _test_pause()
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, language, false)
	return finish()


## Every text of the scenes and every tr() has its Spanish.
func _test_spanish() -> void:
	var spanish := load("res://game/text/es.po") as Translation
	var shared := load("res://addons/nucleus/core/localization/translations/es.po") as Translation
	var pattern := RegEx.create_from_string(
		"(?m)^(?:text|template) = \"(.+)\"$|tr\\(\"([^\"]+)\"\\)"
	)
	for path: String in _sources("res://game/"):
		var source: String = FileAccess.get_file_as_string(path)
		for found: RegExMatch in pattern.search_all(source):
			var words: String = found.get_string(1) + found.get_string(2)
			# The name of the game is not translated.
			if words == str(ProjectSettings.get_setting("application/config/name")):
				continue
			var known: bool = (
				not spanish.get_message(words).is_empty() or not shared.get_message(words).is_empty()
			)
			expect_true(known, "%s: '%s' has no Spanish." % [path, words])


func _sources(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for entry: String in DirAccess.get_files_at(folder):
		if entry.get_extension() in ["gd", "tscn"]:
			found.append(folder + entry)
	for entry: String in DirAccess.get_directories_at(folder):
		found.append_array(_sources(folder + entry + "/"))
	return found


func _test_title() -> void:
	NucleusSave.delete_slot(SLOT)
	var best := BestScore.new(SLOT)
	best.submit(730)
	var title: Node = TITLE.instantiate()
	title.set(&"best", BestScore.new(SLOT))
	attach_test_node(title)
	await next_frame()
	expect_equal((title.get(&"best_label") as Label).text, "Best score 730", "It shows the best.")
	expect_true((title.get(&"play_button") as Button).has_focus(), "Play has the focus.")
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, "es", false)
	await next_frame()
	expect_equal(
		(title.get(&"best_label") as Label).text, "Mejor marca: 730", "It changes with the language."
	)
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, "en", false)
	var settings := title.get(&"settings_screen") as NucleusUIScreen
	(title.get(&"settings_button") as Button).pressed.emit()
	await next_frame()
	expect_true(settings.visible, "Settings open from the title.")
	settings.back_requested.emit()
	expect_false(settings.visible, "And close.")
	free_test_node(title)
	NucleusSave.delete_slot(SLOT)


func _test_pause() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena := ARENA.instantiate() as Arena
	arena.best = BestScore.new(SLOT)
	attach_test_node(arena)
	await tree.physics_frame
	await next_frame()
	var screen := arena.get_node("Menus/PauseScreen") as PauseScreen
	await _press(&"pause")
	expect_true(tree.paused and screen.visible, "Pause stops the run and shows the menu.")
	expect_true((screen.back_button as Button).has_focus(), "Resume has the focus.")
	screen.settings_requested.emit()
	var settings := arena.get_node("Menus/SettingsScreen") as NucleusUIScreen
	expect_true(settings.visible and not screen.visible, "Settings take the place of the pause.")
	NucleusInput.gamepad_disconnected.emit(0, "pad")
	expect_false(screen.visible, "Losing the pad there does not open the pause on top.")
	settings.back_requested.emit()
	await next_frame()
	expect_true(tree.paused and screen.visible, "And give it back, still paused.")
	await _press(&"pause")
	expect_false(tree.paused or screen.visible, "The same button closes it.")
	NucleusInput.gamepad_disconnected.emit(0, "pad")
	expect_true(tree.paused and screen.visible, "Losing the pad pauses.")
	free_test_node(arena)
	expect_false(tree.paused, "Leaving the arena never leaves the game frozen.")


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await next_frame()
		await next_frame()
