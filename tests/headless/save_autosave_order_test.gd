extends "res://tests/headless/test_case.gd"
## The date of a file only has seconds: autosaves of the same second must keep their order.

const SLOT := "order"
const FOLDER := "user://save_autosave_order_test"


func run() -> Dictionary:
	var profile := NucleusSaveProfile.new()
	profile.base_directory = FOLDER
	var repository := NucleusSaveRepository.new(profile, NucleusSaveSecurity.new())
	for number: int in 8:
		_save(repository, number)
		expect_equal(_latest(repository), number, "The last autosave is the one that loads.")
	expect_equal(repository.list_autosave_paths(SLOT).size(), 3, "Only the old ones are deleted.")
	# The clock of the computer goes back one hour after this save.
	var newest: String = repository.list_autosave_paths(SLOT)[0]
	var stamp: int = newest.get_file().get_slice(".", 0).trim_prefix("auto_").to_int()
	var ahead: String = newest.replace(str(stamp), str(stamp + 3600000))
	DirAccess.rename_absolute(newest, ahead)
	for number: int in [8, 9, 10, 11]:
		_save(repository, number)
		expect_equal(_latest(repository), number, "Also when the clock goes back.")
	repository.delete_slot(SLOT)
	DirAccess.remove_absolute(FOLDER)
	return finish()


func _save(repository: NucleusSaveRepository, number: int) -> void:
	var document := NucleusSaveDocument.new()
	document.slot_id = SLOT
	document.kind = NucleusSaveTypes.Kind.AUTOSAVE
	document.payload = {"number": number}
	var result: NucleusSaveResult = repository.save_autosave(SLOT, document, 3)
	expect_true(result.succeeded(), "It saves.")


func _latest(repository: NucleusSaveRepository) -> int:
	var result: NucleusSaveResult = repository.load_latest_autosave(SLOT)
	return int(result.document.payload["number"]) if result.succeeded() else -1
