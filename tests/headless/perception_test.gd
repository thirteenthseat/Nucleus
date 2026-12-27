extends "res://tests/headless/test_case.gd"
## The rules of noticing, remembering and giving up, without a scene.

const State := NucleusAwareness.State

var _seen: Array[int] = []


func run() -> Dictionary:
	_test_notice_and_lose()
	_test_suspicion_fades()
	_test_search()
	_test_noises()
	_test_step_size()
	_test_reaction_inside_a_change()
	return finish()


func _test_notice_and_lose() -> void:
	var mind: NucleusAwareness = _mind()
	mind.remember(Vector3(3.0, 0.0, 0.0))
	mind.step(0.2, 1.0)
	expect_equal(mind.state, State.UNAWARE, "A glimpse is not enough.")
	mind.step(0.1, 1.0)
	expect_equal(mind.state, State.SUSPICIOUS, "A longer look makes it suspect.")
	mind.step(0.3, 1.0)
	expect_equal(mind.state, State.SUSPICIOUS, "Not sure before its time.")
	mind.step(0.2, 1.0)
	expect_equal(mind.state, State.ALERT, "And then it is sure.")
	mind.step(2.0, 0.0)
	expect_equal(mind.state, State.ALERT, "A short loss does not shake it off.")
	mind.step(0.3, 0.0)
	expect_equal(mind.state, State.SEARCHING, "Then it searches.")
	expect_true(mind.has_position, "Knowing where it was.")
	mind.step(14.8, 0.0)
	expect_equal(mind.state, State.SEARCHING, "For its whole time.")
	mind.step(0.3, 0.0)
	expect_equal(mind.state, State.UNAWARE, "And gives up.")
	expect_false(mind.has_position, "Forgetting the place.")
	expect_equal(_seen, [State.SUSPICIOUS, State.ALERT, State.SEARCHING, State.UNAWARE],
		"Each change is told once.")
	mind = _mind()
	mind.step(1.0, 0.5)
	expect_equal(mind.state, State.SUSPICIOUS, "Half as visible takes twice as long.")
	mind.step(0.5, 0.5)
	expect_equal(mind.state, State.ALERT, "But it gets there.")


func _test_suspicion_fades() -> void:
	var mind: NucleusAwareness = _mind()
	mind.step(0.35, 1.0)
	mind.step(3.0, 0.0)
	expect_equal(mind.state, State.SUSPICIOUS, "It has time to go and look.")
	mind.step(2.5, 0.0)
	expect_equal(mind.state, State.UNAWARE, "Without a search.")
	expect_false(State.SEARCHING in _seen, "It never was sure.")
	mind.step(0.1, 1.0)
	mind.remember(Vector3.ONE)
	mind.step(1.0, 0.0)
	expect_false(mind.has_position, "A glimpse that fades leaves no place either.")


func _test_search() -> void:
	var mind: NucleusAwareness = _searching()
	mind.step(0.3, 1.0)
	expect_equal(mind.state, State.ALERT, "Searching, a short look is enough.")
	mind = _searching()
	mind.give_up()
	expect_equal(mind.state, State.UNAWARE, "The game can end the search.")
	expect_equal(_seen.back(), State.UNAWARE, "And it is told.")
	mind = _searching()
	var told: int = _seen.size()
	mind.reset()
	expect_equal(mind.state, State.UNAWARE, "Reset leaves it as new.")
	expect_equal(_seen.size(), told, "In silence.")


func _test_noises() -> void:
	var mind: NucleusAwareness = _mind()
	mind.add(0.01)
	expect_equal(mind.state, State.SUSPICIOUS, "Any noise makes it look.")
	mind.step(3.0, 0.0)
	expect_equal(mind.state, State.SUSPICIOUS, "Long enough to go there.")
	for step: int in 4:
		mind.add(0.3)
	expect_equal(mind.state, State.ALERT, "Several in a row give her away.")
	mind = _searching()
	mind.step(14.0, 0.0)
	mind.add(0.1)
	expect_equal(mind.state, State.SEARCHING, "A stone does not make it sure.")
	mind.step(10.0, 0.0)
	expect_equal(mind.state, State.SEARCHING, "But the search starts again.")
	mind.make_certain()
	expect_equal(mind.state, State.ALERT, "A companion can make it sure.")


func _test_step_size() -> void:
	for seconds: float in [0.5, 2.0, 5.0, 16.0, 30.0]:
		var once: NucleusAwareness = _mind()
		var often: NucleusAwareness = _mind()
		for mind: NucleusAwareness in [once, often]:
			mind.step(1.0, 1.0)
		once.step(seconds, 0.0)
		for step: int in 100:
			often.step(seconds / 100.0, 0.0)
		expect_equal(once.state, often.state, "The frame rate does not matter at %s s." % seconds)
		expect_float(once.level, often.level, "Nor for how sure it is.")
	var still: NucleusAwareness = _mind()
	still.step(0.0, 1.0)
	expect_float(still.level, 0.0, "Without time nothing changes.")


func _test_reaction_inside_a_change() -> void:
	var mind: NucleusAwareness = _mind()
	mind.step(1.0, 1.0)
	# Weak: the signal would keep alive the object that owns it.
	var holder: WeakRef = weakref(mind)
	mind.state_changed.connect(func(current: State, _previous: State) -> void:
		if current == State.SEARCHING:
			(holder.get_ref() as NucleusAwareness).give_up())
	mind.step(5.0, 0.0)
	expect_equal(mind.state, State.UNAWARE, "Giving up inside the signal is respected.")
	expect_equal(_seen.count(State.UNAWARE), 1, "And told once.")


func _searching() -> NucleusAwareness:
	var mind: NucleusAwareness = _mind()
	mind.step(1.0, 1.0)
	mind.step(2.3, 0.0)
	expect_equal(mind.state, State.SEARCHING, "It starts by searching.")
	return mind


func _mind() -> NucleusAwareness:
	_seen = []
	var mind := NucleusAwareness.new()
	mind.state_changed.connect(func(current: State, _previous: State) -> void:
		_seen.append(current))
	return mind
