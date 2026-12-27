extends "res://tests/test_case.gd"
## Points of a run and the record that survives a restart.

const SLOT := "test_records"


func run() -> Dictionary:
	_test_run_score()
	NucleusSave.delete_slot(SLOT)
	_test_best_score()
	NucleusSave.delete_slot(SLOT)
	return finish()


func _test_run_score() -> void:
	var score := RunScore.new()
	var seen: Array[int] = []
	score.changed.connect(func(total: int) -> void: seen.append(total))
	score.add_kill(10)
	score.add_kill(-5)
	expect_equal(score.total, 10, "A kill adds its points and never takes any.")
	expect_equal(score.add_victory(3), 300, "Victory pays for each heart left.")
	expect_equal(score.total, 310, "The bonus joins the total.")
	expect_equal(seen, [10, 310] as Array[int], "Each change is told once.")


func _test_best_score() -> void:
	var best := BestScore.new(SLOT)
	expect_equal(best.value, 0, "There is no record at first.")
	expect_false(best.submit(0), "Zero is no record.")
	expect_true(best.submit(120), "The first score is a record.")
	expect_equal(best.error, OK, "The record is written.")
	expect_false(best.submit(120), "Equalling it is not beating it.")
	expect_false(best.submit(80), "A lower score changes nothing.")
	expect_equal(BestScore.new(SLOT).value, 120, "Another session reads the record.")
