extends Node
## Plays the real game with simulated devices, checks what happens and saves a picture of each
## step. Extend it, write `play()` and give it a scene. Run it with a window:
##   godot --path . res://tests/walkthrough/main_walkthrough.tscn -- --out=C:/folder
##
## Simulated events travel the same way as real ones. It does not prove that a physical pad is
## detected or mapped, nor how the game feels. Do not use the computer's keyboard meanwhile.

const OUT_ARGUMENT := "--out="
const PRESS_SECONDS: float = 0.06

## Ends the run as failed if the game gets stuck.
var max_seconds: float = 60.0

var _folder: String = "user://walkthrough/"
var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(OUT_ARGUMENT):
			_folder = argument.trim_prefix(OUT_ARGUMENT).path_join("")
	DirAccess.make_dir_recursive_absolute(_folder)
	# Keystrokes meant for other programs must not reach the game.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_tree().create_timer(max_seconds, true, false, true).timeout.connect(_on_stuck)
	_start.call_deferred()


## Override: the steps, with await.
func play() -> void:
	pass


func check(value: bool, what: String) -> void:
	_checks += 1
	if value:
		print("ok    ", what)
	else:
		_failures += 1
		printerr("FAIL  ", what)


## Real seconds, also while the game is paused or slowed.
func wait(seconds: float = 0.12) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func press(button: JoyButton, device: int = 0) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		event.device = device
		await _send(event)


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		await _send(event)


## Pushes a stick and lets it go.
func stick(axis: JoyAxis, value: float, device: int = 0) -> void:
	for amount: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = amount
		event.device = device
		await _send(event)


func focused() -> Control:
	return get_viewport().gui_get_focus_owner()


## Walks with the D-pad until the button with this text has the focus.
func go_to(text: String, max_steps: int = 16) -> bool:
	for direction: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		for step: int in max_steps:
			var button := focused() as Button
			if button != null and button.text == text:
				return true
			await press(direction)
	check(false, "the D-pad reaches '%s'" % text)
	return false


## Saves what the player sees. Without a window there is nothing to save.
func capture(picture: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await wait(0.3)
	await RenderingServer.frame_post_draw
	var path: String = _folder + picture + ".png"
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	check(error == OK, "picture " + ProjectSettings.globalize_path(path))


func _start() -> void:
	# The base does nothing; every walkthrough that extends it waits.
	@warning_ignore("redundant_await")
	await play()
	_end()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await wait(PRESS_SECONDS)


func _on_stuck() -> void:
	check(false, "finished in %d s" % int(max_seconds))
	_end()


func _end() -> void:
	if _checks == 0:
		check(false, "the walkthrough checks something")
	print("Walkthrough: %s (%d failures / %d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _failures, _checks,
	])
	get_tree().paused = false
	get_tree().quit(0 if _failures == 0 else 1)
