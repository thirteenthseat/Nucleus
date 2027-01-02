@tool
class_name NucleusFootPlacement3D
extends SkeletonModifier3D
## Rests the feet of an animated biped on slopes, steps and moving floors, without sliding.
##
## Child of the Skeleton3D. It reads the animated pose, lowers the hips, aims a native
## TwoBoneIK3D at the ground and tilts the soles. Only the look changes, never the collision.
## The floor of the model is the origin of its skeleton.

signal foot_planted(side: int, at: Vector3)

const LEFT: int = 0
const RIGHT: int = 1
const _SIDES: Array[String] = ["Left", "Right"]
## Share of the leg from the ankle to the ball of the foot, for rigs without toes.
const _BALL_REACH: float = 0.14
const _TELEPORT: float = 2.0
const _STRAIGHT: float = 0.985


class Foot:
	var upper: int
	var lower: int
	var ankle: int
	## Point of the sole that holds the floor, seen from the ankle bone.
	var ball := Vector3.ZERO
	var ankle_height: float
	var ball_height: float
	var target := Node3D.new()
	var pole := Node3D.new()
	## Ground under the foot, smoothed, in the space of what holds it.
	var support_id: int = 0
	var support_point := Vector3.ZERO
	var has_ground: bool = false
	var normal := Vector3.UP
	var is_planted: bool = false
	var may_plant: bool = true
	var anchor := Vector3.ZERO
	var anchor_heading := Vector3.FORWARD
	## What the animated foot is moved and turned to stay where it was planted.
	var slip := Vector3.ZERO
	var turn: float = 0.0
	var solved_basis := Basis.IDENTITY


## Its floor state decides when the feet look for ground, and the rays ignore it.
@export var body: CharacterBody3D:
	set(value):
		body = value
		update_configuration_warnings()
## Only for the bones whose names are not recognized. May be left empty.
@export var bone_map: BoneMap
@export_flags_3d_physics var ground_mask: int = 1

@export_group("Reach")
## Ground above or below the body by more than this, in metres, is not for these feet.
@export_range(0.05, 1.0, 0.01, "or_greater", "suffix:m") var step_height: float = 0.4
@export_range(0.0, 0.6, 0.01, "or_greater", "suffix:m") var maximum_hip_drop: float = 0.3
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var maximum_slope: float = deg_to_rad(40.0)

@export_group("Holding the floor")
@export var hold_planted_feet: bool = true
## The ball of the foot holds the floor below this height of the clip.
@export_range(0.005, 0.1, 0.005, "suffix:m") var contact_height: float = 0.03
## A planted foot lets go when the body leaves it this far behind, or turns this much.
@export_range(0.02, 0.6, 0.01, "suffix:m") var maximum_hold: float = 0.2
@export_range(5.0, 90.0, 1.0, "radians_as_degrees") var maximum_turn: float = deg_to_rad(35.0)

@export_group("Smoothing")
@export_range(0.0, 0.5, 0.01, "suffix:s") var foot_time: float = 0.06
@export_range(0.0, 0.5, 0.01, "suffix:s") var hip_time: float = 0.1
## From the animation to the ground and back, when landing and jumping.
@export_range(0.0, 1.0, 0.01, "suffix:s") var fade_time: float = 0.12

## Without a [member body], the game says here when there is a floor.
var grounded: bool = true

var _feet: Array[Foot] = []
var _hips: int = -1
var _ik: TwoBoneIK3D
var _ahead := Vector3.FORWARD
var _leg_length: float = 1.0
var _weight: float = 0.0
var _hip_offset: float = 0.0
var _last_place := Vector3.INF
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	if not Engine.is_editor_hint():
		rebuild.call_deferred()


func _exit_tree() -> void:
	reset()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()

	if not get_parent() is Skeleton3D:
		warnings.append("Place this node directly below the Skeleton3D.")

	if body == null:
		warnings.append("Assign the body, or set 'grounded' from the game.")

	if ProjectSettings.get_setting("physics/3d/run_on_separate_thread", false):
		warnings.append("Its rays need 3D physics in the main thread.")

	return warnings


## Reads the skeleton again. Call it after changing the model or the bone map.
func rebuild() -> bool:
	_clear()
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)
	var frame := NucleusHumanoidBoneMap3D.get_body_frame(skeleton, mapping)

	if is_zero_approx(frame.determinant()):
		push_warning("Foot placement: hips, head or legs were not found. Set them in a BoneMap.")
		return false

	_hips = NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Hips")
	_ahead = -frame.z

	for side: int in 2:
		var foot := _read_foot(skeleton, mapping, frame, side)

		if foot == null:
			push_warning("Foot placement: a leg lacks bones. Set them in a BoneMap.")
			_clear()
			return false

		_feet.append(foot)

	_build_ik(skeleton)
	return true


## Forgets where the feet were. For teleports, respawns and cuts.
func reset() -> void:
	_weight = 0.0
	_hip_offset = 0.0
	_last_place = Vector3.INF

	for foot: Foot in _feet:
		foot.is_planted = false
		foot.may_plant = true
		foot.has_ground = false
		foot.support_id = 0
		foot.slip = Vector3.ZERO
		foot.turn = 0.0


## [param side] is [constant LEFT] or [constant RIGHT].
func is_planted(side: int) -> bool:
	return side >= 0 and side < _feet.size() and _feet[side].is_planted


## Metres that the hips go down now. Useful for a camera that hangs from the head.
func get_hip_offset() -> float:
	return _hip_offset


func _read_foot(skeleton: Skeleton3D, mapping: BoneMap, frame: Basis, side: int) -> Foot:
	var foot := Foot.new()
	foot.upper = NucleusHumanoidBoneMap3D.find_bone(
		skeleton, mapping, StringName(_SIDES[side] + "UpperLeg")
	)
	foot.lower = NucleusHumanoidBoneMap3D.find_bone(
		skeleton, mapping, StringName(_SIDES[side] + "LowerLeg")
	)
	foot.ankle = NucleusHumanoidBoneMap3D.find_bone(
		skeleton, mapping, StringName(_SIDES[side] + "Foot")
	)
	add_child(foot.target)
	add_child(foot.pole)
	foot.target.top_level = true
	foot.pole.top_level = true

	if foot.upper < 0 or foot.lower < 0 or foot.ankle < 0:
		foot.target.queue_free()
		foot.pole.queue_free()
		return null

	var ankle := skeleton.get_bone_global_rest(foot.ankle)
	var knee := skeleton.get_bone_global_rest(foot.lower).origin
	_leg_length = (
		skeleton.get_bone_global_rest(foot.upper).origin.distance_to(knee)
		+ knee.distance_to(ankle.origin)
	)
	var toes := NucleusHumanoidBoneMap3D.find_bone(
		skeleton, mapping, StringName(_SIDES[side] + "Toes")
	)
	var ball := ankle.origin + _ahead * _leg_length * _BALL_REACH
	ball -= frame.y * ankle.origin.dot(frame.y)

	# Some rigs have the toes at the height of the ankle: those do not touch the floor.
	if toes >= 0:
		var toe_place := skeleton.get_bone_global_rest(toes).origin

		if toe_place.dot(frame.y) < ankle.origin.dot(frame.y) * 0.5:
			ball = toe_place

	foot.ankle_height = ankle.origin.dot(frame.y)
	foot.ball_height = ball.dot(frame.y)
	foot.ball = ankle.affine_inverse() * ball
	return foot


func _build_ik(skeleton: Skeleton3D) -> void:
	_ik = TwoBoneIK3D.new()
	_ik.name = "FootIK"
	# It only acts right after this node has aimed it, so switching this off switches both.
	_ik.influence = 0.0
	_ik.active = false
	skeleton.add_child(_ik)
	skeleton.move_child(_ik, get_index() + 1)
	_ik.setting_count = 2

	for side: int in 2:
		var foot := _feet[side]
		_ik.set_root_bone(side, foot.upper)
		_ik.set_middle_bone(side, foot.lower)
		_ik.set_end_bone(side, foot.ankle)
		var knee := skeleton.get_bone_global_rest(foot.lower).basis.orthonormalized()
		_ik.set_pole_direction(side, SkeletonModifier3D.SECONDARY_DIRECTION_CUSTOM)
		_ik.set_pole_direction_vector(side, knee.transposed() * _ahead)
		_ik.set_target_node(side, _ik.get_path_to(foot.target))
		_ik.set_pole_node(side, _ik.get_path_to(foot.pole))

	_ik.modification_processed.connect(_tilt_soles)


func _clear() -> void:
	reset()

	for foot: Foot in _feet:
		foot.target.queue_free()
		foot.pole.queue_free()

	_feet.clear()

	if is_instance_valid(_ik):
		_ik.queue_free()

	_ik = null


func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() or _feet.is_empty() or not is_instance_valid(_ik):
		return

	var skeleton := get_skeleton()
	var place := skeleton.global_transform
	var up := body.up_direction if body != null else Vector3.UP

	if _last_place.is_finite() and place.origin.distance_to(_last_place) > _TELEPORT:
		reset()

	_last_place = place.origin
	var has_floor := body.is_on_floor() if body != null else grounded
	_weight = move_toward(_weight, float(has_floor), delta / maxf(fade_time, 0.001))

	if _weight <= 0.0:
		reset()
		return

	var drop := 0.0

	for foot: Foot in _feet:
		var ankle := place * skeleton.get_bone_global_pose(foot.ankle)
		_hold(foot, ankle, place, up, has_floor, delta)
		var rise := _follow_ground(foot, ankle, place, up, delta)
		_aim(foot, place, up, ankle, rise)
		# Only for ground that is lower: a wide stance is not a reason to crouch.
		drop = maxf(drop, minf(_get_missing_reach(foot, skeleton, place, up, ankle), -rise))

	_hip_offset = lerpf(
		_hip_offset, -minf(drop, maximum_hip_drop), _share(hip_time, delta)
	)
	_lower_hips(skeleton, place, up)

	for foot: Foot in _feet:
		_aim_knee(foot, skeleton, place)

	_ik.influence = influence
	_ik.active = true


## Keeps the ball of the foot where it touched the floor, until the clip lifts it.
func _hold(
	foot: Foot, ankle: Transform3D, place: Transform3D, up: Vector3, has_floor: bool, delta: float,
) -> void:
	var size := place.basis.get_scale().y
	var ball := ankle * foot.ball
	var height := (ball - place.origin).dot(up) - foot.ball_height * size
	var heading := (place.basis * _ahead).slide(up).normalized()
	var support := instance_from_id(foot.support_id) as Node3D if foot.support_id != 0 else null
	var ground := support.global_transform if support != null else Transform3D.IDENTITY

	var is_lifted := height > contact_height * 1.6

	if foot.is_planted:
		var wanted := (ground * foot.anchor - ball).slide(up)
		var turned := (ground.basis * foot.anchor_heading).slide(up).normalized()
		var turn := heading.signed_angle_to(turned, up)

		if (
			not has_floor
			or not hold_planted_feet
			or is_lifted
			or wanted.length() > maximum_hold
			or absf(turn) > maximum_turn
		):
			foot.is_planted = false
		else:
			foot.slip = wanted
			foot.turn = turn
			return

	if is_lifted:
		foot.may_plant = true
	elif not foot.may_plant and has_floor:
		# It let go while still on the floor: it goes with the body, without jumping back.
		return

	foot.slip = foot.slip.slide(up).lerp(Vector3.ZERO, _share(foot_time, delta))
	foot.turn = lerpf(foot.turn, 0.0, _share(foot_time, delta))

	if (
		hold_planted_feet and has_floor and foot.may_plant and foot.has_ground
		and height < contact_height
	):
		foot.is_planted = true
		# One hold for each step: a clip that does not match the speed must not stutter.
		foot.may_plant = false
		foot.anchor = ground.affine_inverse() * (ball + foot.slip)
		foot.anchor_heading = (
			ground.basis.inverse() * heading.rotated(up, foot.turn)
		).normalized()
		foot_planted.emit(_feet.find(foot), ball + foot.slip)


## How much the ground under the foot is over the floor of the body, in metres.
func _follow_ground(
	foot: Foot, ankle: Transform3D, place: Transform3D, up: Vector3, delta: float,
) -> float:
	var under := ankle.origin + foot.slip
	var hit := _cast(under, place.origin, up)
	var ahead := _cast(ankle * foot.ball + foot.slip, place.origin, up)

	if hit.is_empty():
		hit = ahead

	var point := under - up * (under - place.origin).dot(up)
	var normal := up
	var support: Node3D = null

	if not hit.is_empty():
		normal = hit["normal"]
		support = hit["collider"] as Node3D
		point += up * ((hit["position"] as Vector3) - point).dot(up)

		# The toes are over a higher step: the whole foot goes up.
		if not ahead.is_empty():
			var away: Vector3 = ahead["position"] - point
			var edge := away.dot(normal) / maxf(normal.dot(up), 0.1)

			if edge > 0.02:
				point += up * edge
				normal = ahead["normal"]
				support = ahead["collider"] as Node3D

	var old := instance_from_id(foot.support_id) as Node3D if foot.support_id != 0 else null
	var before := old.global_transform * foot.support_point if old != null else foot.support_point
	var share := _share(foot_time, delta) if foot.has_ground else 1.0
	var height := lerpf((before - place.origin).dot(up), (point - place.origin).dot(up), share)
	height = clampf(height, -step_height, step_height)
	foot.normal = foot.normal.lerp(normal, share).normalized() if share < 1.0 else normal
	point += up * (height - (point - place.origin).dot(up))

	if support != old and foot.is_planted:
		_carry_anchor(foot, old, support)

	foot.has_ground = not hit.is_empty()
	foot.support_id = support.get_instance_id() if support != null else 0
	foot.support_point = support.global_transform.affine_inverse() * point if support else point
	return height


func _carry_anchor(foot: Foot, from: Node3D, to: Node3D) -> void:
	var old := from.global_transform if from != null else Transform3D.IDENTITY
	var new := to.global_transform if to != null else Transform3D.IDENTITY
	foot.anchor = new.affine_inverse() * (old * foot.anchor)
	foot.anchor_heading = new.basis.inverse() * (old.basis * foot.anchor_heading)


func _cast(at: Vector3, floor_place: Vector3, up: Vector3) -> Dictionary:
	var level := at - up * (at - floor_place).dot(up)
	_ray.from = level + up * step_height
	_ray.to = level - up * step_height
	_ray.collision_mask = ground_mask
	_ray.exclude = [body.get_rid()] if body != null else []
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)

	if hit.is_empty() or (hit["normal"] as Vector3).angle_to(up) > maximum_slope:
		return {}

	return hit


func _lower_hips(skeleton: Skeleton3D, place: Transform3D, up: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(_hips)
	pose.origin += place.basis.inverse() * (up * _hip_offset * influence)
	skeleton.set_bone_global_pose(_hips, pose)


## How much the hips have to go down for a leg, almost straight, to reach its place.
func _get_missing_reach(
	foot: Foot, skeleton: Skeleton3D, place: Transform3D, up: Vector3, ankle: Transform3D,
) -> float:
	var hip := place * skeleton.get_bone_global_pose(foot.upper).origin
	var size := place.basis.get_scale().y
	# A clip with straight legs keeps them; no clip has to bend them more than it does.
	var reach := maxf(hip.distance_to(ankle.origin), _leg_length * size * _STRAIGHT)
	var way := hip - foot.target.global_position
	var height := way.dot(up)
	var aside := (way - up * height).length()
	return maxf(height - sqrt(maxf(reach * reach - aside * aside, 0.0)), 0.0)


func _aim(
	foot: Foot, place: Transform3D, up: Vector3, ankle: Transform3D, rise: float,
) -> void:
	var size := place.basis.get_scale().y
	var turn := Basis(up, foot.turn * _weight)
	# The sole turns around the ball, which is what holds the floor.
	var ball := ankle * foot.ball
	var at := ball + turn * (ankle.origin - ball) + foot.slip * _weight + up * rise * _weight
	var tilt := Basis(Quaternion(up, foot.normal)) if foot.normal.dot(up) > 0.01 else Basis()
	var lift := (ankle.origin - place.origin).dot(up) - foot.ankle_height * size
	# A foot in the air keeps the angle of the clip.
	var flat := _weight * (1.0 - smoothstep(0.0, step_height * 0.5, lift))
	foot.target.global_position = at
	foot.solved_basis = (
		Basis().slerp(tilt, flat) * turn * ankle.basis.orthonormalized()
	)


## The knee keeps bending the way the clip bends it.
func _aim_knee(foot: Foot, skeleton: Skeleton3D, place: Transform3D) -> void:
	var size := place.basis.get_scale().y
	var at := foot.target.global_position
	var hip := place * skeleton.get_bone_global_pose(foot.upper).origin
	var knee := place * skeleton.get_bone_global_pose(foot.lower).origin
	var leg := (at - hip).normalized()
	var ahead := (place.basis * _ahead).normalized()
	var bend := (knee - hip).slide(leg) + ahead * _leg_length * size * 0.02
	foot.pole.global_position = knee + bend.normalized() * _leg_length * size


## The IK takes the ankle to its place; the sole is turned after it.
func _tilt_soles() -> void:
	if _ik.influence <= 0.0:
		# Nobody aimed it: even without influence it has a cost.
		_ik.active = false
		return

	_ik.influence = 0.0
	var skeleton := get_skeleton()
	var turn := skeleton.global_basis.orthonormalized().transposed()

	for foot: Foot in _feet:
		var pose := skeleton.get_bone_global_pose(foot.ankle)
		var size := pose.basis.get_scale()
		var now := pose.basis.orthonormalized()
		pose.basis = now.slerp(turn * foot.solved_basis, influence).scaled_local(size)
		skeleton.set_bone_global_pose(foot.ankle, pose)


## Part of the way to go in this frame, the same at any frame rate.
func _share(time: float, delta: float) -> float:
	return 1.0 - exp(-delta / time) if time > 0.0 else 1.0
