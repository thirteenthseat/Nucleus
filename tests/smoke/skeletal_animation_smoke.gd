extends Node3D
## Feet on a slope, a step and a lift, and a hand on what the other hand carries, with physics.

const Rig := preload("res://tests/fixtures/humanoid_rig.gd")
const SIDES: Array[String] = ["l", "r"]

var _checks: int = 0
var _failures: int = 0
var _solved: Dictionary[String, Transform3D] = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_flat_changes_nothing()
	await _test_slope()
	await _test_step()
	await _test_too_steep_and_air()
	await _test_body_moves_and_turns()
	await _test_lift()
	await _test_switch_off()
	await _test_hand()
	await _test_hand_on_carried()
	await _test_hand_target_is_freed()
	print("Nucleus skeletal animation smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_flat_changes_nothing() -> void:
	var feet := _stage([_box(Vector3(0, -0.5, 0))])
	await _frames(40)
	_near(_solved["foot_l"].origin.y, 0.09, 0.005, "On the flat the ankle stays")
	_near(feet.get_hip_offset(), 0.0, 0.005, "And the hips")
	_expect(feet.is_planted(0) and feet.is_planted(1), true, "Both feet hold the floor")
	_end(feet)


func _test_slope() -> void:
	# The foot on the right is lower.
	var ground := _box(Vector3.ZERO, Vector3(0, 0, -0.3))
	ground.position = -ground.basis.y * 0.5
	var feet := _stage([ground])
	await _frames(60)

	for side: int in 2:
		var ankle := _solved["foot_" + SIDES[side]]
		var wanted := ankle.origin.x * tan(-0.3) + 0.09
		_near(ankle.origin.y, wanted, 0.015, "On a slope foot %d is at its height" % side)
		var rest := Basis(Quaternion(Vector3.UP, Vector3.FORWARD))
		var tilt := ankle.basis.orthonormalized() * rest.inverse()
		_near((tilt * Vector3.UP).angle_to(ground.basis.y), 0.0, 0.05, "And its sole lies on it")

	_expect(feet.get_hip_offset() < -0.01, true, "The hips go down for the lower one")
	_end(feet)


func _test_step() -> void:
	var step := _box(Vector3(5.0, -0.3, 0))
	var feet := _stage([_box(Vector3(0, -0.5, 0)), step])
	await _frames(60)
	_near(_solved["foot_r"].origin.y, 0.29, 0.015, "One foot goes up to the step")
	_near(_solved["foot_l"].origin.y, 0.09, 0.015, "The other one stays down")
	_expect(_solved["calf_r"].origin.z < -0.05, true, "The knee bends ahead")
	_end(feet)


func _test_too_steep_and_air() -> void:
	var ground := _box(Vector3.ZERO, Vector3(0, 0, -1.0))
	ground.position = -ground.basis.y * 0.5
	var feet := _stage([ground])
	await _frames(40)
	_near(_solved["foot_r"].origin.y, 0.09, 0.01, "A wall is not ground")
	_end(feet)
	feet = _stage([_box(Vector3(5.0, -0.3, 0)), _box(Vector3(0, -0.5, 0))])
	await _frames(40)
	feet.grounded = false
	await _frames(40)
	_near(_solved["foot_r"].origin.y, 0.09, 0.005, "In the air the clip rules")
	_expect(feet.is_planted(0), false, "And nothing is held")
	_end(feet)


func _test_body_moves_and_turns() -> void:
	var feet := _stage([_box(Vector3(0, -0.5, 0))])
	await _frames(20)
	var held := _solved["foot_l"].origin
	var skeleton := feet.get_skeleton()
	skeleton.position.x += 0.1
	await _frames(20)
	_near(_solved["foot_l"].origin.distance_to(held), 0.0, 0.01, "The body moves, the foot holds")
	skeleton.position.x += 0.3
	await _frames(20)
	_expect(feet.is_planted(0), false, "Too far, it lets go")
	skeleton.position.x += 10.0
	await _frames(40)
	_near(_solved["foot_l"].origin.x, skeleton.position.x - 0.1, 0.01, "A jump forgets the floor")
	_end(feet)


func _test_lift() -> void:
	var lift := AnimatableBody3D.new()
	lift.sync_to_physics = false
	_shape(lift)
	lift.position.y = -0.5
	var feet := _stage([lift])
	await _frames(30)
	var skeleton := feet.get_skeleton()

	for step: int in 40:
		lift.position += Vector3(0.02, 0.01, 0)
		skeleton.position += Vector3(0.02, 0.01, 0)
		await _frames(1)

	_expect(feet.is_planted(0), true, "On a lift the feet hold the lift")
	_near(_solved["foot_l"].origin.x, skeleton.position.x - 0.1, 0.03, "They go with it")
	_near(_solved["foot_l"].origin.y, skeleton.position.y + 0.09, 0.03, "Up too")
	_end(feet)


func _test_switch_off() -> void:
	var feet := _stage([_box(Vector3(5.0, -0.3, 0)), _box(Vector3(0, -0.5, 0))])
	await _frames(40)
	feet.active = false
	# Something else has to ask for a new pose.
	feet.get_skeleton().set_bone_pose_rotation(4, Quaternion(Vector3.UP, 0.1))
	await _frames(3)
	_near(_solved["foot_r"].origin.y, 0.09, 0.005, "Off, the IK does not stay behind")
	_expect(_idle_ik(feet), true, "Nor does it cost anything")
	feet.active = true
	await _frames(40)
	_near(_solved["foot_r"].origin.y, 0.29, 0.015, "On again, the foot goes back to the step")
	_end(feet)


func _test_hand() -> void:
	var hand := _stage_hand()
	var goal := Marker3D.new()
	add_child(goal)
	goal.transform = Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(-0.2, 1.3, -0.35))
	var calls: Array[String] = []
	hand.reached.connect(func() -> void: calls.append("reached"))
	hand.released.connect(func() -> void: calls.append("released"))
	await _frames(3)
	var start := _palm(hand).origin
	hand.reach(goal, 0.3)
	await _frames(3)
	_expect(_palm(hand).origin.distance_to(start) < 0.3, true, "It goes little by little")
	await _frames(40)
	_near(_palm(hand).origin.distance_to(goal.position), 0.0, 0.005, "The palm is on the marker")
	_near(
		(_palm(hand).basis.inverse() * goal.basis).get_rotation_quaternion().get_angle(),
		0.0, 0.02, "With its angle",
	)
	_near(hand.get_missing_reach(), 0.0, 0.001, "It was within reach")
	goal.position = Vector3(-0.2, 1.3, -3.0)
	_expect(hand.get_missing_reach() > 1.5, true, "Now it is not")
	hand.release(0.2)
	await _frames(40)
	_near(_palm(hand).origin.distance_to(start), 0.0, 0.005, "And comes back to the clip")
	_expect(_idle_ik(hand), true, "At rest its IK costs nothing")
	_expect(calls, ["reached", "released"] as Array[String], "Each thing is said once")
	goal.free()
	_end(hand)


## Without reading the bone the hand would be one frame behind the weapon.
func _test_hand_on_carried() -> void:
	var hand := _stage_hand()
	var skeleton := hand.get_skeleton()
	var carried := BoneAttachment3D.new()
	carried.bone_name = "hand_r"
	skeleton.add_child(carried)
	var grip := Marker3D.new()
	carried.add_child(grip)
	var arm := skeleton.find_bone("upperarm_r")
	var rest := skeleton.get_bone_rest(arm).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(arm, Quaternion(Vector3.UP, 1.9) * rest)
	await _frames(3)
	grip.global_position = Vector3(-0.1, 1.42, -0.45)
	hand.reach(grip, 0.0)
	await _frames(5)
	var worst := 0.0

	for step: int in 30:
		skeleton.set_bone_pose_rotation(
			arm, Quaternion(Vector3.UP, 1.9 + sin(step * 0.5) * 0.15) * rest
		)
		await _frames(1)
		var goal := _solved["hand_r"] * grip.transform
		worst = maxf(worst, goal.origin.distance_to(_palm(hand).origin))

	_near(worst, 0.0, 0.01, "The hand stays on what the other one shakes")
	_end(hand)


func _test_hand_target_is_freed() -> void:
	var hand := _stage_hand()
	var goal := Marker3D.new()
	add_child(goal)
	goal.position = Vector3(-0.2, 1.3, -0.35)
	hand.reach(goal, 0.0)
	await _frames(5)
	goal.free()
	await _frames(40)
	_near(hand.get_weight(), 0.0, 0.001, "If the target is gone, the hand comes back")
	_end(hand)


func _stage(grounds: Array) -> NucleusFootPlacement3D:
	var stage := Node3D.new()
	add_child(stage)

	for ground: Node in grounds:
		stage.add_child(ground)

	var feet := NucleusFootPlacement3D.new()
	_body(stage).add_child(feet)
	return feet


func _stage_hand() -> NucleusHandReach3D:
	var stage := Node3D.new()
	add_child(stage)
	var hand := NucleusHandReach3D.new()
	_body(stage).add_child(hand)
	return hand


func _body(stage: Node3D) -> Skeleton3D:
	var skeleton := Rig.build(Rig.UNREAL, true)
	stage.add_child(skeleton)
	_solved.clear()
	skeleton.skeleton_updated.connect(
		func() -> void:
			for bone: int in skeleton.get_bone_count():
				_solved[skeleton.get_bone_name(bone)] = (
					skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				)
	)
	return skeleton


func _idle_ik(modifier: SkeletonModifier3D) -> bool:
	var found := modifier.get_skeleton().find_children("*", "TwoBoneIK3D", false, false)
	return found.size() == 1 and not (found[0] as TwoBoneIK3D).active


func _end(modifier: SkeletonModifier3D) -> void:
	modifier.get_skeleton().get_parent().free()


func _palm(hand: NucleusHandReach3D) -> Transform3D:
	var skeleton := hand.get_skeleton()
	# At rest nothing is solved, so the skeleton does not say that it was updated.
	var clip := skeleton.global_transform * skeleton.get_bone_global_pose(
		skeleton.find_bone("hand_l")
	)
	return _solved.get("hand_l", clip) * hand._palm


func _box(at: Vector3, turn: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	_shape(body)
	body.position = at
	body.rotation = turn
	return body


func _shape(body: CollisionObject3D) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	shape.shape = box
	body.add_child(shape)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().physics_frame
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
