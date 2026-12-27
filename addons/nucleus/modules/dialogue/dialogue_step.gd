@tool
class_name NucleusDialogueStep
extends RefCounted
## One written line of a [NucleusDialogue]. The parser fills it and nobody changes it.

enum Kind {
	## Somebody speaks, or the narrator.
	LINE,
	## An answer to choose.
	CHOICE,
	## Remembers or forgets a fact.
	FACT,
	## Tells the game.
	EVENT,
	## Goes to another part, or ends.
	JUMP,
}

var kind: Kind = Kind.LINE
var line_number: int = 0
## As written. Empty is the narrator.
var speaker: String = ""
var text: String = ""
## Translation key, or empty to translate by the text.
var key: String = ""
## Fact -> value it must have. All of them.
var conditions: Dictionary[StringName, bool] = {}
## Part it leads to. Empty goes on below.
var target: StringName = &""
## Name of the fact or of the event.
var name: StringName = &""
## Value of the fact.
var value: bool = true
## What follows the name of the event.
var arguments: String = ""
