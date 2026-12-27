@tool
class_name NucleusDialogue
extends Resource
## A conversation written as a `.talk` script. Assign the file in the inspector or load() it.
## [NucleusDialoguePlayer] carries it. The format is in docs/modules/dialogue.md.

const ENDINGS: Array[StringName] = [&"fin", &"end"]

## What is wrong, with file and line. A script with errors does not start.
@export_custom(PROPERTY_HINT_NONE, "", PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY)
var errors := PackedStringArray()
## Part -> its steps, in the order written.
var sections: Dictionary[StringName, Array] = {}


## `path` only names the script in the errors.
static func parse(source: String, path: String = "dialogue") -> NucleusDialogue:
	return NucleusDialogueParser.parse(source, path)


func has_section(section: StringName) -> bool:
	return sections.has(section)


## Texts for Godot's template: source, context, plural and comment.
func get_translation_entries() -> Array[PackedStringArray]:
	var entries: Array[PackedStringArray] = []
	var known: Dictionary[String, bool] = {}
	for steps: Array in sections.values():
		for step: NucleusDialogueStep in steps:
			if step.kind not in [NucleusDialogueStep.Kind.LINE, NucleusDialogueStep.Kind.CHOICE]:
				continue
			for pair: Array in [[step.speaker, ""],
					[step.key, step.text] if step.key != "" else [step.text, step.speaker]]:
				if pair[0] != "" and not known.has(pair[0]):
					known[pair[0]] = true
					entries.append(PackedStringArray([pair[0], "", "", pair[1]]))
	return entries
