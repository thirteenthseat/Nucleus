class_name NucleusJsonSaveCodec
extends NucleusSaveCodec
## Interoperable JSON codec.
##
## JSON cannot preserve Godot-specific types such as Vector3 or Color. This
## codec rejects unsupported values rather than silently changing them.
##
## JSON reads every number as a float. What was written without a decimal point comes back as an
## int: the integrity check compares exact values.

## Starts the text that stands for an int while JSON parses. A private character of Unicode.
const INT_MARK: String = "\uE000"
## Strings first, so that the digits inside them are left alone.
const TOKENS: String = "\"(?:\\\\.|[^\"\\\\])*\"|-?\\d+(?:\\.\\d+)?(?:[eE][+-]?\\d+)?"


func get_format() -> int:
	return NucleusSaveTypes.Format.JSON


func get_extension() -> String:
	return "json"


## The last digit of a few floats changes, -0.0 loses its sign and StringNames become Strings.
func is_exact() -> bool:
	return false


func encode(document: Dictionary) -> PackedByteArray:
	if not NucleusSaveDataValidator.is_json_compatible(document):
		return PackedByteArray()

	return JSON.stringify(document, "\t", true, true).to_utf8_buffer()


func decode(data: PackedByteArray) -> Dictionary:
	var json := JSON.new()
	var error: Error = json.parse(_mark_ints(data.get_string_from_utf8()))

	if error != OK:
		return {}

	return _restore_ints(json.data) if typeof(json.data) == TYPE_DICTIONARY else {}


func _mark_ints(text: String) -> String:
	var pieces := PackedStringArray()
	var copied: int = 0

	for token: RegExMatch in RegEx.create_from_string(TOKENS).search_all(text):
		if not token.get_string().is_valid_int():
			continue

		pieces.append(text.substr(copied, token.get_start() - copied))
		pieces.append('"%s%s"' % [INT_MARK, token.get_string()])
		copied = token.get_end()

	pieces.append(text.substr(copied))

	return "".join(pieces)


func _restore_ints(value: Variant) -> Variant:
	if value is String:
		var digits: String = (value as String).trim_prefix(INT_MARK)
		return digits.to_int() if digits != value and digits.is_valid_int() else value

	if value is Array:
		return (value as Array).map(_restore_ints)

	if value is Dictionary:
		for key: Variant in value:
			value[key] = _restore_ints(value[key])

	return value
