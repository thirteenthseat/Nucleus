class_name NucleusDialogueSpeaker
extends Resource
## How one character looks and sounds in a [NucleusDialogueView].

## The name written in the script.
@export var id: String = ""
## Name on screen, translated. Empty uses the one written.
@export var display_name: String = ""
@export var color: Color = Color.WHITE
@export_range(1.0, 1000.0, 1.0, "or_greater") var characters_per_second: float = 40.0
