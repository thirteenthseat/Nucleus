@tool
class_name NucleusDialogueFormatLoader
extends ResourceFormatLoader
## Lets Godot open `.talk` scripts as [NucleusDialogue]. Godot registers it by itself.

const EXTENSION := "talk"


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray([EXTENSION])


func _handles_type(type: StringName) -> bool:
	return type == &"Resource"


func _get_resource_type(path: String) -> String:
	return "Resource" if path.get_extension().to_lower() == EXTENSION else ""


func _get_resource_script_class(path: String) -> String:
	return "NucleusDialogue" if path.get_extension().to_lower() == EXTENSION else ""


func _load(path: String, original: String, _threads: bool, _cache: int) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var dialogue: NucleusDialogue = NucleusDialogue.parse(file.get_as_text(), original)
	for error: String in dialogue.errors:
		NucleusLog.error(error, &"Dialogue")
	return dialogue
