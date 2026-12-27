class_name NucleusDialogueMemory
extends Resource
## What the conversations remember, yes or no. Several players can share one, and the game can
## write in it too, such as `tiene_llave`. It lives as long as somebody uses it: call clear() for
## a new game.

signal fact_changed(fact: StringName, value: bool)

const VERSION: int = 1

var _facts: Dictionary[StringName, bool] = {}


func knows(fact: StringName) -> bool:
	return _facts.has(fact)


func set_fact(fact: StringName, value: bool = true) -> void:
	if fact == &"" or knows(fact) == value:
		return
	if value:
		_facts[fact] = true
	else:
		_facts.erase(fact)
	fact_changed.emit(fact, value)


## Forgets everything without telling anyone.
func clear() -> void:
	_facts.clear()


## For NucleusSaveSession.register_participant() or any other save.
func capture_state() -> Dictionary:
	var facts: Array[String] = []
	for fact: StringName in _facts:
		facts.append(String(fact))
	return {"version": VERSION, "facts": facts}


## Replaces what it remembers, without telling anyone. A bad snapshot changes nothing.
func restore_state(snapshot: Variant) -> Error:
	if not snapshot is Dictionary or snapshot.get("version", 0) != VERSION:
		return ERR_FILE_UNRECOGNIZED
	if not snapshot.get("facts") is Array:
		return ERR_INVALID_DATA
	var restored: Dictionary[StringName, bool] = {}
	for fact: Variant in snapshot["facts"]:
		if not (fact is String or fact is StringName):
			return ERR_INVALID_DATA
		restored[StringName(fact)] = true
	_facts = restored
	return OK
