class_name NucleusUISettingRow
extends HBoxContainer
## One whole line of an options menu: the name, a slider with its number or a stepper, and the value
## kept in NucleusSettings. It follows changes made elsewhere. The theme gives the look.

@export var setting: NucleusSettingDefinition
## Instead of `setting`, for the preferences of the game: "game/difficulty".
@export var setting_id: StringName
## Text or translation key. Empty uses the name of the setting.
@export var title: String = ""
## Values and their text, in order. With them a number gets a stepper.
@export var choices: Dictionary = {}
## Other text for some values, such as {true: "MENU_YES"}.
@export var words: Dictionary = {}
## Off, numbers get a stepper too.
@export var slider_for_numbers: bool = true
@export_range(16.0, 2000.0, 1.0, "or_greater") var control_width: float = 200.0
@export_range(0.0, 500.0, 1.0) var value_width: float = 56.0

## The slider or the stepper. It takes the focus and has the description as its tooltip.
var control: Control

var _value: Label


func _ready() -> void:
	if setting == null:
		setting = NucleusSettings.get_definition(setting_id)
	if setting == null:
		NucleusLog.error(
			"%s has no setting, or %s is not in the catalog." % [get_path(), setting_id],
			&"SettingsBinding",
		)
		return
	var label := Label.new()
	label.text = title if not title.is_empty() else setting.display_name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(label)
	if slider_for_numbers and choices.is_empty() and _has_limits():
		_add_slider()
	else:
		_add_stepper(label.text)
	control.tooltip_text = setting.description


func focus() -> void:
	if control != null:
		control.grab_focus()


func _has_limits() -> bool:
	if setting is NucleusFloatSettingDefinition:
		return (setting as NucleusFloatSettingDefinition).has_range
	return (
		setting is NucleusIntSettingDefinition
		and not setting is NucleusIntOptionSettingDefinition
		and (setting as NucleusIntSettingDefinition).has_range
	)


func _add_stepper(row_name: String) -> void:
	var stepper := NucleusUISettingStepper.new()
	stepper.setting = setting
	stepper.choices = choices
	stepper.words = words
	stepper.reader_name = row_name
	_place(stepper)


func _add_slider() -> void:
	var slider := HSlider.new()
	var binding := NucleusRangeSettingBinding.new()
	binding.setting = setting
	binding.target = slider
	slider.add_child(binding)
	_place(slider)
	_value = Label.new()
	_value.custom_minimum_size.x = value_width
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_value)
	NucleusSettings.setting_changed.connect(_on_setting_changed)
	_show_value(NucleusSettings.get_value(setting.get_id(), setting.get_default_value()))


func _place(what: Control) -> void:
	control = what
	what.custom_minimum_size.x = control_width
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(what)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _value != null:
		_show_value(NucleusSettings.get_value(setting.get_id(), setting.get_default_value()))


func _on_setting_changed(id: StringName, current: Variant, _previous: Variant) -> void:
	if id == setting.get_id():
		_show_value(current)


func _show_value(current: Variant) -> void:
	if words.has(current):
		_value.text = tr(str(words[current]))
	elif setting is NucleusFloatSettingDefinition:
		_value.text = (setting as NucleusFloatSettingDefinition).get_text(float(current))
	else:
		_value.text = (setting as NucleusIntSettingDefinition).get_text(int(current))
	var row_name: String = title if not title.is_empty() else setting.display_name
	control.accessibility_name = "%s: %s" % [tr(row_name), _value.text]
