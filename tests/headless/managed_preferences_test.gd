extends "res://tests/headless/test_case.gd"
## A game can leave Nucleus the volume and keep its window and its language, or any other mix.

const ALL := "nucleus/integration/manage_project_preferences"
const PARTS: Array[String] = ["audio", "display", "language"]


func run() -> Dictionary:
	var kept: Variant = ProjectSettings.get_setting(ALL, null)
	_set_all(null)
	expect_equal(_managed(), [false, false, false], "Nothing without permission.")
	_set_all(true)
	expect_equal(_managed(), [true, true, true], "One permission for everything, as always.")
	_set_part("display", false)
	expect_equal(_managed(), [true, false, true], "Everything except one.")
	_set_all(null)
	_set_part("display", null)
	_set_part("audio", true)
	expect_equal(_managed(), [true, false, false], "Only the volume.")
	for part: String in PARTS:
		_set_part(part, null)
	_set_all(kept)
	return finish()


## What really listens to the preferences, in the order of PARTS.
func _managed() -> Array:
	var audio: Node = preload("res://addons/nucleus/core/audio/audio.tscn").instantiate()
	attach_test_node(audio)
	var found: Array = [_listens(audio)]
	for script: GDScript in [NucleusDisplaySettingsApplier, NucleusLocalizationSettingsApplier]:
		var applier: Node = script.new()
		NucleusSettings.add_child(applier)
		found.append(_listens(applier))
		applier.free()
	free_test_node(audio)
	return found


func _listens(node: Node) -> bool:
	return NucleusSettings.setting_changed.is_connected(Callable(node, "_on_setting_changed"))


func _set_all(value: Variant) -> void:
	ProjectSettings.set_setting(ALL, value)


func _set_part(part: String, value: Variant) -> void:
	ProjectSettings.set_setting("nucleus/integration/manage_" + part, value)
