extends "res://tests/walkthrough/walkthrough.gd"
## Plays the whole game twice with real input events: once with a pad, aiming to win, and once
## with the keyboard, standing still to lose. The player's own record is put back at the end;
## `--keep-record` leaves the one of this run, to look for it after a restart.

const KEEP_ARGUMENT := "--keep-record"
const RUN_SECONDS: float = 150.0


func _init() -> void:
	max_seconds = 280.0


func play() -> void:
	var record: int = BestScore.new().value
	var language: String = NucleusSettings.get_string(NucleusSettingIds.LOCALIZATION_LOCALE)
	# The checks below read the texts.
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, "en")
	# Leaves its place as current scene, so changing scenes does not free the walkthrough.
	get_tree().current_scene = null
	Stages.go(Stages.TITLE)
	await _until(func() -> bool: return _scene_is("Title"))
	await _pad_run()
	await _keyboard_run()
	NucleusSettings.set_value(NucleusSettingIds.LOCALIZATION_LOCALE, language)
	if KEEP_ARGUMENT not in OS.get_cmdline_user_args():
		NucleusSave.save_manual(BestScore.DEFAULT_SLOT, {BestScore.KEY: record})


func _pad_run() -> void:
	await press(JOY_BUTTON_DPAD_DOWN)
	check(_focused_text() == "Settings", "the D-pad reaches Settings")
	await _settings()
	await press(JOY_BUTTON_DPAD_DOWN)
	check(_focused_text() == "Quit", "the D-pad reaches Quit")
	await stick(JOY_AXIS_LEFT_Y, -1.0)
	await stick(JOY_AXIS_LEFT_Y, -1.0)
	check(_focused_text() == "Play", "the stick goes back to Play")
	await capture("01_title_pad")
	await press(JOY_BUTTON_A)
	await _until(func() -> bool: return _scene_is("Arena"))
	await capture("02_wave_warning")
	await press(JOY_BUTTON_START)
	check(get_tree().paused and _focused_text() == "Resume", "Start pauses, Resume has focus")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(_focused_text() == "Leave", "the D-pad reaches Leave")
	await capture("03_pause_pad")
	await press(JOY_BUTTON_B)
	check(not get_tree().paused, "B resumes")
	await _autopilot()
	var arena := get_tree().current_scene as Arena
	print("Run: score %d, hearts %d, wave %d" % [
		arena.score.total, arena.player.hearts_left(), arena.director.wave_index + 1,
	])
	check(not arena.player.hearts.is_depleted(), "a simple pilot can win")
	await wait(1.2)
	await capture("06_victory")
	check(_focused_text() == "Play again", "the result has focus")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(_focused_text() == "Title", "the D-pad reaches Title")
	await press(JOY_BUTTON_A)
	await _until(func() -> bool: return _scene_is("Title"))
	await capture("07_title_with_record")


## Changes the language and puts it back.
func _settings() -> void:
	await press(JOY_BUTTON_A)
	check(_focused_text() == "English", "the language has focus")
	await stick(JOY_AXIS_LEFT_X, 1.0)
	check(_focused_text() == "Español", "one push, one step")
	await capture("00_settings_spanish")
	await stick(JOY_AXIS_LEFT_X, -1.0)
	await press(JOY_BUTTON_B)
	check(_focused_text() == "Settings", "B goes back to where it was")


func _keyboard_run() -> void:
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(_focused_text() == "Quit", "the arrows reach Quit")
	await key(KEY_UP)
	await key(KEY_UP)
	await capture("08_title_keyboard")
	await key(KEY_ENTER)
	await _until(func() -> bool: return _scene_is("Arena"))
	var arena := get_tree().current_scene as Arena
	var start: Vector2 = arena.player.position
	await _hold_key(KEY_D, 0.4)
	check(arena.player.position.x > start.x + 20.0, "D walks right")
	_send_key(KEY_UP, true)
	await wait(0.15)
	check(arena.bullets.active_count() > 0, "an arrow aims and fires")
	_send_key(KEY_UP, false)
	check(arena.player.aim.is_equal_approx(Vector2.UP), "upwards")
	await key(KEY_ESCAPE)
	check(get_tree().paused, "Escape pauses")
	await key(KEY_ESCAPE)
	check(not get_tree().paused, "and resumes")
	await _until(func() -> bool: return not arena.director.running, 60.0)
	await capture("09_defeat_asleep")
	await wait(1.0)
	check(_focused_text() == "Play again", "the defeat has focus")
	await capture("10_defeat")
	await key(KEY_SPACE)
	await _until(func() -> bool: return _scene_is("Arena") and _arena_runs())
	await key(KEY_P)
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(_focused_text() == "Leave", "the arrows reach Leave")
	await key(KEY_ENTER)
	await _until(func() -> bool: return _scene_is("Title"))
	check(not get_tree().paused, "the title is not frozen")


## Aims at the nearest enemy and backs off from it, through the sticks of the pad.
func _autopilot() -> void:
	var arena := get_tree().current_scene as Arena
	var started: int = Time.get_ticks_msec()
	var pictured: int = 0
	while arena.director.running:
		if Time.get_ticks_msec() - started > RUN_SECONDS * 1000.0:
			check(false, "the run ends in time")
			return
		_steer(arena)
		await wait(0.04)
		var wave: int = arena.director.wave_index
		if wave > pictured and arena.enemies.size() <= 9 and arena.director.running:
			pictured = wave
			await capture("%02d_combat_wave_%d" % [3 + wave, wave + 1])
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		_push(axis, 0.0)


func _steer(arena: Arena) -> void:
	var plan: Dictionary[StringName, Vector2] = TestPilot.steer(arena)
	_push(JOY_AXIS_LEFT_X, plan[&"move"].x)
	_push(JOY_AXIS_LEFT_Y, plan[&"move"].y)
	_push(JOY_AXIS_RIGHT_X, plan[&"aim"].x)
	_push(JOY_AXIS_RIGHT_Y, plan[&"aim"].y)


func _push(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _hold_key(code: Key, seconds: float) -> void:
	_send_key(code, true)
	await wait(seconds)
	_send_key(code, false)


func _send_key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _until(condition: Callable, seconds: float = 8.0) -> void:
	var started: int = Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - started > seconds * 1000.0:
			check(false, "waited too long for the next screen")
			return
		await wait(0.05)
	await wait(0.4)


func _scene_is(scene_name: String) -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and scene.name == scene_name and not NucleusSceneFlow.is_busy()


func _arena_runs() -> bool:
	var arena := get_tree().current_scene as Arena
	return arena != null and arena.director.running


func _focused_text() -> String:
	var button := focused() as Button
	return button.text if button != null else ""
