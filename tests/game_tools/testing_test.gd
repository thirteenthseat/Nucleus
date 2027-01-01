extends NucleusTestCase
## The helpers that the tests of a game use.


func test_different_kinds_are_only_different() -> void:
	var other := Other.new()
	other.equal(1, "1", "A number and a text")
	other.equal(null, 0, "Nothing and zero")
	equal(other.problems.size(), 2, "Both are told")
	equal(1, 1.0, "Numbers are numbers")
	equal(&"a", "a", "And texts, texts")


func test_waiting_ends() -> void:
	check(await until(func() -> bool: return true), "At once")
	check(not await until(func() -> bool: return false, 0.05), "Or it says that it did not come")


func test_the_progress_is_protected() -> void:
	check(NucleusSave.is_rehearsing() and NucleusSettings.is_rehearsing(), "Nothing is real here")


func test_each_test_begins_clean() -> void:
	check(NucleusSave.list_slots().is_empty(), "No saves of another test")
	NucleusSave.save_manual("mine", {})


func test_each_test_begins_clean_again() -> void:
	check(NucleusSave.list_slots().is_empty(), "Whatever the order")
	NucleusSave.save_manual("mine", {})


func test_a_sheet_has_every_picture() -> void:
	var pictures: Array[Image] = []
	for color: Color in [Color.RED, Color.GREEN, Color.BLUE]:
		var picture: Image = Image.create_empty(40, 20, false, Image.FORMAT_RGBA8)
		picture.fill(color)
		pictures.append(picture)
	var sheet: Image = NucleusCaptureRunner.build_sheet(pictures, 20)
	equal(sheet.get_size(), Vector2i(40, 20), "Two by two")
	check(sheet.get_pixel(5, 5).is_equal_approx(Color.RED), "The first")
	check(sheet.get_pixel(25, 5).is_equal_approx(Color.GREEN), "The second")
	check(sheet.get_pixel(5, 15).is_equal_approx(Color.BLUE), "The third, below")
	equal(pictures[0].get_size(), Vector2i(40, 20), "The pictures stay as they were")
	check(NucleusCaptureRunner.build_sheet([] as Array[Image], 20) == null, "Nothing of nothing")


class Other extends NucleusTestCase:
	pass
