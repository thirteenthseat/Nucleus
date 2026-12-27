extends RefCounted
## Whole runs on the real arena, for `nucleus.py sim arena`. "careful" dodges and shoots; "still"
## only shoots, so if it wins the game is too easy. Both aim better than a person.

const ARENA := preload("res://game/arena/arena.tscn")
const SLOT := "simulation"
const STEPS_A_SECOND: int = 60
const LIMIT_SECONDS: int = 180
const STICKS: Dictionary[StringName, Array] = {
	&"move": [&"move_left", &"move_right", &"move_forward", &"move_back"],
	&"aim": [&"look_left", &"look_right", &"look_up", &"look_down"],
}


func strategies() -> Array[StringName]:
	return [&"careful", &"still"]


func play(game_seed: int, strategy: StringName) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	NucleusSave.delete_slot(SLOT)
	var arena := ARENA.instantiate() as Arena
	arena.run_seed = game_seed
	arena.best = BestScore.new(SLOT)
	var end: Dictionary = {}
	arena.run_ended.connect(func(won: bool, score: int, _record: bool) -> void:
		end.assign({"won": won, "score": score}))
	tree.root.add_child(arena)
	var steps: int = 0
	while end.is_empty() and steps < LIMIT_SECONDS * STEPS_A_SECOND:
		await tree.physics_frame
		steps += 1
		var plan: Dictionary[StringName, Vector2] = TestPilot.steer(arena)
		_push(&"move", plan[&"move"] if strategy == &"careful" else Vector2.ZERO)
		_push(&"aim", plan[&"aim"])
	for stick: StringName in STICKS:
		_push(stick, Vector2.ZERO)
	end.merge({"won": false, "score": arena.score.total})
	end["hearts"] = arena.player.hearts_left()
	end["wave"] = mini(arena.director.wave_index + 1, arena.wave_count())
	end["seconds"] = float(steps) / STEPS_A_SECOND
	arena.free()
	# The next run starts on a clean step.
	await tree.physics_frame
	return end


func _push(stick: StringName, amount: Vector2) -> void:
	var sides: Array[float] = [-amount.x, amount.x, -amount.y, amount.y]
	for index: int in sides.size():
		if sides[index] > 0.0:
			Input.action_press(STICKS[stick][index], sides[index])
		else:
			Input.action_release(STICKS[stick][index])
