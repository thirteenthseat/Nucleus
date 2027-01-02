extends Node3D
## A head that follows a marker, in two skeletons with other names, units and axes.
## Run it with --fixed-fps 60: the speed is measured frame by frame.

const Rig := preload("res://tests/fixtures/humanoid_rig.gd")
const Z_UP := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

var _checks: int = 0
var _failures: int = 0
var _look: NucleusHeadLook3D
var _goal: Marker3D
var _names: Dictionary[String, String]
var _frame: Basis
## Final pose of each bone in the world, and how much the head turned in the worst frame.
var _solved: Dictionary[String, Transform3D] = {}
var _last_way := Vector3.ZERO
var _last_step: float = 0.0
var _fastest: float = 0.0
var _jerk: float = 0.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for names: Dictionary[String, String] in [Rig.UNREAL, Rig.MIXAMO]:
		_stage(names)
		await _test_it_looks()
		await _test_limits()
		await _test_behind()
		await _test_calm()
		await _test_clip_and_body_move()
		await _test_it_goes_back()
		await _test_off_and_on()
		_look.get_skeleton().free()
		_goal.free()

	print("Nucleus head look smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_it_looks() -> void:
	for place: Vector3 in [
		Vector3(0, 1.7, -3), Vector3(-2, 1.9, -2), Vector3(1.5, 1.2, -2), Vector3(0.3, 1.8, -0.6),
	]:
		_goal.position = place
		await _frames(90)
		_near(_get_miss(), 0.0, 0.03, "It looks at %s" % place)
		_expect(_look.is_looking(), true, "And says so")
		_near(_look.get_missing_turn(), 0.0, 0.001, "Without turning the body")

	_look.target_offset = Vector3(0, 0.4, 0)
	_goal.position = Vector3(0, 1.3, -2)
	await _frames(90)
	_near(_get_miss(), 0.0, 0.03, "The offset counts")
	_look.target_offset = Vector3.ZERO


func _test_limits() -> void:
	_goal.position = Vector3(-3, 1.7, 0.3)
	await _frames(90)
	_near(_get_side(), _look.maximum_side, 0.03, "The neck stops at its limit")
	_expect(_look.is_looking(), true, "But it goes on looking")
	_expect(_look.get_missing_turn() > 0.3, true, "The body would have to turn to the left")
	_goal.position = Vector3(0.05, 6, -0.3)
	await _frames(90)
	_near(asin(_get_way().y), _look.maximum_up, 0.03, "Nor does it look straight up")
	_goal.position = Vector3(0, -3, -0.8)
	await _frames(90)
	_near(asin(_get_way().y), -_look.maximum_down, 0.03, "Nor straight down")


func _test_behind() -> void:
	_goal.position = Vector3(0, 1.7, 3)
	await _frames(90)
	_expect(_look.is_looking(), false, "Behind, it gives up")
	_near(_get_side(), 0.0, 0.01, "And looks ahead")
	_goal.position = Vector3(0, 1.7, -3)
	_look.maximum_distance = 2.0
	await _frames(60)
	_expect(_look.is_looking(), false, "Too far, neither")
	_look.maximum_distance = 0.0
	await _frames(60)
	_near(_get_miss(), 0.0, 0.03, "Ahead and near, it looks again")
	# It goes round: the head must not go from one shoulder to the other through the back.
	var most := 0.0

	for step: int in 240:
		var angle := step / 240.0 * TAU
		_goal.position = Vector3(-sin(angle) * 2.0, 1.7, -cos(angle) * 2.0)
		await _frames(1)
		most = maxf(most, absf(_get_side()))

	_expect(most < _look.maximum_side + 0.03, true, "All around, within its limits: %s" % most)


func _test_calm() -> void:
	_goal.position = Vector3(-2, 1.7, -1.5)
	await _frames(90)
	_fastest = 0.0
	_jerk = 0.0
	# From one side to the other in one frame.
	_goal.position = Vector3(2, 1.7, -1.5)
	await _frames(8)
	_goal.position = Vector3(-2, 2.5, -1.5)
	await _frames(8)
	_goal.position = Vector3(2, 1.7, -1.5)
	await _frames(90)
	_near(_get_miss(), 0.0, 0.03, "It arrives")
	_expect(_fastest * 60.0 < _look.maximum_speed * 1.05, true,
		"Never faster than its limit: %s" % rad_to_deg(_fastest * 60.0))
	_expect(_jerk < deg_to_rad(2.0), true,
		"Nor does it start at once: %s" % rad_to_deg(_jerk))
	# Overhead, each step of the target is half a turn.
	_goal.position = Vector3(0, 3, 0)
	await _frames(90)
	_fastest = 0.0

	for step: int in 60:
		_goal.position = Vector3(0.05 if step % 2 == 0 else -0.05, 3, -0.02)
		await _frames(1)

	_expect(rad_to_deg(_fastest) < 1.0, true, "Overhead it does not shake: %s" % _fastest)


func _test_clip_and_body_move() -> void:
	var skeleton := _look.get_skeleton()
	_goal.position = Vector3(-1, 1.8, -2)
	var spine := skeleton.find_bone(_names["Spine"])
	var rest := skeleton.get_bone_rest(spine).basis.get_rotation_quaternion()
	var worst := 0.0

	for step: int in 180:
		# The clip sways the torso.
		skeleton.set_bone_pose_rotation(
			spine, rest * Quaternion(Vector3.UP, sin(step * 0.05) * 0.3)
		)
		await _frames(1)

		if step > 60:
			worst = maxf(worst, _get_miss())

	_expect(worst < 0.15, true, "With the torso moving it keeps looking: %s" % worst)
	skeleton.set_bone_pose_rotation(spine, rest)
	skeleton.rotate_y(0.8)
	skeleton.position = Vector3(1, 0, 1)
	_goal.position = skeleton.position + Vector3(-2, 1.7, -2)
	await _frames(90)
	_near(_get_miss(), 0.0, 0.03, "And with the body turned and somewhere else")
	skeleton.rotate_y(-0.8)
	skeleton.position = Vector3.ZERO


func _test_it_goes_back() -> void:
	_goal.position = Vector3(-2, 1.7, -2)
	await _frames(90)
	_fastest = 0.0
	_look.stop()
	await _frames(2)
	_expect(_get_side() > 0.5, true, "It does not let go at once")
	await _frames(120)
	_near(_get_side(), 0.0, 0.002, "It goes back to the clip")
	var other := Marker3D.new()
	add_child(other)
	other.position = Vector3(2, 1.7, -2)
	_look.watch(other)
	await _frames(60)
	other.free()
	await _frames(2)
	_expect(_get_side() < -0.5, true, "If the target is gone, neither")
	await _frames(120)
	_near(_get_side(), 0.0, 0.002, "But it goes back too")
	_look.watch(_goal)


func _test_off_and_on() -> void:
	var controller := NucleusAnimationQualityController3D.new()
	controller.full_only_modifiers = [_look]
	add_child(controller)
	_goal.position = Vector3(-2, 1.7, -2)
	await _frames(90)
	controller.quality = NucleusAnimationQualityProfile3D.Quality.MINIMAL
	_goal.position = Vector3(2, 1.7, -2)
	await _frames(10)
	_fastest = 0.0
	controller.quality = NucleusAnimationQualityProfile3D.Quality.FULL
	await _frames(90)
	_near(_get_miss(), 0.0, 0.03, "Switched off and on, it looks again")
	_expect(rad_to_deg(_fastest * 60.0) < 320.0, true, "And without a jump")
	controller.free()


func _stage(names: Dictionary[String, String]) -> void:
	_names = names
	_solved.clear()
	_last_way = Vector3.ZERO
	var is_plain := names == Rig.UNREAL
	_frame = Basis.IDENTITY if is_plain else Z_UP
	var skeleton := Rig.build(names, is_plain, 1.0 if is_plain else 100.0, _frame)
	add_child(skeleton)
	_goal = Marker3D.new()
	add_child(_goal)
	_look = NucleusHeadLook3D.new()
	_look.target = _goal
	skeleton.add_child(_look)
	skeleton.skeleton_updated.connect(
		func() -> void:
			var head := skeleton.find_bone(_names["Head"])
			_solved["Head"] = skeleton.global_transform * skeleton.get_bone_global_pose(head)
	)


## Where the face points, in the world.
func _get_way() -> Vector3:
	var skeleton := _look.get_skeleton()
	var head := skeleton.find_bone(_names["Head"])
	var pose: Transform3D = _solved.get(
		"Head", skeleton.global_transform * skeleton.get_bone_global_pose(head)
	)
	var rest := skeleton.get_bone_global_rest(head).basis
	return (pose.basis * rest.inverse() * -_frame.z).normalized()


func _get_side() -> float:
	var way := _get_way()
	return atan2(-way.x, -way.z)


func _get_miss() -> float:
	var skeleton := _look.get_skeleton()
	var eyes := _solved["Head"].origin + (
		_solved["Head"].basis.orthonormalized() * _look._eyes
		* skeleton.global_basis.get_scale().x
	)
	return _get_way().angle_to(_goal.position + _look.target_offset - eyes)


func _frames(count: int) -> void:
	for step: int in count:
		await get_tree().process_frame
		var way := _get_way()

		if _last_way != Vector3.ZERO:
			var turned := way.angle_to(_last_way)
			_fastest = maxf(_fastest, turned)
			_jerk = maxf(_jerk, absf(turned - _last_step))
			_last_step = turned

		_last_way = way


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
