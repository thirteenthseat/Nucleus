extends "res://tests/test_case.gd"
## Rules of a run, on the real arena scene: waves, shots, contacts, victory and defeat.

const ARENA := preload("res://game/arena/arena.tscn")
const SLOT := "test_arena"

var _ends: Array[Dictionary] = []


func run() -> Dictionary:
	NucleusSave.delete_slot(SLOT)
	_test_content()
	await _test_arrival()
	await _test_shots()
	await _test_contact()
	await _test_victory()
	await _test_defeat()
	await _test_abandon()
	NucleusSave.delete_slot(SLOT)
	return finish()


func _test_content() -> void:
	var arena := ARENA.instantiate() as Arena
	expect_equal(arena.wave_count(), 3, "There are three waves.")
	var known: Array[StringName] = []
	var used: Array[StringName] = []
	for kind: EnemyDefinition in arena.roster:
		known.append(kind.id)
		var file: String = kind.resource_path.get_file().get_basename()
		expect_equal(String(kind.id), file, "An enemy is called like its file.")
	for wave: NucleusEncounterWave in arena.director.definition.waves:
		for id: StringName in wave.participant_ids:
			expect_true(id in known, "The wave asks for '%s', which has a file." % id)
			used.append(id)
	for id: StringName in known:
		expect_true(id in used, "'%s' appears in some wave." % id)
	arena.free()


func _test_arrival() -> void:
	var arena: Arena = await _open()
	expect_equal(arena.enemies.size(), 6, "The first wave has its enemies.")
	var enemy: Enemy = arena.enemies[0]
	for other: Enemy in arena.enemies:
		expect_true(arena.bounds.has_point(other.position), "Enemies appear inside.")
		expect_true(
			other.position.distance_to(arena.player.position) > 200.0, "And away from the player."
		)
	expect_false(enemy.has_arrived(), "An enemy is announced first.")
	enemy.global_position = arena.player.global_position
	await _steps(3)
	expect_equal(arena.player.hearts_left(), 5, "An announced enemy does not hurt.")
	arena.bullets.spawn(enemy.global_position, Vector2.RIGHT, 1.0)
	await _steps(2)
	expect_equal(enemy.health.value, 2.0, "Nor can it be hurt.")
	free_test_node(arena)


func _test_shots() -> void:
	var arena: Arena = await _open()
	var enemy: Enemy = _bring(arena, 0, Vector2(200.0, 0.0))
	enemy.motor.enabled = false
	Input.action_press(&"look_right")
	await _steps(2)
	expect_equal(arena.bullets.active_count(), 1, "Aiming fires, one shot per cooldown.")
	expect_equal(arena.player.aim, Vector2.RIGHT, "The shot goes where the player aims.")
	await _steps(45)
	Input.action_release(&"look_right")
	expect_false(is_instance_valid(enemy) and enemy in arena.enemies, "Two shots kill a grunt.")
	expect_equal(arena.enemies.size(), 5, "One enemy less.")
	expect_equal(arena.score.total, 10, "Its points are added once.")
	Input.action_press(&"move_left")
	var start: float = arena.player.position.x
	await _steps(10)
	Input.action_release(&"move_left")
	expect_true(arena.player.position.x < start, "The player moves.")
	arena.player.position = arena.bounds.position + Vector2(20.0, 20.0)
	Input.action_press(&"move_left")
	await _steps(20)
	Input.action_release(&"move_left")
	expect_true(arena.bounds.has_point(arena.player.position), "Walls keep the player inside.")
	free_test_node(arena)


func _test_contact() -> void:
	var arena: Arena = await _open()
	_bring(arena, 0, Vector2.ZERO)
	_bring(arena, 1, Vector2(5.0, 0.0))
	await _steps(2)
	expect_equal(arena.player.hearts_left(), 4, "Two enemies at once take one heart.")
	arena.player.receiver.set_invulnerable(false)
	await _steps(1)
	expect_equal(arena.player.hearts_left(), 3, "An enemy still touching hurts again.")
	free_test_node(arena)


func _test_victory() -> void:
	var arena: Arena = await _open()
	var waves: Array[int] = []
	arena.wave_started.connect(func(number: int, _total: int) -> void: waves.append(number))
	var points: int = 0
	for wave: int in arena.wave_count():
		for enemy: Enemy in arena.enemies.duplicate():
			points += enemy.definition.points
			enemy.health.empty()
		await _steps(1)
	expect_equal(waves, [2, 3] as Array[int], "Each cleared wave brings the next.")
	expect_equal(_ends.size(), 1, "The run ends once.")
	if _ends.size() == 1:
		expect_equal(_ends[0]["won"], true, "Clearing the last wave wins.")
		expect_equal(_ends[0]["score"], points + 500, "Hearts left are paid.")
		expect_equal(_ends[0]["record"], true, "It is a record.")
	expect_equal(BestScore.new(SLOT).value, points + 500, "The record is on disk.")
	free_test_node(arena)


func _test_defeat() -> void:
	var arena: Arena = await _open()
	var screen := arena.get_node("Menus/ResultScreen") as ResultScreen
	arena.player.hearts.empty()
	expect_equal(_ends.size(), 1, "Losing every heart ends the run.")
	if _ends.size() == 1:
		expect_equal(_ends[0]["won"], false, "As a defeat.")
		expect_equal(_ends[0]["record"], false, "A worse score is no record.")
	expect_true(screen.visible, "The result is shown.")
	expect_true(screen.again_button.disabled, "Its buttons sleep while the player still fires.")
	Input.action_press(&"primary_action")
	await _steps(5)
	Input.action_release(&"primary_action")
	expect_equal(arena.bullets.active_count(), 0, "Nobody fires after the end.")
	await arena.get_tree().create_timer(ResultScreen.WAKE_SECONDS).timeout
	await next_frame()
	expect_false(screen.again_button.disabled, "Then they wake up.")
	expect_true(screen.again_button.has_focus(), "With the first one focused.")
	free_test_node(arena)


func _test_abandon() -> void:
	NucleusSave.delete_slot(SLOT)
	var arena: Arena = await _open()
	arena.enemies[0].health.empty()
	arena.abandon()
	arena.abandon()
	expect_equal(_ends.size(), 1, "Leaving ends the run once.")
	expect_equal(BestScore.new(SLOT).value, 10, "And keeps what was earned.")
	free_test_node(arena)


func _open() -> Arena:
	_ends.clear()
	var arena := ARENA.instantiate() as Arena
	arena.run_seed = 7
	arena.best = BestScore.new(SLOT)
	arena.run_ended.connect(func(won: bool, score: int, record: bool) -> void:
		_ends.append({"won": won, "score": score, "record": record}))
	attach_test_node(arena)
	await _steps(1)
	return arena


## Ends the warning of one enemy and puts it beside the player.
func _bring(arena: Arena, index: int, offset: Vector2) -> Enemy:
	var enemy: Enemy = arena.enemies[index]
	enemy.arrival.advance(60.0)
	enemy.global_position = arena.player.global_position + offset
	return enemy


func _steps(count: int) -> void:
	for step: int in count:
		await (Engine.get_main_loop() as SceneTree).physics_frame
	await next_frame()
