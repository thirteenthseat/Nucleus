extends NucleusTestCase
## Saves without ceremony, and never over the progress of the player.


func test_a_slot_that_does_not_exist_gives_the_fallback() -> void:
	check(not NucleusSave.has_slot("line"), "Nothing yet")
	equal(NucleusSave.load_data("line", {"nights": 0}), {"nights": 0}, "The fallback")
	equal(NucleusSave.load_data("line"), {}, "Empty without one")


func test_it_gives_back_what_was_saved() -> void:
	var fallback: Dictionary = {"finds": []}
	NucleusSave.load_data("line", fallback)["finds"].append(1)
	equal(fallback, {"finds": []}, "The fallback is not shared")
	NucleusSave.save_manual("line", {"nights": 3, "met": [&"ann"]})
	check(NucleusSave.has_slot("Line"), "The id is normalised")
	equal(NucleusSave.load_data("line"), {"nights": 3, "met": [&"ann"]}, "The same data")


func test_an_unreadable_save_is_kept_aside() -> void:
	var saved: NucleusSaveResult = NucleusSave.save_manual("line", {"nights": 3})
	FileAccess.open(saved.path, FileAccess.WRITE).store_string("broken")
	var told: Array = []
	var listen := func(slot: String, path: String) -> void: told.append_array([slot, path])
	NucleusSave.slot_set_aside.connect(listen)
	equal(NucleusSave.load_data("line", {"nights": 0}), {"nights": 0}, "It begins again")
	NucleusSave.slot_set_aside.disconnect(listen)
	equal(told.size(), 2, "The game can tell the player")
	check(not NucleusSave.has_slot("line"), "The slot is free")
	check(NucleusSave.list_slots().is_empty(), "And what was kept is not a slot")
	var kept: String = String(told[1]).path_join(saved.path.get_file())
	equal(FileAccess.get_file_as_string(kept), "broken", "Not a byte is lost")
	NucleusSave.save_manual("line", {"nights": 1})
	check(FileAccess.file_exists(kept), "Saving again does not touch it")


func test_a_backup_is_used_before_giving_up() -> void:
	NucleusSave.save_manual("line", {"nights": 1})
	var saved: NucleusSaveResult = NucleusSave.save_manual("line", {"nights": 2})
	FileAccess.open(saved.path, FileAccess.WRITE).store_string("broken")
	equal(NucleusSave.load_data("line"), {"nights": 1}, "The one before")


func test_a_rehearsal_does_not_touch_the_player() -> void:
	NucleusSave.end_rehearsal()
	var real: String = NucleusSave.profile.base_directory
	equal(NucleusSave.begin_rehearsal(), OK, "It begins")
	equal(NucleusSave.begin_rehearsal(), ERR_ALREADY_IN_USE, "Only once")
	check(NucleusSave.profile.base_directory != real, "Somewhere else")
	var saved: NucleusSaveResult = NucleusSave.save_manual("rehearsed", {"nights": 1})
	check(saved.succeeded() and FileAccess.file_exists(saved.path), "It saves")
	NucleusSave.end_rehearsal()
	equal(NucleusSave.profile.base_directory, real, "And goes back")
	# Only its own slot: another copy of the game may be saving in the same folder.
	check("rehearsed" not in NucleusSave.list_slots(), "The player does not see it")
	check(not FileAccess.file_exists(saved.path), "What was rehearsed is gone")
	NucleusSave.begin_rehearsal()


func test_a_rehearsal_gives_back_the_preferences() -> void:
	NucleusSettings.end_rehearsal()
	var id: StringName = NucleusSettingIds.AUDIO_MUSIC_VOLUME
	var real: float = NucleusSettings.get_float(id)
	var written: String = FileAccess.get_file_as_string(NucleusSettings.settings_file_path)
	NucleusSettings.begin_rehearsal()
	NucleusSettings.set_value(id, 0.15)
	equal(NucleusSettings.save_now(), OK, "Saving does nothing")
	equal(
		FileAccess.get_file_as_string(NucleusSettings.settings_file_path), written, "The same file"
	)
	NucleusSettings.end_rehearsal()
	near(NucleusSettings.get_float(id), real, "The volume of the player")
	check(not NucleusSettings.is_dirty(), "With nothing left to write")
	NucleusSettings.begin_rehearsal()


## JSON has one kind of number; the signature of the save needs the one that was written.
func test_json_gives_back_the_same_numbers() -> void:
	var data: Dictionary = {
		"whole": 3, "big": 9007199254740993, "less": -4, "real": 2.0, "third": 1.0 / 3.0,
		"tiny": 1.5e-9, "text": "12 and \"13\" \\ 1.0",
		"list": [1, 1.0, [2]], "none": null,
	}
	var odd: Dictionary = {"huge": 1.0e30, "minus": -0.0, "name": &"ann"}
	NucleusSave.save_manual("odd", odd, {}, NucleusSaveTypes.Format.JSON)
	near(NucleusSave.load_data("odd").get("huge", 0.0) / 1.0e30, 1.0, "Even what JSON rounds")
	var saved: NucleusSaveResult = NucleusSave.save_manual(
		"line", data, {}, NucleusSaveTypes.Format.JSON
	)
	check(saved.succeeded() and saved.path.get_extension() == "json", "It is a JSON file")
	var read: Dictionary = NucleusSave.load_data("line")
	for key: String in data:
		equal(typeof(read.get(key)), typeof(data[key]), "The kind of %s" % key)
		equal(read.get(key), data[key], key)
	equal(typeof(read["list"][0]), TYPE_INT, "Inside a list")
	equal(typeof(read["list"][1]), TYPE_FLOAT, "Also the real one")
