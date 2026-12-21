extends "res://tests/headless/test_case.gd"
## Contracts requested by a shipped consumer: device detection, clocks, bullets and settings.

const SOURCE := NucleusInputTypes.Source


class Swallower extends Node:
	var seen: int = 0

	func _input(event: InputEvent) -> void:
		seen += 1
		(get_viewport() as Viewport).set_input_as_handled()
		assert(event != null)


func run() -> Dictionary:
	_test_consumed_input_still_selects_the_device()
	_test_media_keys_keep_the_device()
	_test_headless_key_labels()
	_test_seat_glyphs()
	_test_manual_cooldown()
	_test_manual_status_clock()
	_test_bullet_control()
	_test_ring_query_matches_single_queries()
	_test_game_settings_catalog()
	return finish()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _button(button: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _test_consumed_input_still_selects_the_device() -> void:
	NucleusInput.observe(_key(KEY_F9))
	expect_equal(NucleusInput.active_source, SOURCE.KEYBOARD_MOUSE, "observe() selects.")
	var screen := Swallower.new()
	attach_test_node(screen)
	_send(_button(JOY_BUTTON_X))
	expect_equal(screen.seen, 1, "The screen receives and consumes the press.")
	expect_equal(NucleusInput.active_source, SOURCE.GAMEPAD, "Consumed input selects the pad.")
	_send(_button(JOY_BUTTON_X, false))
	free_test_node(screen)
	NucleusInput.observe(_key(KEY_F9))


func _test_media_keys_keep_the_device() -> void:
	NucleusInput.observe(_button(JOY_BUTTON_X))
	for code: Key in [KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_MEDIAPLAY]:
		NucleusInput.observe(_key(code))
		expect_equal(NucleusInput.active_source, SOURCE.GAMEPAD, "Media keys are not play.")
	NucleusInput.observe(_key(KEY_F9))
	expect_equal(NucleusInput.active_source, SOURCE.KEYBOARD_MOUSE, "Other keys are.")


func _test_headless_key_labels() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_Q
	if DisplayServer.get_name() == "headless":
		expect_equal(NucleusInputLabels.event_to_text(event), "Q", "Physical keys have a name.")


func _test_seat_glyphs() -> void:
	var label := Label.new()
	var binding := NucleusInputGlyphBinding.new()
	binding.action = NucleusInputActions.UI_ACCEPT
	binding.fallback_label = label
	label.add_child(binding)
	attach_test_node(label)
	NucleusInput.observe(_key(KEY_F9))
	var keyboard_text: String = label.text
	var seat := NucleusLocalPlayerInput.new(1, SOURCE.GAMEPAD, 77)
	seat.gamepad_family = NucleusInputTypes.GamepadFamily.PLAYSTATION
	binding.player = seat
	expect_equal(label.text, "Cross", "A seat shows its own pad, not the last device used.")
	NucleusInput.observe(_button(JOY_BUTTON_X))
	NucleusInput.observe(_key(KEY_F9))
	expect_equal(label.text, "Cross", "Another device does not change it.")
	seat._set_input_device(SOURCE.KEYBOARD_MOUSE, -1)
	expect_equal(label.text, keyboard_text, "It follows the seat to another device.")
	binding.player = null
	expect_equal(seat.device_changed.get_connections().size(), 0, "The old seat is released.")
	free_test_node(label)
	var prompt_label := Label.new()
	var prompt := NucleusInputPromptBinding.new()
	prompt.action = NucleusInputActions.UI_ACCEPT
	prompt_label.add_child(prompt)
	attach_test_node(prompt_label)
	var pad := NucleusLocalPlayerInput.new(0, SOURCE.GAMEPAD, 77)
	pad.gamepad_family = NucleusInputTypes.GamepadFamily.NINTENDO
	prompt.player = pad
	expect_equal(prompt_label.text, "B", "Text prompts follow a seat too.")
	free_test_node(prompt_label)


func _test_manual_cooldown() -> void:
	var cooldown := NucleusCooldown.new()
	cooldown.manual_clock = true
	cooldown.duration = 1.0
	var ready: Array[int] = [0]
	cooldown.became_ready.connect(func() -> void: ready[0] += 1)
	cooldown.start()
	expect_true(cooldown.is_running(), "A manual cooldown runs outside the tree.")
	expect_equal(cooldown.advance(0.25), OK, "Its owner advances it.")
	expect_float(cooldown.get_time_left(), 0.75, "Time left.")
	expect_float(cooldown.get_progress(), 0.25, "Progress.")
	expect_equal(cooldown.advance(-1.0), ERR_INVALID_PARAMETER, "Time never goes back.")
	expect_equal(cooldown.advance(NAN), ERR_INVALID_PARAMETER, "Nor is it NaN.")
	var saved: Dictionary = cooldown.capture_state()
	cooldown.advance(5.0)
	cooldown.advance(5.0)
	expect_true(cooldown.is_ready() and ready[0] == 1, "It becomes ready exactly once.")
	cooldown.restore_state(saved)
	expect_float(cooldown.get_time_left(), 0.75, "Manual state is restored.")
	cooldown.cancel()
	expect_true(cooldown.is_ready() and ready[0] == 1, "Cancel is not completion.")
	cooldown.free()
	var timed := NucleusCooldown.new()
	expect_equal(timed.advance(1.0), ERR_UNAVAILABLE, "The engine clock has one owner.")
	timed.free()


func _test_manual_status_clock() -> void:
	var effect := NucleusStatusEffectDefinition.new()
	effect.effect_id = &"slow"
	effect.duration = 2.0
	var container := NucleusStatusEffectContainer.new()
	expect_equal(container.advance(1.0), ERR_UNAVAILABLE, "Frames own the default clock.")
	container.manual_clock = true
	attach_test_node(container)
	container.apply_effect(effect)
	expect_false(container.is_processing(), "Frames never age a manual container.")
	expect_equal(container.advance(1.5), OK, "Its owner does.")
	expect_float(container.get_effect(&"slow").get_remaining_time(), 0.5, "Half a second left.")
	expect_equal(container.advance(INF), ERR_INVALID_PARAMETER, "Time is finite.")
	container.advance(0.5)
	expect_false(container.has_effect(&"slow"), "It expires on the owner's time.")
	container.apply_effect(effect)
	container.manual_clock = false
	expect_true(container.is_processing(), "Going back to frames resumes processing.")
	free_test_node(container)


func _field() -> NucleusBulletField2D:
	var field := NucleusBulletField2D.new()
	field.projectile_radius = 2.0
	attach_test_node(field)
	field.set_physics_process(false)
	return field


func _test_bullet_control() -> void:
	var field := _field()
	field.spawn(Vector2.ZERO, Vector2(10, 0), 2.0)
	field.spawn(Vector2(100, 0), Vector2(0, 10), 2.0)
	field.simulation_time_scale = 0.5
	field._physics_process(1.0)
	expect_equal(field.bullet_position_at(0), Vector2(5, 0), "Slowed bullets fly less.")
	expect_float(field.get_bullet(0)["remaining"], 1.5, "And live as long in their own time.")
	field.simulation_time_scale = NAN
	field._physics_process(1.0)
	expect_equal(field.bullet_position_at(0), Vector2(5, 0), "An invalid scale stops nothing else.")
	expect_equal(field.bullet_velocity_at(0), Vector2(10, 0), "Velocity is readable.")
	expect_true(field.set_bullet_velocity(0, Vector2(0, 4)), "And writable.")
	expect_equal(field.bullet_velocity_at(0), Vector2(0, 4), "Changed.")
	expect_false(field.set_bullet_velocity(5, Vector2.ONE), "Unknown index.")
	expect_false(field.set_bullet_velocity(0, Vector2(NAN, 0)), "Finite only.")
	expect_true(field.shift_bullet(0, Vector2(-2, 0)), "A bullet can be moved.")
	expect_equal(field.bullet_position_at(0), Vector2(3, 0), "By an offset.")
	expect_equal(field.bullet_previous_at(0), Vector2.ZERO, "Its sweep start is kept.")
	expect_equal(field.indices_in_circle(Vector2.ZERO, 10.0), PackedInt32Array([0]), "Near.")
	expect_equal(field.indices_in_circle(Vector2.ZERO, -1.0), PackedInt32Array(), "Invalid.")
	free_test_node(field)


func _test_ring_query_matches_single_queries() -> void:
	var field := _field()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 400:
		field.spawn(
			Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)),
			Vector2.from_angle(rng.randf() * TAU) * 300.0, 5.0,
		)
	field._physics_process(0.05)
	for i: int in 40:
		field.remove_at(rng.randi_range(0, field.active_count() - 1))
	var inner := PackedInt32Array([99])
	var outer := PackedInt32Array()
	for i: int in 25:
		var at := Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90))
		field.query_swept_rings(at, 6.0, 22.0, inner, outer)
		expect_equal(inner, field.query_swept_circle(at, 6.0), "Inner ring, same ids and order.")
		expect_equal(outer, field.query_swept_circle(at, 22.0), "Outer ring, same ids and order.")
	field.query_swept_rings(Vector2.ZERO, 9.0, 3.0, inner, outer)
	expect_true(inner.is_empty() and outer.is_empty(), "Crossed radii find nothing.")
	free_test_node(field)


func _definition(section: StringName, key: StringName, value: bool) -> NucleusSettingDefinition:
	var definition := NucleusBoolSettingDefinition.new()
	definition.section = section
	definition.key = key
	definition.display_name = String(key)
	definition.default_value = value
	return definition


func _test_game_settings_catalog() -> void:
	var base := NucleusSettingsCatalog.new()
	base.schema_version = 3
	base.settings = [_definition(&"a", &"kept", false), _definition(&"a", &"changed", false)]
	var game := NucleusSettingsCatalog.new()
	game.settings = [_definition(&"a", &"changed", true), _definition(&"game", &"own", true)]
	var both: NucleusSettingsCatalog = NucleusSettingsCatalog.compose(base, game)
	var index := both.build_index()
	expect_equal(both.settings.size(), 3, "Game definitions extend the framework ones.")
	expect_equal(index[&"a/changed"].get_default_value(), true, "The same id is replaced.")
	expect_true(index.has(&"game/own") and index.has(&"a/kept"), "Nothing else is lost.")
	expect_equal(both.schema_version, 3, "The newest schema wins.")
	expect_equal(base.settings.size(), 2, "The shared catalog is not modified.")
	expect_true(NucleusSettingsCatalog.compose(base, null) == base, "No game catalog, no copy.")
	var path := "user://nucleus_game_catalog_test.tres"
	expect_equal(ResourceSaver.save(game, path), OK, "Catalog saved.")
	ProjectSettings.set_setting(NucleusSettingsService.GAME_CATALOG_SETTING, path)
	var service := NucleusSettingsService.new()
	service.catalog = base
	service.settings_file_path = "user://nucleus_game_catalog_test.cfg"
	attach_test_node(service)
	expect_true(service.get_bool(&"game/own"), "The service knows the game's setting.")
	expect_equal(service.set_value(&"game/own", false), OK, "And stores it.")
	expect_equal(service.save_now(), OK, "Saved with the rest.")
	free_test_node(service)
	ProjectSettings.set_setting(NucleusSettingsService.GAME_CATALOG_SETTING, null)
	DirAccess.remove_absolute(path)
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with("nucleus_game_catalog_test"):
			DirAccess.remove_absolute("user://" + file)
