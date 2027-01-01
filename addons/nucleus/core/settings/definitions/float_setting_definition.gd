class_name NucleusFloatSettingDefinition
extends NucleusSettingDefinition
## Floating-point setting definition with optional clamping metadata.

@export var default_value: float = 0.0

@export_group("Range")
@export var has_range: bool = false
@export var minimum_value: float = 0.0
@export var maximum_value: float = 1.0
@export_range(0.0001, 100000.0, 0.0001, "or_greater")
var step: float = 0.01

@export_group("Presentation")
## What a menu shows: 0.8 is "80 %". For degrees use 1 and "°".
@export var display_scale: float = 100.0
@export var display_suffix: String = " %"
@export_range(0, 4, 1) var display_decimals: int = 0


func get_text(value: float) -> String:
	return String.num(snappedf(value * display_scale, pow(10.0, -display_decimals)),
		display_decimals) + display_suffix


func get_default_value() -> Variant:
	return normalize_value(default_value)


func accepts_value(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT]


func normalize_value(value: Variant) -> Variant:
	if not accepts_value(value):
		return get_default_value()

	var normalized_value: float = float(value)

	if has_range:
		normalized_value = clampf(
			normalized_value,
			minimum_value,
			maximum_value,
		)

	return normalized_value


func get_validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = super.get_validation_errors()

	if has_range and minimum_value > maximum_value:
		errors.append("minimum_value cannot be greater than maximum_value")

	if step <= 0.0:
		errors.append("step must be greater than zero")

	return errors
