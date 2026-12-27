class_name NucleusDialogueLine
extends RefCounted
## What is on screen now: a line or an answer. The texts are translated when asked for, so that
## asking again after a change of language is enough.

## As written in the script, for the game to recognize. Empty is the narrator.
var speaker: String = ""

var _step: NucleusDialogueStep
var _values: Dictionary = {}


func _init(step: NucleusDialogueStep, values: Dictionary) -> void:
	_step = step
	_values = values
	speaker = step.speaker


func get_speaker_name() -> String:
	return tr(speaker) if speaker != "" else ""


func get_text() -> String:
	return _translated().format(_values)


## For a RichTextLabel: a `[` inside the data does not format the text.
func get_bbcode() -> String:
	var safe: Dictionary = {}
	for key: Variant in _values:
		safe[key] = str(_values[key]).replace("[", "[lb]")
	return _translated().format(safe)


func _translated() -> String:
	if _step.key == "":
		return tr(_step.text)
	var found: String = tr(_step.key)
	return found if found != _step.key else _step.text
