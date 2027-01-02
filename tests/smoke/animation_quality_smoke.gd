extends Node3D
## Two equal characters, one of them saving: the events have to fall on the same frames.
## Run it with --fixed-fps 60: without a window the frames are too short for anything to happen.

const Quality := NucleusAnimationQualityProfile3D.Quality


class Actor:
	extends Node3D
	## Name and frame of each event.
	var events: Array[String] = []
	var frame: int = 0
	var poses: int = 0
	var player := AnimationPlayer.new()
	var tree: AnimationTree
	var controller: NucleusAnimationQualityController3D

	func say(event: String) -> void:
		events.append("%s@%d" % [event, frame])


var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_tree_steps_and_hits()
	await _test_player_steps_and_hits()
	await _test_state_machine()
	await _test_physics_and_returns()
	await _test_it_saves_poses()
	await _test_no_time_is_lost()
	await _test_who_cannot_wait()
	await _test_distance_and_zoom()
	await _test_off_screen()
	print("Nucleus animation quality smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_tree_steps_and_hits() -> void:
	var pair := await _pair(true)
	await _play(pair, 50)

	for actor: Actor in pair:
		actor.tree.set("parameters/Attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

	await _play(pair, 40)

	pair[1].controller.wake()

	for actor: Actor in pair:
		actor.tree.set("parameters/Speed/scale", 1.6)

	await _play(pair, 60)
	_expect_same(pair, "Tree")
	_expect("hit" in " ".join(pair[1].events), true, "The hit was played")
	_end(pair)


func _test_player_steps_and_hits() -> void:
	var pair := await _pair(false)
	await _play(pair, 50)

	for actor: Actor in pair:
		actor.player.play(&"attack")

	await _play(pair, 50)

	for actor: Actor in pair:
		actor.player.play(&"walk", -1, 1.7)

	await _play(pair, 60)
	_expect_same(pair, "Player")
	_expect("finished" in " ".join(pair[1].events), true, "The end of a clip is an event too")
	_end(pair)


func _test_state_machine() -> void:
	var pair := await _pair(true)
	await _play(pair, 31)

	for actor: Actor in pair:
		var travel := NucleusAnimationTreeStateEffect.new()
		travel.animation_tree = actor.tree
		travel.playback_parameter = &"parameters/Move/playback"
		travel.target_state = &"Jump"
		_expect(travel.apply({}), OK, "The state changes")
		travel.free()

	await _play(pair, 40)

	for actor: Actor in pair:
		actor.tree.set("parameters/Move/conditions/landed", true)

	await _play(pair, 50)
	_expect_same(pair, "State machine")
	_expect("jump" in " ".join(pair[1].events), true, "The jump was played")
	_end(pair)


## The physics callback, and a hit that goes back to the loop by itself.
func _test_physics_and_returns() -> void:
	var pair := await _pair(true)

	for actor: Actor in pair:
		actor.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS

	pair[1].controller.apply_now()
	_expect(pair[1].tree.is_physics_processing_internal(), false, "The mode may change too")

	for turn: int in 4:
		await _play(pair, 23 + turn * 5)

		for actor: Actor in pair:
			actor.tree.set(
				"parameters/Attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
			)

	await _play(pair, 70)
	_expect_same(pair, "Physics")
	_end(pair)


func _test_it_saves_poses() -> void:
	var pair := await _pair(true)
	await _play(pair, 20)
	pair[0].poses = 0
	pair[1].poses = 0
	await _play(pair, 120)
	_expect(pair[1].poses < pair[0].poses * 0.5, true,
		"Less than half of the poses: %d of %d" % [pair[1].poses, pair[0].poses])
	_end(pair)


func _test_no_time_is_lost() -> void:
	var pair := await _pair(false)

	for turn: int in 12:
		pair[1].controller.quality = [Quality.MINIMAL, Quality.REDUCED, Quality.FULL][turn % 3]
		await _play(pair, 7)

	pair[1].controller.quality = Quality.FULL
	await _play(pair, 1)
	var lost := (
		pair[0].player.current_animation_position - pair[1].player.current_animation_position
	)
	_expect(absf(lost) < 0.001, true, "Changing of quality loses no time: %s" % lost)
	_expect(pair[1].player.is_processing_internal(), true, "And gives back the work")
	_end(pair)


func _test_who_cannot_wait() -> void:
	var pair := await _pair(false)
	var mixer := pair[1].player
	pair[1].controller.quality = Quality.FULL
	mixer.root_motion_track = ^"Skeleton3D:Hips"
	pair[1].controller.quality = Quality.MINIMAL
	_expect(mixer.is_processing_internal(), true, "Root motion needs every pose")
	pair[1].controller.quality = Quality.FULL
	mixer.root_motion_track = ^""
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	pair[1].controller.apply_now()
	var place := mixer.current_animation_position
	pair[1].controller.quality = Quality.MINIMAL
	await _frames(10)
	_expect(mixer.current_animation_position, place, "What the game advances is left to the game")
	_end(pair)


func _test_distance_and_zoom() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var auto := _auto()
	var controller := auto.controller
	auto._on_seen()

	for step: Array in [
		[5.0, Quality.FULL, "Close, everything"],
		[15.5, Quality.FULL, "At the limit it does not change yet"],
		[20.0, Quality.REDUCED, "Further, less"],
		[15.5, Quality.REDUCED, "Nor does it come back at the limit"],
		[14.0, Quality.FULL, "Closer it does"],
		[60.0, Quality.MINIMAL, "Far, the minimum"],
	]:
		auto.position.z = -step[0]
		auto.refresh()
		_expect(controller.quality, step[1], step[2])

	camera.fov = 10.0
	auto.refresh()
	_expect(controller.quality, Quality.FULL, "With a telescope it is close")
	camera.fov = 75.0
	var second := Camera3D.new()
	add_child(second)
	second.position.z = -58.0
	auto.cameras = [camera, second]
	auto.refresh()
	_expect(controller.quality, Quality.FULL, "The nearest of two players counts")
	auto.cameras = []
	auto.keep_full = true
	_expect(controller.quality, Quality.FULL, "A boss is always full")
	auto.get_parent().free()
	camera.free()
	second.free()


func _test_off_screen() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var auto := _auto()
	auto.position.z = -5.0
	auto.off_screen_delay = 0.2
	auto.check_interval = 0.05
	auto._on_seen()
	# Without a window nobody is ever drawn, so the notifier is played by hand.
	auto._on_unseen()
	auto.refresh()
	_expect(auto.controller.quality, Quality.FULL, "Out of the screen, it waits a bit")
	var start := Time.get_ticks_msec()

	while auto.controller.quality == Quality.FULL and Time.get_ticks_msec() - start < 5000:
		await _frames(1)

	_expect(auto.controller.quality, Quality.MINIMAL, "And then it saves")
	auto._on_seen()
	_expect(auto.controller.quality, Quality.FULL, "Seen again, it does not wait")
	auto.get_parent().free()
	camera.free()


func _auto() -> NucleusAnimationAutoQuality3D:
	var body := Node3D.new()
	var auto := NucleusAnimationAutoQuality3D.new()
	auto.controller = NucleusAnimationQualityController3D.new()
	body.add_child(auto.controller)
	body.add_child(auto)
	add_child(body)
	return auto


func _pair(has_tree: bool) -> Array[Actor]:
	var pair: Array[Actor] = [_actor(has_tree), _actor(has_tree)]
	var controller := NucleusAnimationQualityController3D.new()
	controller.quality_profile = NucleusAnimationQualityProfile3D.new()
	controller.quality_profile.minimal_update_hz = 8.0
	controller.allow_pose_throttling = true
	controller.animation_tree = pair[1].tree
	controller.animation_player = pair[1].player
	pair[1].controller = controller
	pair[1].add_child(controller)
	await _play(pair, 3)
	controller.quality = Quality.MINIMAL
	return pair


func _actor(has_tree: bool) -> Actor:
	var actor := Actor.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"walk", _clip(0.8, [0.13, 0.52], "step", true))
	library.add_animation(&"attack", _clip(0.5, [0.21], "hit", false))
	library.add_animation(&"jump", _clip(0.45, [0.3], "jump", false))
	actor.player.add_animation_library(&"", library)
	actor.add_child(actor.player)
	add_child(actor)
	actor.player.animation_finished.connect(
		func(_clip: StringName) -> void: actor.say("finished")
	)
	actor.player.mixer_applied.connect(func() -> void: actor.poses += 1)

	if not has_tree:
		actor.player.play(&"walk")
		return actor

	actor.tree = AnimationTree.new()
	actor.tree.tree_root = _graph()
	actor.add_child(actor.tree)
	actor.tree.anim_player = actor.tree.get_path_to(actor.player)
	actor.tree.mixer_applied.connect(func() -> void: actor.poses += 1)
	actor.tree.active = true
	return actor


func _graph() -> AnimationNodeBlendTree:
	var move := AnimationNodeStateMachine.new()
	move.add_node(&"Walk", _node(&"walk"))
	move.add_node(&"Jump", _node(&"jump"))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	move.add_transition(&"Start", &"Walk", start)
	move.add_transition(&"Walk", &"Jump", AnimationNodeStateMachineTransition.new())
	var land := AnimationNodeStateMachineTransition.new()
	land.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	land.advance_condition = &"landed"
	move.add_transition(&"Jump", &"Walk", land)
	var graph := AnimationNodeBlendTree.new()
	graph.add_node(&"Move", move)
	graph.add_node(&"Swing", _node(&"attack"))
	graph.add_node(&"Attack", AnimationNodeOneShot.new())
	graph.add_node(&"Speed", AnimationNodeTimeScale.new())
	graph.connect_node(&"Attack", 0, &"Move")
	graph.connect_node(&"Attack", 1, &"Swing")
	graph.connect_node(&"Speed", 0, &"Attack")
	graph.connect_node(&"output", 0, &"Speed")
	return graph


func _node(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


func _clip(length: float, events: Array, event: String, is_loop: bool) -> Animation:
	var clip := Animation.new()
	clip.length = length
	clip.loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE
	var track := clip.add_track(Animation.TYPE_METHOD)
	clip.track_set_path(track, ^".")

	for time: float in events:
		clip.track_insert_key(track, time, {"method": &"say", "args": [event]})

	return clip


func _play(pair: Array[Actor], count: int) -> void:
	for step: int in count:
		await get_tree().process_frame
		pair[0].frame += 1
		pair[1].frame += 1


func _frames(count: int) -> void:
	for step: int in count:
		await get_tree().process_frame


func _end(pair: Array[Actor]) -> void:
	pair[0].free()
	pair[1].free()


func _expect_same(pair: Array[Actor], message: String) -> void:
	_expect(pair[0].events.size() > 3, true, "%s: there are events to compare" % message)
	_expect(pair[1].events, pair[0].events, "%s: each event on its frame" % message)


func _expect(value: Variant, wanted: Variant, message: String) -> void:
	_checks += 1

	if value != wanted:
		_failures += 1
		push_error("%s (expected=%s actual=%s)" % [message, wanted, value])
