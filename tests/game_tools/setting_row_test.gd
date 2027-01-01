extends NucleusTestCase
## Lines of an options menu.

const DEFAULTS := "res://addons/nucleus/core/settings/defaults/%s.tres"


func test_a_number_gets_a_slider() -> void:
	var volume: NucleusSettingDefinition = load(DEFAULTS % "audio_music_volume")
	NucleusSettings.set_value(volume.get_id(), 0.5)
	var row: NucleusUISettingRow = _row(volume)
	var slider := row.control as HSlider
	check(slider != null, "A slider")
	equal(row._value.text, "50 %", "With its number")
	slider.value = 0.7
	near(NucleusSettings.get_float(volume.get_id()), 0.7, "It changes the setting")
	equal(row._value.text, "70 %", "And the number")
	NucleusSettings.set_value(volume.get_id(), 0.2)
	near(slider.value, 0.2, "It follows changes made elsewhere")
	equal(row._value.text, "20 %", "Also the number")
	check(slider.accessibility_name.ends_with(": 20 %"), "Readers hear it")


func test_degrees_are_degrees() -> void:
	var view := NucleusFloatSettingDefinition.new()
	view.display_scale = 1.0
	view.display_suffix = "°"
	equal(view.get_text(90.0), "90°", "Not a percentage")
	view.display_decimals = 1
	equal(view.get_text(1.25), "1.3°", "With decimals if asked")
	equal(NucleusFloatSettingDefinition.new().get_text(0.29), "29 %", "A share by default")


func test_the_rest_gets_a_stepper_with_its_words() -> void:
	var motion: NucleusSettingDefinition = load(DEFAULTS % "accessibility_reduced_motion")
	NucleusSettings.set_value(motion.get_id(), false)
	var row: NucleusUISettingRow = _row(motion, {true: "MENU_YES", false: "MENU_NO", 7: "no"})
	var stepper := row.control as NucleusUISettingStepper
	equal(stepper.text, "MENU_NO", "The words of the game")
	stepper.step(1)
	equal(stepper.text, "MENU_YES", "For each value")
	equal(NucleusSettings.get_value(motion.get_id()), true, "It changes the setting")
	stepper.step(1)
	equal(stepper.text, "MENU_NO", "A value that does not exist is not added")


func test_by_id_and_with_choices() -> void:
	var row := NucleusUISettingRow.new()
	row.setting_id = NucleusSettingIds.AUDIO_MUSIC_VOLUME
	row.choices = {0.0: "None", 1.0: "All"}
	row.title = "MUSIC"
	add(row)
	check(row.control is NucleusUISettingStepper, "Choices make a stepper")
	row.focus()
	check(row.control.has_focus(), "It can take the focus")
	check(row.control.accessibility_name.begins_with("MUSIC: "), "With the name of the row")


func _row(setting: NucleusSettingDefinition, words: Dictionary = {}) -> NucleusUISettingRow:
	var row := NucleusUISettingRow.new()
	row.setting = setting
	row.words = words
	add(row)
	return row
