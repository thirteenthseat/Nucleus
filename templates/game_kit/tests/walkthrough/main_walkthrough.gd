extends "res://tests/walkthrough/walkthrough.gd"
## Opens the main scene and changes device. Grow it with every screen the player can reach.


func play() -> void:
	var path: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	check(not path.is_empty(), "the project has a main scene")
	if path.is_empty():
		return
	var game: Node = (load(path) as PackedScene).instantiate()
	add_child(game)
	await wait(0.5)
	await key(KEY_DOWN)
	check(NucleusInput.active_source == NucleusInputTypes.Source.KEYBOARD_MOUSE, "keyboard seen")
	await capture("01_main_keyboard")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(NucleusInput.active_source == NucleusInputTypes.Source.GAMEPAD, "gamepad seen")
	await capture("02_main_gamepad")
