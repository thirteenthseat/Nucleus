extends "res://tests/headless/test_case.gd"
## Godot 4.8 ships a built-in fullscreen shortcut (ui_toggle_fullscreen). Window modes
## changed outside Nucleus must update the stored preference instead of reverting it.

const MODE_ID: StringName = NucleusSettingIds.DISPLAY_WINDOW_MODE


func run() -> Dictionary:
	var settings := Engine.get_main_loop().root.get_node_or_null(
		"NucleusSettings"
	) as NucleusSettingsService
	expect_true(settings != null and settings.is_initialized(),
		"Settings autoload initializes for integration tests.")
	if settings == null or not settings.is_initialized():
		return finish()
	var applier := settings.get_node_or_null(
		"DisplaySettingsApplier"
	) as NucleusDisplaySettingsApplier
	expect_true(applier != null, "Display applier owns window-mode persistence.")
	if applier == null:
		return finish()
	var original: int = settings.get_int(MODE_ID, DisplayServer.WINDOW_MODE_WINDOWED)
	_test_adoption_rules(settings, applier)
	_test_own_transition_grace(settings, applier)
	settings.set_value(MODE_ID, original)
	return finish()


func _test_adoption_rules(
	settings: NucleusSettingsService,
	applier: NucleusDisplaySettingsApplier,
) -> void:
	settings.set_value(MODE_ID, DisplayServer.WINDOW_MODE_WINDOWED, false)
	expect_false(applier.adopt_external_window_mode(DisplayServer.WINDOW_MODE_MINIMIZED),
		"Minimizing never becomes a stored preference.")
	expect_false(applier.adopt_external_window_mode(DisplayServer.WINDOW_MODE_MAXIMIZED),
		"Manual maximize keeps the authored windowed preference.")
	expect_equal(settings.get_int(MODE_ID), DisplayServer.WINDOW_MODE_WINDOWED,
		"Ignored transitions leave the setting untouched.")

	expect_true(applier.adopt_external_window_mode(DisplayServer.WINDOW_MODE_FULLSCREEN),
		"Entering fullscreen externally is adopted.")
	expect_equal(settings.get_int(MODE_ID), DisplayServer.WINDOW_MODE_FULLSCREEN,
		"Stored preference follows the shortcut into fullscreen.")
	expect_false(applier._adopting_window_mode, "Adoption releases its reentry guard.")
	expect_false(applier.adopt_external_window_mode(DisplayServer.WINDOW_MODE_FULLSCREEN),
		"An already stored mode is not rewritten.")

	expect_true(applier.adopt_external_window_mode(DisplayServer.WINDOW_MODE_WINDOWED),
		"Leaving fullscreen externally is adopted.")
	expect_equal(settings.get_int(MODE_ID), DisplayServer.WINDOW_MODE_WINDOWED,
		"Stored preference follows the shortcut out of fullscreen.")


func _test_own_transition_grace(
	settings: NucleusSettingsService,
	applier: NucleusDisplaySettingsApplier,
) -> void:
	var actual: int = DisplayServer.window_get_mode()
	var other: int = (
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if actual != DisplayServer.WINDOW_MODE_FULLSCREEN
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	settings.set_value(MODE_ID, other, false)
	applier._ignore_external_window_mode_until_msec = Time.get_ticks_msec() + 60000
	applier._on_root_size_changed()
	expect_equal(settings.get_int(MODE_ID), other,
		"Resize events during Nucleus' own transition are not adopted.")
	applier._ignore_external_window_mode_until_msec = 0
	applier._on_root_size_changed()
	if actual in NucleusDisplaySettingsApplier.PERSISTED_WINDOW_MODES:
		expect_equal(settings.get_int(MODE_ID), actual,
			"A later resize adopts the real window mode.")
