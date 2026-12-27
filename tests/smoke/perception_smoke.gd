extends Node
## Two independent consumers with real physics: a 2D guard that sees and a blind 3D creature.

const State := NucleusAwareness.State

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_guard_sees()
	await _test_guard_sees_worse()
	await _test_guard_is_distracted()
	await _test_target_is_freed()
	_test_brain_context()
	await _test_reentry_and_sharing()
	await _test_creature_hears()
	await _test_far_noise()
	await _test_walls_muffle()
	await _test_other_world()
	print("Nucleus perception smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_guard_sees() -> void:
	var stage: Node2D = _stage()
	var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
	var thief: NucleusTargetable = _thief(stage, Vector2(-200.0, 0.0))
	await _steps(90)
	_expect(guard.get_state(), State.UNAWARE, "Nobody sees behind")
	_move(thief, Vector2(200.0, 0.0))
	await _steps(30)
	_expect(guard.get_state(), State.SUSPICIOUS, "In front, first it suspects")
	await _steps(30)
	_expect(guard.get_state(), State.ALERT, "And then it is sure")
	_expect(guard.is_seeing(), true, "It sees her")
	_expect(guard.get_target(), thief, "And knows who she is")
	var wall: Node = _wall_2d(stage, Vector2(100.0, 0.0))
	await _steps(20)
	_expect(guard.is_seeing(), false, "A wall hides her")
	_move(thief, Vector2(200.0, 300.0))
	await _steps(160)
	_expect(guard.get_state(), State.SEARCHING, "It searches")
	_expect(guard.get_last_known_position_2d(), Vector2(200.0, 0.0),
		"Where it saw her, not where she is")
	guard.give_up()
	_expect(guard.get_state(), State.UNAWARE, "Until the game says enough")
	wall.free()
	stage.free()


func _test_guard_sees_worse() -> void:
	var frames: Array[int] = []
	for case: Vector2 in [Vector2(50.0, 1.0), Vector2(400.0, 1.0), Vector2(50.0, 0.3)]:
		var stage: Node2D = _stage()
		var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
		guard.profile = NucleusPerceptionProfile.new()
		guard.profile.sight_distance = 400.0
		var thief: NucleusTargetable = _thief(stage, Vector2(case.x, 0.0))
		thief.visibility = case.y
		var count: int = 0
		while guard.get_state() != State.ALERT and count < 400:
			await _steps(1)
			count += 1
		frames.append(count)
		stage.free()
	_expect(frames[1] > frames[0] * 2, true, "Far away takes longer: %s" % [frames])
	_expect(frames[2] > frames[0] * 2, true, "Crouching too: %s" % [frames])
	_expect(frames.max() < 400, true, "But both end: %s" % [frames])
	var stage: Node2D = _stage()
	var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
	_thief(stage, Vector2(50.0, 0.0)).visibility = 0.0
	await _steps(90)
	_expect(guard.get_state(), State.UNAWARE, "What cannot be seen is not seen")
	stage.free()


func _test_guard_is_distracted() -> void:
	var stage: Node2D = _stage()
	var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
	guard.alert_to_2d(Vector2(10.0, 0.0))
	_expect(guard.get_state(), State.ALERT, "A companion warns it")
	await _steps(150)
	_expect(guard.get_state(), State.SEARCHING, "It searches where it was told")
	var stone: NucleusNoiseEmitter = _emitter(stage, Vector2(0.0, 300.0))
	_expect(stone.make_noise(400.0), 1, "A stone is heard")
	_expect(guard.get_state(), State.SEARCHING, "It does not make it sure")
	_expect(guard.get_last_known_position_2d(), Vector2(0.0, 300.0), "But it goes there")
	var thief: NucleusTargetable = _thief(stage, Vector2(100.0, 0.0))
	await _steps(60)
	stone.make_noise(400.0)
	_expect(guard.get_last_known_position_2d(), Vector2(100.0, 0.0), "Not while it is seeing her")
	thief.get_target_node().free()
	stage.free()


func _test_target_is_freed() -> void:
	var stage: Node2D = _stage()
	var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
	var thief: NucleusTargetable = _thief(stage, Vector2(200.0, 0.0))
	await _steps(60)
	_expect(guard.get_state(), State.ALERT, "Chasing")
	thief.get_target_node().free()
	await _steps(5)
	_expect(guard.get_target(), null, "Who is gone is nobody")
	await _steps(150)
	_expect(guard.get_state(), State.SEARCHING, "The search goes on")
	stage.free()


func _test_brain_context() -> void:
	var stage: Node2D = _stage()
	var guard: NucleusPerception = _guard(stage, Vector2.ZERO)
	var provider := NucleusAIPerceptionContextProvider.new()
	provider.perception = guard
	stage.add_child(provider)
	var told: Array[int] = []
	provider.context_changed.connect(func() -> void: told.append(1))
	var context: Dictionary = {}
	provider.contribute(context)
	_expect(context[&"is_unaware"], true, "The brain knows that it knows nothing")
	_expect(context[&"last_known_position"], null, "And that there is nowhere to go")
	guard.alert_to_2d(Vector2(5.0, 6.0))
	provider.contribute(context)
	_expect(told.size(), 1, "A change asks for a new decision")
	_expect(context[&"is_alert"], true, "The brain knows it is sure")
	_expect(context[&"is_unaware"], false, "And no longer calm")
	_expect(context[&"certainty"], 1.0, "How sure")
	_expect(context[&"last_known_position"], Vector2(5.0, 6.0), "And where to go")
	stage.free()


func _test_reentry_and_sharing() -> void:
	var stage: Node2D = _stage()
	var first: NucleusPerception = _guard(stage, Vector2.ZERO)
	var second: NucleusPerception = _guard(stage, Vector2(0.0, 2000.0))
	first.profile = NucleusPerceptionProfile.new()
	second.profile = first.profile
	first.alert_to_2d(Vector2.ZERO)
	_expect(second.get_state(), State.UNAWARE, "One profile, two minds")
	var body: Node = first.get_parent()
	stage.remove_child(body)
	_expect(first.get_state(), State.UNAWARE, "Out of the tree it forgets")
	var emitter: NucleusNoiseEmitter = _emitter(stage, Vector2(30.0, 0.0))
	_expect(emitter.make_noise(100.0), 0, "And does not hear")
	stage.add_child(body)
	_expect(emitter.make_noise(100.0), 1, "Back in it, it hears again")
	first.enabled = false
	_expect(first.get_state(), State.UNAWARE, "Turned off it forgets")
	_expect(emitter.make_noise(100.0), 0, "And is deaf")
	stage.free()


func _test_creature_hears() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var creature: NucleusPerception = _creature(stage)
	var heard: Array[NucleusNoise] = []
	creature.noise_heard.connect(func(noise: NucleusNoise) -> void: heard.append(noise))
	var feet: NucleusNoiseEmitter = _feet(stage, Vector3(8.0, 1.0, 0.0))
	_expect(feet.make_noise(5.0), 0, "Too far to hear")
	_expect(creature.get_state(), State.UNAWARE, "Nothing happens")
	feet.make_noise(10.0, [&"step"])
	_expect(creature.get_state(), State.SUSPICIOUS, "One step makes it listen")
	_expect(heard.size() == 1 and heard[0].has_tag(&"step"), true, "The game knows what it was")
	_expect(creature.get_last_known_position_3d(), Vector3(8.0, 1.0, 0.0), "And where")
	for step: int in 5:
		await _steps(12)
		feet.make_noise(16.0)
	_expect(creature.get_state(), State.ALERT, "Walking gives her away")
	creature.give_up()
	var own := NucleusNoiseEmitter.new()
	creature.get_parent().add_child(own)
	_expect(own.make_noise(50.0), 0, "It does not hear itself")
	creature.profile.ignored_noise_tags = [&"creature"]
	_expect(feet.make_noise(50.0, [&"creature"]), 0, "Nor what it is told to ignore")
	creature.profile.hearing = 0.0
	_expect(feet.make_noise(50.0), 0, "Deaf is deaf")
	stage.free()


func _test_far_noise() -> void:
	var stage: Node2D = _stage()
	var guard := Node2D.new()
	var perception := NucleusPerception.new()
	perception.profile = NucleusPerceptionProfile.new()
	perception.profile.forget_seconds = 0.2
	perception.profile.suspicion_seconds = 0.5
	guard.add_child(perception)
	stage.add_child(guard)
	var emitter: NucleusNoiseEmitter = _emitter(stage, Vector2(300.0, 0.0))
	emitter.make_noise(400.0)
	for step: int in 120:
		guard.position.x += 2.0
		await _steps(1)
	_expect(perception.get_state(), State.SUSPICIOUS, "On its way it does not forget why")
	await _steps(20)
	_expect(perception.get_state(), State.SUSPICIOUS, "Once there it has time to look")
	await _steps(30)
	_expect(perception.get_state(), State.UNAWARE, "And then it gives up")
	emitter.make_noise(400.0)
	await _steps(70)
	_expect(perception.get_state(), State.UNAWARE, "One that does not go forgets as always")
	emitter.make_noise(400.0)
	for step: int in 70:
		guard.position.x -= 2.0
		await _steps(1)
	_expect(perception.get_state(), State.UNAWARE, "One that walks away too")
	stage.free()


func _test_walls_muffle() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var creature: NucleusPerception = _creature(stage)
	var feet: NucleusNoiseEmitter = _feet(stage, Vector3(8.0, 1.0, 0.0))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.5, 6.0, 6.0)
	wall.add_child(shape)
	wall.position = Vector3(4.0, 1.0, 0.0)
	stage.add_child(wall)
	await _steps(3)
	_expect(feet.make_noise(12.0), 1, "Walls do not count unless asked")
	creature.profile.wall_mask = 1
	_expect(feet.make_noise(12.0), 0, "A wall stops a step")
	_expect(feet.make_noise(20.0), 1, "Not a shot")
	wall.free()
	await _steps(3)
	_expect(feet.make_noise(12.0), 1, "Their own bodies are not walls")
	stage.free()


func _test_other_world() -> void:
	var stage := Node3D.new()
	add_child(stage)
	_creature(stage)
	var view := SubViewport.new()
	view.own_world_3d = true
	add_child(view)
	var inside := Node3D.new()
	view.add_child(inside)
	_expect(_feet(inside, Vector3(1.0, 1.0, 0.0)).make_noise(50.0), 0, "Another world is not heard")
	var flat: Node2D = _stage()
	_expect(_emitter(flat, Vector2.ZERO).make_noise(5000.0), 0, "Nor a 2D noise from 3D")
	flat.free()
	view.free()
	stage.free()


func _stage() -> Node2D:
	var stage := Node2D.new()
	add_child(stage)
	return stage


func _guard(stage: Node2D, at: Vector2) -> NucleusPerception:
	var body: CharacterBody2D = _body_2d(at, 2)
	var agent := NucleusTargetingAgent.new()
	var angle := NucleusTargetAngleFilter2D.new()
	angle.maximum_angle_degrees = 50.0
	agent.add_child(angle)
	agent.add_child(NucleusTargetLineOfSightFilter2D.new())
	body.add_child(agent)
	var eyes := NucleusTargetAreaSensor2D.new()
	eyes.agent = agent
	eyes.collision_mask = 4
	var reach := CollisionShape2D.new()
	reach.shape = CircleShape2D.new()
	(reach.shape as CircleShape2D).radius = 500.0
	eyes.add_child(reach)
	body.add_child(eyes)
	var perception := NucleusPerception.new()
	perception.targeting_agent = agent
	body.add_child(perception)
	stage.add_child(body)
	return perception


func _thief(stage: Node2D, at: Vector2) -> NucleusTargetable:
	var body: CharacterBody2D = _body_2d(at, 4)
	var targetable := NucleusTargetable.new()
	body.add_child(targetable)
	stage.add_child(body)
	return targetable


func _body_2d(at: Vector2, layer: int) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	body.collision_layer = layer
	body.position = at
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	body.add_child(shape)
	return body


func _wall_2d(stage: Node2D, at: Vector2) -> Node:
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(20.0, 200.0)
	wall.add_child(shape)
	wall.position = at
	stage.add_child(wall)
	return wall


func _emitter(stage: Node2D, at: Vector2) -> NucleusNoiseEmitter:
	var place := Node2D.new()
	place.position = at
	var emitter := NucleusNoiseEmitter.new()
	place.add_child(emitter)
	stage.add_child(place)
	return emitter


func _creature(stage: Node3D) -> NucleusPerception:
	var perception := NucleusPerception.new()
	perception.profile = NucleusPerceptionProfile.new()
	_body_3d(stage, Vector3(0.0, 1.0, 0.0)).add_child(perception)
	return perception


func _feet(stage: Node3D, at: Vector3) -> NucleusNoiseEmitter:
	var emitter := NucleusNoiseEmitter.new()
	_body_3d(stage, at).add_child(emitter)
	return emitter


func _body_3d(stage: Node3D, at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	body.add_child(shape)
	body.position = at
	stage.add_child(body)
	return body


func _move(thief: NucleusTargetable, at: Vector2) -> void:
	(thief.get_target_node() as Node2D).position = at


func _steps(count: int) -> void:
	for step: int in count:
		await get_tree().physics_frame


func _expect(found: Variant, wanted: Variant, what: String) -> void:
	_checks += 1
	if found != wanted:
		_failures += 1
		push_error("%s: expected %s, found %s" % [what, wanted, found])
