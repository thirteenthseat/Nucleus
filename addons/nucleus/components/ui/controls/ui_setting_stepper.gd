class_name NucleusUISettingStepper
extends NucleusUIOptionStepper
## Option row that shows and changes one preference of NucleusSettings, and follows it when
## something else changes it. NucleusSettings keeps, saves and applies the value.

@export var setting: NucleusSettingDefinition
## Values and their text, in order. Empty takes them from the setting: the options of an integer,
## Off and On, or percentages between the limits of a number.
@export var choices: Dictionary = {}
## Other text for some of the values that come from the setting, such as {true: "MENU_YES"}.
@export var words: Dictionary = {}
## What a screen reader calls it. Empty uses the name of the setting.
@export var reader_name: String = ""
## How many percentages a number offers.
@export_range(2, 101, 1) var number_steps: int = 11


func _ready() -> void:
	super()
	if setting == null:
		NucleusLog.error("%s has no setting assigned." % get_path(), &"SettingsBinding")
		return
	set_options(choices if not choices.is_empty() else _choices_of_setting())
	_follow(NucleusSettings.get_value(setting.get_id(), setting.get_default_value()))
	value_chosen.connect(_on_value_chosen)
	NucleusSettings.setting_changed.connect(_on_setting_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_name_for_readers()


## One push more on the maximum volume must not silence it.
func _wraps() -> bool:
	return wraps and not (choices.is_empty() and setting is NucleusFloatSettingDefinition)


func _choices_of_setting() -> Dictionary:
	var found: Dictionary = {}
	if setting is NucleusIntOptionSettingDefinition:
		for option: NucleusIntSettingOption in (setting as NucleusIntOptionSettingDefinition).options:
			found[option.value] = option.label
	elif setting is NucleusBoolSettingDefinition:
		found = {false: "Off", true: "On"}
	elif setting is NucleusFloatSettingDefinition:
		var number := setting as NucleusFloatSettingDefinition
		for index: int in number_steps:
			var weight: float = float(index) / (number_steps - 1)
			var amount: float = number.normalize_value(
				lerpf(number.minimum_value, number.maximum_value, weight)
			)
			found[amount] = number.get_text(amount)
	else:
		NucleusLog.error(
			"%s needs choices for %s." % [get_path(), setting.get_id()], &"SettingsBinding"
		)
	for value: Variant in words:
		if found.has(value):
			found[value] = words[value]
	return found


## Shows the closest choice: another screen may have picked a number between two of them.
func _follow(current: Variant) -> void:
	show_value(current)
	if value() != current and (current is float or current is int):
		var closest: Variant = null
		for index: int in _values.size():
			var option: Variant = _values[index]
			if closest == null or absf(option - current) < absf(closest - current):
				closest = option
		show_value(closest)
	_name_for_readers()


## A screen reader says what the row is, not only its value.
func _name_for_readers() -> void:
	if setting != null:
		var said: String = reader_name if not reader_name.is_empty() else setting.display_name
		accessibility_name = "%s: %s" % [tr(said), tr(text)]


func _on_value_chosen(chosen: Variant) -> void:
	if NucleusSettings.set_value(setting.get_id(), chosen) != OK:
		_follow(NucleusSettings.get_value(setting.get_id(), setting.get_default_value()))
	_name_for_readers()


func _on_setting_changed(id: StringName, current: Variant, _previous: Variant) -> void:
	if id == setting.get_id():
		_follow(current)
