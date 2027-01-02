extends Node3D
## Forearms, jumps between clips and hanging bones, in skeletons with other names, units and axes.
## Run it with --fixed-fps 60.

const Rig := preload("res://tests/fixtures/humanoid_rig.gd")
const Z_UP := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

var _checks: int = 0
var _failures: int = 0
var _solved: Dictionary[String, Transform3D] = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_twist_without_bones()
	await _test_twist_bones()
	await _test_twist_goes_round()
	await _test_jump_is_hidden()
	await _test_jump_with_a_tree()
	await _test_fast_is_not_a_jump()
	await _test_chains_are_found()
	await _test_springs_in_any_units()
	await _test_springs_and_teleport()
	await _test_springs_on_a_train()
	await _test_springs_and_body()
	await _test_springs_rest()
	print("Nucleus natural finish smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_twist_without_bones() -> void:
	for is_plain: bool in [true, false]:
		var skeleton := _body(is_plain)
		var twist := NucleusForearmTwist3D.new()
		skeleton.add_child(twist)
		await _frames(3)
		_expect(twist.get_twist_bone_count(), 0, "This one has no twist bones")
		var names := ["lowerarm_l", "hand_l"] if is_plain else [
			"mixamorig_LeftForeArm", "mixamorig_LeftHand",
		]
		var hand := skeleton.find_bone(names[1])
		var rest := skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(hand, rest * Quaternion(Vector3.UP, 1.2))
		var before := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
		var elbow := skeleton.global_transform * skeleton.get_bone_global_pose(
			skeleton.find_bone(names[0])
		)
		await _frames(3)
		_near(_angle(_solved[names[1]], before), 0.0, 0.001, "The hand does not turn")
		_near(_solved[names[1]].origin.distance_to(before.origin), 0.0, 0.0001, "Nor move")
		_near(_angle(_solved[names[0]], elbow), 0.6, 0.01, "The forearm takes half")
		skeleton.free()


func _test_twist_bones() -> void:
	# One in the chain and another one hanging from the forearm, as some exporters do.
	for is_leaf: bool in [true, false]:
		var skeleton := _body(true)
		var forearm := skeleton.find_bone("lowerarm_l")
		var hand := skeleton.find_bone("hand_l")
		var helper := skeleton.add_bone("lowerarm_twist_01_l")
		var hand_rest := skeleton.get_bone_rest(hand)
		skeleton.set_bone_parent(helper, forearm)
		skeleton.set_bone_rest(helper, Transform3D(Basis(), hand_rest.origin * 0.5))

		if not is_leaf:
			skeleton.set_bone_parent(hand, helper)
			skeleton.set_bone_rest(hand, Transform3D(hand_rest.basis, hand_rest.origin * 0.5))

		skeleton.reset_bone_poses()
		var twist := NucleusForearmTwist3D.new()
		skeleton.add_child(twist)
		await _frames(3)
		_expect(twist.get_twist_bone_count(), 1, "The twist bone is found")
		var rest := skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
		var bend := Quaternion(Vector3.RIGHT, 0.5)
		skeleton.set_bone_pose_rotation(hand, rest * bend * Quaternion(Vector3.UP, 1.2))
		var before := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
		var still := skeleton.global_transform * skeleton.get_bone_global_pose(helper)
		await _frames(3)
		_near(_angle(_solved["lowerarm_twist_01_l"], still), 0.6, 0.05,
			"In the middle of the forearm, half of the turn")
		_near(_angle(_solved["hand_l"], before), 0.0, 0.001, "The hand stays")
		_near(_solved["hand_l"].origin.distance_to(before.origin), 0.0, 0.0001, "In its place")
		skeleton.free()


func _test_twist_goes_round() -> void:
	var skeleton := _body(true)
	skeleton.add_child(NucleusForearmTwist3D.new())
	var hand := skeleton.find_bone("hand_l")
	var rest := skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
	await _frames(3)
	var worst := 0.0
	var last := Transform3D.IDENTITY

	for step: int in 60:
		# Past half a turn and back.
		var turn := PI - 0.25 + sin(step * 0.1) * 0.35
		skeleton.set_bone_pose_rotation(hand, rest * Quaternion(Vector3.UP, turn))
		await _frames(1)

		if step > 2:
			worst = maxf(worst, _angle(_solved["lowerarm_l"], last))

		last = _solved["lowerarm_l"]

	_expect(worst < 0.1, true, "Near half a turn the forearm does not flip: %s" % worst)
	skeleton.free()


func _test_jump_is_hidden() -> void:
	var jumps: Array[float] = []

	for has_smoother: bool in [false, true]:
		var skeleton := _body(true)
		var player := _player(skeleton)
		player.play(&"down")
		await _frames(1)

		if has_smoother:
			_smooth(skeleton, player)

		await _frames(10)
		player.play(&"up")
		var start := _arm(skeleton)
		var last := start
		var worst := 0.0

		for step: int in 40:
			await _frames(1)
			worst = maxf(worst, last.angle_to(_arm(skeleton)))
			last = _arm(skeleton)

		jumps.append(worst)
		_near(last.angle_to(start), 1.4, 0.11, "It ends in the new pose")
		skeleton.free()

	_expect(jumps[0] > 1.3, true, "On its own it jumps: %s" % jumps[0])
	_expect(jumps[1] < 0.35, true, "Smoothed it does not: %s" % jumps[1])


func _test_jump_with_a_tree() -> void:
	var skeleton := _body(true)
	var player := _player(skeleton)
	var graph := AnimationNodeStateMachine.new()

	for clip: StringName in [&"down", &"up"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip, node)

	graph.add_transition(&"down", &"up", AnimationNodeStateMachineTransition.new())
	var tree := AnimationTree.new()
	tree.tree_root = graph
	skeleton.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	playback.start(&"down")
	var smoother := _smooth(skeleton, tree)
	await _frames(20)
	_expect(smoother.is_smoothing(), false, "With one clip there is nothing to hide")
	var last := _arm(skeleton)
	var worst := 0.0
	playback.travel(&"up")

	for step: int in 40:
		await _frames(1)
		worst = maxf(worst, last.angle_to(_arm(skeleton)))
		last = _arm(skeleton)

	_expect(worst < 0.35, true, "A state without blending neither: %s" % worst)
	_expect(smoother.is_smoothing(), false, "And it ends")
	smoother.reset()
	playback.start(&"down")
	await _frames(1)
	smoother.reset()
	await _frames(2)
	_expect(smoother.is_smoothing(), false, "Unless it is asked to forget")
	skeleton.free()


func _test_fast_is_not_a_jump() -> void:
	var skeleton := _body(true)
	var player := _player(skeleton)
	player.play(&"punch")
	var smoother := _smooth(skeleton, player)
	var was_smoothing := false
	var late := 0.0
	var arm := skeleton.find_bone("upperarm_l")

	for step: int in 50:
		await _frames(1)
		was_smoothing = was_smoothing or smoother.is_smoothing()
		late = maxf(late, _arm(skeleton).angle_to(skeleton.get_bone_pose_rotation(arm)))

	_expect(was_smoothing, false, "A blow of 40 degrees per frame is not a jump")
	_near(late, 0.0, 0.002, "So it is not late")
	skeleton.free()


func _test_chains_are_found() -> void:
	var skeleton := _body(true)
	_hang(skeleton, "Head", "hair_back", Vector3(0, 0.1, 0.12), Vector3(0, -0.02, 0.1), 3, 1.0)
	_hang(skeleton, "Head", "Hair.L", Vector3(-0.1, 0.1, 0), Vector3(0, -0.1, 0), 2, 1.0)
	_hang(skeleton, "pelvis", "chair_slot", Vector3(0, 0, 0.1), Vector3(0, 0, 0.1), 2, 1.0)
	_hang(skeleton, "pelvis", "Cola", Vector3(0, 0, 0.1), Vector3(0, 0, 0.1), 3, 1.0)
	var branch := skeleton.add_bone("hair_back_side")
	skeleton.set_bone_parent(branch, skeleton.find_bone("hair_back_1"))
	skeleton.set_bone_rest(branch, Transform3D(Basis(), Vector3(0.1, 0, 0)))
	skeleton.reset_bone_poses()
	var springs := NucleusSpringBones3D.new()
	skeleton.add_child(springs)
	await _frames(3)
	var names: Array[String] = []

	for chain: PackedInt32Array in springs.find_chains():
		names.append("%s:%d" % [skeleton.get_bone_name(chain[0]), chain.size()])

	_expect(names, ["hair_back_0:3", "hair_back_side:1", "Hair.L_0:2"] as Array[String],
		"What hangs is found by its name, with its branches")
	_expect(springs.get_springs().setting_count, 3, "And the native node has it")
	var tail := NucleusSpringBones3D.new()
	tail.roots = [&"Cola_0"]
	skeleton.add_child(tail)
	await _frames(3)
	_expect(tail.find_chains().size(), 1, "The rest is named")
	skeleton.free()


func _test_springs_in_any_units() -> void:
	var swings: Array[Vector3] = []

	for is_plain: bool in [true, false]:
		var skeleton := _body(is_plain)
		var bone_name := "Head" if is_plain else "mixamorig_Head"
		_hang(skeleton, bone_name, "hair", Vector3(0, 0.1, 0.12), Vector3(0, 0, 0.1), 4,
			1.0 if is_plain else 100.0, Basis.IDENTITY if is_plain else Z_UP)
		var springs := NucleusSpringBones3D.new()
		springs.gravity = 0.5
		skeleton.add_child(springs)
		await _frames(60)
		var still := _solved["hair_3"].origin

		for step: int in 12:
			skeleton.position.x += 0.04
			await _frames(1)

		swings.append(still)
		swings.append(_solved["hair_3"].origin - skeleton.position)
		_expect(swings[-1].x < -0.05, true, "The tip is left behind: %s" % swings[-1])
		_expect(still.y < 1.69, true, "And it weighs: %s" % still)
		skeleton.free()

	_near(swings[0].distance_to(swings[2]), 0.0, 0.01, "It hangs the same in metres and in cm")
	_near(swings[1].distance_to(swings[3]), 0.0, 0.02, "And swings the same")


func _test_springs_and_teleport() -> void:
	var skeleton := _body(true)
	_hang(skeleton, "Head", "hair", Vector3(0, 0.1, 0.12), Vector3(0, 0, 0.1), 4, 1.0)
	skeleton.add_child(NucleusSpringBones3D.new())
	await _frames(60)
	var still := _solved["hair_3"].origin
	skeleton.position = Vector3(30, 0, 0)
	var worst := 0.0

	for step: int in 20:
		await _frames(1)
		worst = maxf(worst, (_solved["hair_3"].origin - skeleton.position).distance_to(still))

	_expect(worst < 0.06, true, "A teleport does not whip the hair: %s" % worst)
	skeleton.free()


func _test_springs_on_a_train() -> void:
	var skeleton := _body(true)
	_hang(skeleton, "Head", "hair", Vector3(0, 0.1, 0.12), Vector3(0, 0, 0.1), 4, 1.0)
	var train := Node3D.new()
	add_child(train)
	var springs := NucleusSpringBones3D.new()
	springs.moves_with = train
	skeleton.add_child(springs)
	await _frames(60)
	var still := _solved["hair_3"].origin
	var worst := 0.0

	for step: int in 60:
		train.position.x += 0.4
		skeleton.position.x += 0.4
		await _frames(1)
		worst = maxf(worst, (_solved["hair_3"].origin - skeleton.position).distance_to(still))

	_expect(worst < 0.02, true, "On a train nothing swings: %s" % worst)
	train.free()
	skeleton.free()


func _test_springs_and_body() -> void:
	var inside: Array[float] = []

	for is_avoiding: bool in [false, true]:
		var skeleton := _body(true)
		# A plait that hangs behind the back.
		_hang(skeleton, "Head", "braid", Vector3(0, 0.05, 0.16), Vector3(0, -0.1, 0), 5, 1.0)
		var springs := NucleusSpringBones3D.new()
		springs.avoid_body = is_avoiding
		skeleton.add_child(springs)
		await _frames(40)
		_near(_solved["braid_4"].origin.z, 0.16, 0.02, "Still, nothing pushes it")
		var nearest := INF

		# Running backwards presses it against the back.
		for step: int in 40:
			skeleton.position.z += 0.05
			await _frames(1)
			nearest = minf(nearest, _solved["braid_4"].origin.z - skeleton.position.z)

		inside.append(nearest)
		skeleton.free()

	_expect(inside[0] < 0.05, true, "Without the body it goes through: %s" % inside[0])
	_expect(inside[1] > 0.08, true, "With it, it does not: %s" % inside[1])


func _test_springs_rest() -> void:
	var skeleton := _body(true)
	_hang(skeleton, "Head", "hair", Vector3(0, 0.1, 0.12), Vector3(0, 0, 0.1), 4, 1.0)
	var springs := NucleusSpringBones3D.new()
	skeleton.add_child(springs)
	await _frames(10)
	_expect(springs.get_springs().active, true, "It works")
	springs.wind = Vector3(-2, 0, 0)
	await _frames(40)
	_expect(_solved["hair_3"].origin.x < -0.1, true, "The wind pushes it")
	springs.wind = Vector3.ZERO
	springs.active = false
	await _frames(3)
	_expect(springs.get_springs().active, false, "Switched off, the native node rests too")
	skeleton.position.x += 1.0
	springs.active = true
	await _frames(5)
	_expect(springs.get_springs().active, true, "And comes back")
	var tip := _solved["hair_3"].origin - skeleton.position
	_near(tip.x, 0.0, 0.02, "Without the swing that it had")
	skeleton.free()


func _body(is_plain: bool) -> Skeleton3D:
	var skeleton: Skeleton3D

	if is_plain:
		skeleton = Rig.build(Rig.UNREAL, true)
	else:
		skeleton = Rig.build(Rig.MIXAMO, false, 100.0, Z_UP)

	_solved.clear()
	add_child(skeleton)
	skeleton.skeleton_updated.connect(
		func() -> void:
			for bone: int in skeleton.get_bone_count():
				_solved[skeleton.get_bone_name(bone)] = (
					skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				)
	)
	return skeleton


## [param at] and [param step] in metres and in the axes of the world.
func _hang(
	skeleton: Skeleton3D, from: String, bone_name: String, at: Vector3, step: Vector3, count: int,
	units: float, axes: Basis = Basis.IDENTITY,
) -> void:
	var parent := skeleton.find_bone(from)
	var turn := skeleton.get_bone_global_rest(parent).basis.orthonormalized().transposed()

	for index: int in count:
		var bone := skeleton.add_bone("%s_%d" % [bone_name, index])
		skeleton.set_bone_parent(bone, parent)
		var move := axes * (at if index == 0 else step) * units
		skeleton.set_bone_rest(bone, Transform3D(turn if index == 0 else Basis(), (
			turn * move if index == 0 else move
		)))
		parent = bone

	skeleton.reset_bone_poses()


func _smooth(skeleton: Skeleton3D, mixer: AnimationMixer) -> NucleusPoseSmoother3D:
	var smoother := NucleusPoseSmoother3D.new()
	smoother.mixer = mixer
	skeleton.add_child(smoother)
	return smoother


func _player(skeleton: Skeleton3D) -> AnimationPlayer:
	var library := AnimationLibrary.new()
	library.add_animation(&"down", _clip(skeleton, [0.0, 0.1, 0.0], 1.0))
	library.add_animation(&"up", _clip(skeleton, [1.4, 1.5, 1.4], 1.0))
	library.add_animation(&"punch", _clip(skeleton, [0.0, 0.0, 2.1, 2.1, 0.0], 0.2))
	var player := AnimationPlayer.new()
	player.add_animation_library(&"", library)
	skeleton.add_child(player)
	return player


func _clip(skeleton: Skeleton3D, turns: Array, length: float) -> Animation:
	var clip := Animation.new()
	clip.length = length
	clip.loop_mode = Animation.LOOP_LINEAR
	var track := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, ".:upperarm_l")
	var rest := skeleton.get_bone_rest(skeleton.find_bone("upperarm_l"))

	for key: int in turns.size():
		clip.rotation_track_insert_key(
			track, length * key / (turns.size() - 1.0),
			rest.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, turns[key])
		)

	return clip


func _arm(skeleton: Skeleton3D) -> Quaternion:
	var parent := skeleton.get_bone_parent(skeleton.find_bone("upperarm_l"))
	var above := _solved[skeleton.get_bone_name(parent)].basis.get_rotation_quaternion()
	return above.inverse() * _solved["upperarm_l"].basis.get_rotation_quaternion()


func _angle(first: Transform3D, second: Transform3D) -> float:
	return first.basis.get_rotation_quaternion().angle_to(second.basis.get_rotation_quaternion())


func _frames(count: int) -> void:
	for step: int in count:
		await get_tree().process_frame


func _near(value: float, wanted: float, margin: float, message: String) -> void:
	_checks += 1

	if absf(value - wanted) > margin:
		_failures += 1
		push_error("%s (expected=%s actual=%s)" % [message, wanted, value])


func _expect(value: Variant, wanted: Variant, message: String) -> void:
	_checks += 1

	if value != wanted:
		_failures += 1
		push_error("%s (expected=%s actual=%s)" % [message, wanted, value])
