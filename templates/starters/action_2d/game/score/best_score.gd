class_name BestScore
extends RefCounted
## The best score ever, kept in one manual slot of NucleusSave.

const DEFAULT_SLOT := "records"
const KEY := "best_score"

var value: int = 0
## Last write result; anything but OK means the record lives only in this session.
var error: Error = OK

var _slot: String


func _init(slot: String = DEFAULT_SLOT) -> void:
	_slot = slot
	var result: NucleusSaveResult = NucleusSave.load_manual(_slot)
	if result.succeeded():
		var stored: Variant = result.document.payload.get(KEY, 0)
		value = maxi(int(stored), 0) if stored is int else 0
	elif result.error != ERR_FILE_NOT_FOUND:
		push_warning("Best score not read: " + error_string(result.error))


## Keeps the score if it beats the record. True when it does.
func submit(score: int) -> bool:
	if score <= value:
		return false
	value = score
	error = NucleusSave.save_manual(_slot, {KEY: value}).error
	if error != OK:
		push_warning("Best score not saved: " + error_string(error))
	return true
