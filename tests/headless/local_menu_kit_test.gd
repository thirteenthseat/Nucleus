extends "res://tests/headless/test_case.gd"
## Screen stack, option stepper, prompt line, whole pixel scales and the local lobby.

const SOURCE := NucleusInputTypes.Source


## A game's own seat and lobby: what the hooks are for.
class ClassSeat extends NucleusLocalSeat:
	var hero: String = ""


class ClassLobby extends NucleusLocalLobby:
	var heroes: Dictionary[int, String] = {}
	var allowed: bool = true

	func _seat_joined(seat: int) -> void:
		heroes[seat] = "knight"

	func _seat_left(seat: int) -> void:
		heroes.erase(seat)

	func _can_start() -> bool:
		return allowed

	func _make_seat(seat: int) -> NucleusLocalSeat:
		var entry := ClassSeat.new()
		entry.hero = heroes[seat]
		return entry


class ArrowGlyph extends NucleusUIInputGlyph:
	func width() -> float:
		return 7.0


class ArrowLine extends NucleusUIInputPromptLine:
	func _make_glyphs(
		action: StringName, _source: int, _family: int
	) -> Array[NucleusUIInputGlyph]:
		var glyph := ArrowGlyph.new()
		glyph.text = String(action)
		return [glyph, glyph]


func run() -> Dictionary:
	_test_stack()
	_test_back()
	_test_stepper()
	_test_stepper_stick()
	_test_setting_stepper()
	_test_prompt_line()
	_test_pixel_scale()
	_test_lobby()
	_test_stick_steps()
	_test_guard_freezes()
	_test_guard_reconnects()
	return finish()


func _screen(buttons: int) -> NucleusUIScreen:
	var screen := NucleusUIScreen.new()
	for index: int in buttons:
		var button := Button.new()
		button.name = "B%d" % index
		screen.add_child(button)
	return screen


func _focused() -> Control:
	return (Engine.get_main_loop() as SceneTree).root.gui_get_focus_owner()


func _test_stack() -> void:
	var stack := NucleusUIScreenStack.new()
	attach_test_node(stack)
	expect_true(stack.current() == null and not stack.pop(), "An empty stack is harmless.")
	expect_equal(stack.push(null), ERR_INVALID_PARAMETER, "No screen.")
	var title := _screen(3)
	expect_equal(stack.push(title), OK, "Title pushed.")
	expect_equal(stack.push(title), ERR_INVALID_PARAMETER, "A screen has one place.")
	title.focus_default()
	expect_equal(_focused(), title.get_node("B0"), "First control focused.")
	(title.get_node("B2") as Button).grab_focus()
	var options := _screen(1)
	stack.push(options)
	expect_false(title.visible, "Only the top screen shows.")
	options.focus_default()
	expect_equal(_focused(), options.get_node("B0"), "Focus follows the top screen.")
	title.back_requested.emit()
	expect_equal(stack.depth(), 2, "A covered screen cannot go back.")
	options.back_requested.emit()
	expect_true(stack.current() == title and title.visible, "Back returns.")
	title.focus_default()
	expect_equal(_focused(), title.get_node("B2"), "And recovers the focused control.")
	stack.push(_screen(0))
	stack.push(_screen(1))
	expect_true(stack.pop_to_root() and stack.current() == title, "Straight to the root.")
	expect_false(stack.pop(), "The root stays.")
	var other := PackedScene.new()
	var plain := Node.new()
	other.pack(plain)
	plain.free()
	expect_true(stack.push_scene(other) == null and stack.depth() == 1, "Not a screen.")
	free_test_node(stack)


func _test_back() -> void:
	var screen := _screen(1)
	screen.back_button = screen.get_node("B0") as Button
	attach_test_node(screen)
	var asked: Array[int] = [0]
	screen.back_requested.connect(func() -> void: asked[0] += 1)
	screen.back_button.pressed.emit()
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	screen._unhandled_input(cancel)
	expect_equal(asked[0], 2, "Button and cancel both ask.")
	screen.visible = false
	screen._unhandled_input(cancel)
	screen.visible = true
	screen.back_action = &""
	screen._unhandled_input(cancel)
	expect_equal(asked[0], 2, "Hidden screens and screens without the action do not.")
	free_test_node(screen)


func _test_stepper() -> void:
	var stepper := NucleusUIOptionStepper.new()
	attach_test_node(stepper)
	var chosen: Array = []
	stepper.value_chosen.connect(func(value: Variant) -> void: chosen.append(value))
	stepper.step(1)
	expect_true(stepper.value() == null and chosen.is_empty(), "Nothing to pick yet.")
	stepper.set_options({3: "Full", 0: "Window", 7: "Other"})
	expect_true(stepper.value() == 3 and stepper.text == "Full", "First option shown.")
	stepper.step(-1)
	expect_equal(stepper.value(), 7, "It wraps.")
	stepper.show_value(0)
	stepper.show_value(99)
	stepper.choose(99)
	expect_true(stepper.value() == 0 and chosen == [7], "Showing is silent; unknown is ignored.")
	stepper.size = Vector2(100, 20)
	var click := InputEventMouseButton.new()
	click.position = Vector2(3, 5)
	stepper._gui_input(click)
	stepper.pressed.emit()
	expect_equal(stepper.value(), 3, "The left arrow goes back.")
	stepper.pressed.emit()
	expect_equal(stepper.value(), 0, "Accept moves on.")
	stepper.disabled = true
	stepper.step(1)
	expect_equal(stepper.value(), 0, "A disabled row does not change.")
	stepper.disabled = false
	stepper.wraps = false
	stepper.show_value(7)
	chosen.clear()
	stepper.step(1)
	expect_true(stepper.value() == 7 and chosen.is_empty(), "Told not to wrap, it stops.")
	stepper.step(-1)
	expect_equal(chosen, [0], "And can go back.")
	stepper.set_options({})
	expect_true(stepper.value() == null and stepper.text.is_empty(), "Options can be emptied.")
	free_test_node(stepper)


func _test_stepper_stick() -> void:
	var bound: Array[InputEvent] = []
	for data: Array in [[&"ui_left", -1.0], [&"ui_right", 1.0]]:
		var event: InputEventJoypadMotion = _motion(JOY_AXIS_LEFT_X, data[1])
		event.device = -1
		InputMap.action_add_event(data[0], event)
		bound.append(event)
	var stepper := NucleusUIOptionStepper.new()
	attach_test_node(stepper)
	stepper.set_options({0: "Off", 1: "Low", 2: "Mid", 3: "Full"})
	for amount: float in [0.2, 0.55, 0.7, 0.9, 1.0]:
		stepper._gui_input(_motion(JOY_AXIS_LEFT_X, amount))
	expect_equal(stepper.value(), 1, "One gradual push is one step.")
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 0.0))
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 1.0))
	expect_equal(stepper.value(), 2, "Letting go allows the next step.")
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, -1.0))
	expect_equal(stepper.value(), 1, "A flick to the other side steps back.")
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 0.0))
	stepper._gui_input(_motion(JOY_AXIS_LEFT_Y, 0.9))
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 0.6))
	expect_equal(stepper.value(), 1, "A push that is mostly vertical changes nothing.")
	stepper._gui_input(_motion(JOY_AXIS_LEFT_Y, 0.0))
	expect_equal(stepper.value(), 2, "Rolling it to the right is a push to the right.")
	stepper.notification(Control.NOTIFICATION_FOCUS_EXIT)
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 1.0))
	expect_equal(stepper.value(), 3, "Leaving the row forgets a release it never saw.")
	InputMap.action_erase_event(&"ui_left", bound[0])
	InputMap.action_erase_event(&"ui_right", bound[1])
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 0.0))
	stepper._gui_input(_motion(JOY_AXIS_LEFT_X, 1.0))
	expect_equal(stepper.value(), 3, "A stick that the game did not bind does nothing.")
	free_test_node(stepper)


func _test_setting_stepper() -> void:
	var motion := (
		preload("res://addons/nucleus/core/settings/defaults/accessibility_reduced_motion.tres")
	)
	var volume := preload("res://addons/nucleus/core/settings/defaults/audio_sfx_volume.tres")
	var window := preload("res://addons/nucleus/core/settings/defaults/display_window_mode.tres")
	var locale := preload("res://addons/nucleus/core/settings/defaults/localization_locale.tres")
	var kept: Dictionary[StringName, Variant] = {}
	for setting: NucleusSettingDefinition in [motion, volume, window, locale]:
		kept[setting.get_id()] = NucleusSettings.get_value(setting.get_id())

	NucleusSettings.set_value(motion.get_id(), false, false)
	var flag: NucleusUISettingStepper = _row(motion)
	expect_equal(flag.text, "Off", "A flag reads Off.")
	flag.step(1)
	expect_equal(NucleusSettings.get_value(motion.get_id()), true, "The row changes the setting.")
	expect_equal(flag.accessibility_name, "%s: On" % motion.display_name, "Readers hear both.")
	NucleusSettings.set_value(motion.get_id(), false, false)
	expect_equal(flag.text, "Off", "It follows changes made elsewhere.")
	free_test_node(flag)
	NucleusSettings.set_value(motion.get_id(), true, false)

	NucleusSettings.set_value(volume.get_id(), 0.5, false)
	var number: NucleusUISettingStepper = _row(volume)
	expect_equal(number.text, "50 %", "A number reads as a percentage.")
	number.step(1)
	expect_float(NucleusSettings.get_float(volume.get_id()), 0.6, "One step more.")
	NucleusSettings.set_value(volume.get_id(), 0.63, false)
	expect_equal(number.text, "60 %", "A number between two choices shows the closest.")
	expect_float(NucleusSettings.get_float(volume.get_id()), 0.63, "Showing it changes nothing.")
	NucleusSettings.set_value(volume.get_id(), 0.0, false)
	number.step(-1)
	expect_float(NucleusSettings.get_float(volume.get_id()), 0.0, "Below silence there is nothing.")
	NucleusSettings.set_value(volume.get_id(), 1.0, false)
	number.pressed.emit()
	expect_float(NucleusSettings.get_float(volume.get_id()), 1.0, "Nor above the maximum.")
	free_test_node(number)

	var options: NucleusUISettingStepper = _row(window)
	expect_equal(options.text, "Windowed", "Options come from the setting.")
	free_test_node(options)

	NucleusSettings.set_value(locale.get_id(), "en", false)
	var words: NucleusUISettingStepper = _row(locale, {"en": "English", "es": "Español"})
	expect_equal(words.text, "English", "A text takes the choices of the game.")
	free_test_node(words)
	for id: StringName in kept:
		NucleusSettings.set_value(id, kept[id], false)


func _row(setting: NucleusSettingDefinition, choices: Dictionary = {}) -> NucleusUISettingStepper:
	var row := NucleusUISettingStepper.new()
	row.setting = setting
	row.choices = choices
	attach_test_node(row)
	return row


func _motion(axis: JoyAxis, amount: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = amount
	return event


func _test_prompt_line() -> void:
	var line := NucleusUIInputPromptLine.new()
	attach_test_node(line)
	line.sources = [SOURCE.GAMEPAD]
	line.say("%s Accept %s/%s", [&"ui_accept", &"ui_cancel"])
	expect_equal(line.text(), "[A] Accept [B]/", "Keys replace the marks; a missing one is empty.")
	expect_true(line.get_combined_minimum_size().x > 40.0, "It measures its content.")
	var pad := NucleusLocalSeat.new()
	pad.source = SOURCE.GAMEPAD
	line.follow_seat(pad)
	pad.device_id = 5
	expect_equal(line.device_id, 5, "It follows the seat's device.")
	line.follow_seat(null)
	expect_equal(pad.changed.get_connections().size(), 0, "The old seat is released.")
	expect_equal(line.sources, [SOURCE.ANY] as Array[int], "Back to the device in use.")
	line.sources = [SOURCE.GAMEPAD]
	line.say("one two three four")
	line.wraps = true
	line.size = Vector2(40, 200)
	expect_true(line.text().contains("\n"), "It breaks lines at its width.")
	free_test_node(line)
	var drawn := ArrowLine.new()
	attach_test_node(drawn)
	drawn.say("%s", [&"jump"])
	expect_equal(drawn.text(), "[jump][jump]", "A subclass brings its own glyphs.")
	expect_float(drawn.get_combined_minimum_size().x, 16.0, "And their size.")
	free_test_node(drawn)


func _test_pixel_scale() -> void:
	var base := Vector2i(640, 360)
	for sample: Array in [
		[Vector2i(1920, 1080), Vector2i(640, 360)],
		[Vector2i(1366, 768), Vector2i(683, 384)],
		[Vector2i(3440, 1440), Vector2i(860, 360)],
		[Vector2i(500, 300), Vector2i(640, 360)],
	]:
		expect_equal(
			NucleusPixelPerfectScaler.filled_size(sample[0], base), sample[1],
			"Window %s." % sample[0],
		)
	expect_equal(
		NucleusPixelPerfectScaler.filled_size(base, Vector2i.ZERO), Vector2i.ZERO, "No base."
	)
	var window := Window.new()
	window.size = Vector2i(1366, 768)
	NucleusPixelPerfectScaler.apply_to(window, NucleusPixelPerfectScaler.Mode.PIXEL_PERFECT, base)
	expect_equal(window.content_scale_size, Vector2i(683, 384), "Whole scale without bands.")
	expect_equal(
		window.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "Whole stretch."
	)
	NucleusPixelPerfectScaler.apply_to(window, NucleusPixelPerfectScaler.Mode.FILL, base)
	expect_equal(window.content_scale_size, base, "Fill keeps the base.")
	window.free()
	var definition: NucleusSettingDefinition = load(
		"res://addons/nucleus/core/settings/optional/display/display_pixel_scaling.tres"
	)
	expect_equal(definition.get_id(), NucleusPixelPerfectScaler.SETTING_ID, "Ready-made setting.")
	expect_true(definition.get_validation_errors().is_empty(), "It is valid.")
	expect_true(definition.accepts_value(NucleusPixelPerfectScaler.Mode.FILL), "Same values.")
	var scaler := NucleusPixelPerfectScaler.new()
	scaler.mode = NucleusPixelPerfectScaler.Mode.FILL
	attach_test_node(scaler)
	expect_equal(scaler.current_mode(), scaler.Mode.FILL, "Without the setting, its own mode.")
	var root: Window = scaler.get_window()
	var listeners: int = root.size_changed.get_connections().size()
	free_test_node(scaler)
	expect_equal(root.size_changed.get_connections().size(), listeners - 1, "Nothing left behind.")


func _test_lobby() -> void:
	var lobby := ClassLobby.new(3)
	var changes: Array[int] = [0]
	lobby.changed.connect(func() -> void: changes[0] += 1)
	expect_equal(lobby.join(SOURCE.KEYBOARD_MOUSE, -1), 0, "Keyboard sits first.")
	expect_equal(lobby.join(SOURCE.GAMEPAD, 4), 1, "Then a pad.")
	expect_equal(lobby.join(SOURCE.GAMEPAD, 4), 1, "Joining twice keeps the seat.")
	expect_equal(changes[0], 2, "And changes nothing.")
	expect_equal(lobby.join(SOURCE.GAMEPAD, 6), 2, "Third.")
	expect_equal(lobby.join(SOURCE.GAMEPAD, 7), -1, "Full.")
	lobby.leave(1)
	expect_false(lobby.heroes.has(1), "Leaving forgets the choice.")
	for seat: int in lobby.occupied():
		lobby.confirm(seat)
	expect_true(lobby.can_start(), "Two ready players can start.")
	lobby.allowed = false
	expect_false(lobby.can_start(), "Unless the game says no.")
	lobby.allowed = true
	var seats := lobby.build_seats()
	expect_equal(seats.size(), 2, "Seats without gaps.")
	expect_true(seats[1].slot == 2 and seats[1].device_id == 6, "Place and device kept.")
	expect_equal((seats[1] as ClassSeat).hero, "knight", "With the player's choice.")
	expect_equal(NucleusLocalSeat.slot_of(NucleusLocalSeat.new(), 3), 3, "Place by position.")
	lobby.cancel(2)
	expect_true(lobby.is_taken(2) and not lobby.is_ready(2), "Cancel first takes ready back.")
	lobby.cancel(2)
	expect_false(lobby.is_taken(2), "Then the seat.")
	expect_false(lobby.can_start(), "One player is not a group.")
	lobby.unready_all()
	expect_false(lobby.is_ready(0), "Everyone confirms again.")
	lobby.cancel(-1)
	lobby.confirm(9)
	expect_equal(lobby.occupied(), [0] as Array[int], "Unknown seats are ignored.")
	var press := InputEventJoypadButton.new()
	press.device = 3
	expect_equal(lobby.source_of(press), SOURCE.GAMEPAD, "Pad event.")
	expect_equal(lobby.device_of(press), 3, "Its id.")
	expect_equal(lobby.device_of(InputEventKey.new()), -1, "One keyboard.")
	expect_equal(lobby.source_of(InputEventMouseMotion.new()), SOURCE.ANY, "Not a seat device.")


func _test_stick_steps() -> void:
	var steps := NucleusStickSteps.new()
	expect_equal(steps.feed(0, Vector2.AXIS_X, 0.4), Vector2i.ZERO, "Not far enough.")
	expect_equal(steps.feed(0, Vector2.AXIS_X, 0.9), Vector2i.RIGHT, "One push.")
	expect_equal(steps.feed(0, Vector2.AXIS_X, 1.0), Vector2i.ZERO, "One step.")
	expect_equal(steps.feed(0, Vector2.AXIS_Y, 0.8), Vector2i.ZERO, "A diagonal adds nothing.")
	expect_equal(steps.feed(1, Vector2.AXIS_Y, -0.8), Vector2i.UP, "Each device on its own.")
	steps.feed(0, Vector2.AXIS_Y, 0.0)
	steps.feed(0, Vector2.AXIS_X, 0.1)
	expect_equal(steps.feed(0, Vector2.AXIS_X, -0.7), Vector2i.LEFT, "Again after letting go.")
	expect_equal(steps.feed(0, 7, 1.0), Vector2i.ZERO, "Unknown axis.")
	expect_equal(steps.feed(0, Vector2.AXIS_X, NAN), Vector2i.ZERO, "Invalid value.")
	steps.forget(0)
	expect_equal(steps.feed(0, Vector2.AXIS_X, -0.7), Vector2i.LEFT, "Forgotten devices restart.")


func _guard(sources: Array[int]) -> Array:
	var seats: Array[NucleusLocalSeat] = []
	for index: int in sources.size():
		var seat := ClassSeat.new()
		seat.source = sources[index]
		seat.device_id = 90 + index if sources[index] == SOURCE.GAMEPAD else -1
		seats.append(seat)
	var guard := NucleusLocalSeatGuard.new()
	guard.connected_pads = func() -> Array[int]: return [] as Array[int]
	attach_test_node(guard)
	return [guard, seats]


func _test_guard_freezes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var made := _guard([SOURCE.KEYBOARD_MOUSE, SOURCE.GAMEPAD, SOURCE.GAMEPAD])
	var guard: NucleusLocalSeatGuard = made[0]
	var alive: Array[bool] = [true, true, true]
	guard.needs_device = func(index: int) -> bool: return alive[index]
	var told: Array = []
	guard.freeze_changed.connect(func(on: bool, first: int) -> void: told.append([on, first]))
	expect_equal(guard.bind([null]), ERR_INVALID_PARAMETER, "Seats only.")
	expect_equal(guard.bind(made[1]), OK, "Bound.")
	expect_equal(guard.bind(made[1]), ERR_ALREADY_IN_USE, "Once.")
	expect_true(guard.is_frozen() and tree.paused, "Absent pads stop the game.")
	expect_true(guard.is_missing(1) and not guard.is_missing(0), "The keyboard is always there.")
	alive[1] = false
	guard.refresh()
	alive[2] = false
	guard.refresh()
	expect_equal(told, [[true, 1], [true, 2], [false, -1]], "Who is missing, then nobody needed.")
	expect_false(tree.paused, "The game goes on.")
	tree.paused = true
	alive[2] = true
	guard.refresh()
	guard.release()
	expect_true(tree.paused, "A manual pause survives.")
	tree.paused = false
	guard.refresh()
	expect_true(tree.paused, "Still missing after a release.")
	free_test_node(guard)
	expect_false(tree.paused, "Leaving the scene never leaves the tree frozen.")
	made = _guard([SOURCE.GAMEPAD])
	guard = made[0]
	guard.freeze_tree = false
	guard.bind(made[1])
	expect_true(guard.is_frozen() and not tree.paused, "Some games only report it.")
	free_test_node(guard)


func _test_guard_reconnects() -> void:
	var made := _guard([SOURCE.GAMEPAD, SOURCE.GAMEPAD])
	var guard: NucleusLocalSeatGuard = made[0]
	var seats: Array[NucleusLocalSeat] = made[1]
	guard.bind(seats)
	guard.connected_pads = func() -> Array[int]: return [91, 95] as Array[int]
	expect_equal(guard.pick_pad(1), 91, "Its own pad first.")
	expect_equal(guard.pick_pad(0), 95, "Else a free one, never another seat's.")
	# The session only seats real pads: emulate its report of the same pad under a new id.
	var input := NucleusLocalPlayerInput.new(0, SOURCE.GAMEPAD, 97)
	var restored: Array[int] = []
	guard.seat_restored.connect(func(index: int) -> void: restored.append(index))
	guard.session.player_device_reconnected.emit(input)
	expect_true(restored == [0] and not guard.is_missing(0), "The seat is recovered.")
	expect_equal(seats[0].device_id, 97, "And learns the new id.")
	expect_true(guard.is_frozen(), "The other one is still missing.")
	guard.session.player_device_reconnected.emit(
		NucleusLocalPlayerInput.new(1, SOURCE.GAMEPAD, 91)
	)
	expect_false(guard.is_frozen(), "Everybody is back.")
	guard.session.player_device_disconnected.emit(input)
	expect_true(guard.is_frozen(), "Until one leaves.")
	free_test_node(guard)
