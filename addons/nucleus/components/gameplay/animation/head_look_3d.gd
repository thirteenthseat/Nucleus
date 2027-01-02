@tool
class_name NucleusHeadLook3D
extends SkeletonModifier3D
## Turns the head of an animated humanoid towards someone or something, and back to the clip.
##
## Child of the Skeleton3D, before the hands. The turn is shared with the neck and the chest. What
## is too far to the side is followed up to the limit, and what goes behind is no longer followed.

## Farther behind than [member give_up_angle] it stops looking; this much closer it starts again.
const _RETURN_ANGLE: float = deg_to_rad(15.0)
## Of the turn that the chest leaves.
const _NECK_SHARE: float = 0.35
## From the head bone to between the eyes, in lengths from the hips to the head.
const _EYE_HEIGHT: float = 0.13
const _EYE_DEPTH: float = 0.12
const _LONGEST_STEP: float = 0.1

## Use [method watch] and [method stop] to change it while playing.
@export var target: Node3D
## From the origin of the target, without turning with it. The head of a character whose origin is
## at its feet, for example.
@export var target_offset := Vector3.ZERO
## Only for the bones whose names are not recognized. May be left empty.
@export var bone_map: BoneMap

@export_group("Limits")
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var maximum_side: float = deg_to_rad(70.0)
@export_range(0.0, 80.0, 1.0, "radians_as_degrees") var maximum_up: float = deg_to_rad(40.0)
@export_range(0.0, 80.0, 1.0, "radians_as_degrees") var maximum_down: float = deg_to_rad(35.0)
## To the side of the chest. Beyond it, the head goes back to the clip.
@export_range(0.0, 180.0, 1.0, "radians_as_degrees") var give_up_angle: float = deg_to_rad(115.0)
## 0 has no limit.
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m") var maximum_distance: float = 0.0

@export_group("Movement")
## What it takes to get there, more or less.
@export_range(0.0, 2.0, 0.01, "suffix:s") var look_time: float = 0.3
@export_range(30.0, 1000.0, 10.0, "radians_as_degrees") var maximum_speed: float = (
	deg_to_rad(300.0)
)
## Part of the turn that the chest takes, with the arms. 0 to aim or carry something.
@export_range(0.0, 0.5, 0.01) var chest_share: float = 0.12

var _chest: int = -1
var _neck: int = -1
var _head: int = -1
var _chest_rest := Basis.IDENTITY
var _head_rest := Basis.IDENTITY
## Right, up and back of the body, in the axes of the skeleton.
var _frame := Basis.IDENTITY
## Between the eyes, seen from the head bone.
var _eyes := Vector3.ZERO
## Where the eyes ended in the last frame, seen from the chest.
var _last_eyes := Vector3.INF
## Turn added to the clip: to the left and up.
var _turn := Vector2.ZERO
var _speed := Vector2.ZERO
var _missing_turn: float = 0.0
var _is_looking: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		rebuild.call_deferred()


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is Skeleton3D:
		return []

	return ["Place this node directly below the Skeleton3D."]


## Reads the skeleton again. Call it after changing the model or the bone map.
func rebuild() -> bool:
	_head = -1
	reset()
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)
	var frame := NucleusHumanoidBoneMap3D.get_body_frame(skeleton, mapping)
	var hips := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Hips")
	var head := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Head")
	_chest = hips

	for bone_name: StringName in [&"UpperChest", &"Chest", &"Spine"]:
		var bone := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, bone_name)

		if bone >= 0:
			_chest = bone
			break

	if mini(head, _chest) < 0 or is_zero_approx(frame.determinant()):
		push_warning("Head look: the head or the body were not found. Set them in a BoneMap.")
		return false

	_neck = NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Neck")
	_frame = frame.orthonormalized()
	var rest := skeleton.get_bone_global_rest(head)
	var size := rest.origin.distance_to(skeleton.get_bone_global_rest(hips).origin)
	_head_rest = rest.basis.orthonormalized()
	_chest_rest = skeleton.get_bone_global_rest(_chest).basis.orthonormalized()
	_eyes = _head_rest.transposed() * (
		(_frame.y * _EYE_HEIGHT - _frame.z * _EYE_DEPTH) * size
	)
	_head = head
	return true


## Starts to look there. From another target the head goes straight to the new one.
func watch(new_target: Node3D, offset: Vector3 = Vector3.ZERO) -> void:
	target = new_target
	target_offset = offset


## Gives the head back to the clip, with the same calm.
func stop() -> void:
	target = null


## Back to the clip at once. For cuts of camera.
func reset() -> void:
	_turn = Vector2.ZERO
	_speed = Vector2.ZERO
	_last_eyes = Vector3.INF
	_missing_turn = 0.0
	_is_looking = false


## Whether it follows the target now, even if it is beyond the limits of the neck.
func is_looking() -> bool:
	return _is_looking


## Radians that the body has to turn, to the left if positive, for the head to reach the target.
## It is also said when the head has given up.
func get_missing_turn() -> float:
	return _missing_turn


func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() or _head < 0:
		return

	var has_target := is_instance_valid(target) and target.is_inside_tree()

	if not has_target and _turn == Vector2.ZERO:
		_is_looking = false
		_missing_turn = 0.0
		return

	var skeleton := get_skeleton()
	var chest := skeleton.get_bone_global_pose(_chest)
	var head := skeleton.get_bone_global_pose(_head)
	# The axes of the body as the clip has turned the chest.
	var body := Transform3D(
		chest.basis.orthonormalized() * _chest_rest.transposed() * _frame, chest.origin
	)
	var clip := _get_angles(
		body.basis.transposed() * (head.basis.orthonormalized() * _head_rest.transposed())
		* -_frame.z
	)
	var wanted := Vector2.ZERO

	if has_target:
		wanted = _choose_turn(skeleton, body, head, clip)
	else:
		_is_looking = false
		_missing_turn = 0.0

	_move(wanted, minf(delta, _LONGEST_STEP))

	if _turn == Vector2.ZERO:
		_last_eyes = Vector3.INF
		return

	_apply(skeleton, body.basis, clip)
	var solved := skeleton.get_bone_global_pose(_head)
	_last_eyes = body.affine_inverse() * (
		solved.origin + solved.basis.orthonormalized() * _eyes
	)


func _choose_turn(
	skeleton: Skeleton3D, body: Transform3D, head: Transform3D, clip: Vector2,
) -> Vector2:
	var goal := target.global_position + target_offset
	var eyes := _last_eyes

	if not eyes.is_finite():
		eyes = body.affine_inverse() * (head.origin + head.basis.orthonormalized() * _eyes)

	var place := skeleton.global_transform
	var way := body.affine_inverse() * (place.affine_inverse() * goal) - eyes

	# Inside the head there is nowhere to look.
	if way.length() < _eyes.length() * 0.5:
		return _turn

	var angles := _get_angles(way)
	var limit := give_up_angle if _is_looking else give_up_angle - _RETURN_ANGLE
	_missing_turn = angles.x - clampf(angles.x, -maximum_side, maximum_side)
	_is_looking = absf(angles.x) <= limit and not _is_too_far(place * body * eyes, goal)

	if not _is_looking:
		return Vector2.ZERO

	return Vector2(
		clampf(angles.x, -maximum_side, maximum_side),
		clampf(angles.y, -maximum_down, maximum_up),
	) - clip


func _is_too_far(eyes: Vector3, goal: Vector3) -> bool:
	if maximum_distance <= 0.0:
		return false

	return eyes.distance_to(goal) > maximum_distance * (1.0 if _is_looking else 0.9)


## To the left and up, of a direction in the axes of the body.
func _get_angles(way: Vector3) -> Vector2:
	var unit := way.normalized()
	# Straight above or below, any step of the target would be half a turn.
	var side_share := smoothstep(0.05, 0.3, Vector2(unit.x, unit.z).length())
	return Vector2(atan2(-unit.x, -unit.z) * side_share, asin(clampf(unit.y, -1.0, 1.0)))


## A spring without bounce: it starts and stops little by little, also when the target jumps.
func _move(wanted: Vector2, delta: float) -> void:
	if look_time <= 0.0:
		_turn = wanted
		_speed = Vector2.ZERO
		return

	if delta <= 0.0:
		return

	var pull := 4.0 / look_time
	var way := (_turn - wanted).limit_length(maximum_speed * 2.0 / pull)
	var goal := _turn - way
	var push := (_speed + way * pull) * delta
	var left := exp(-pull * delta)
	_speed = (_speed - push * pull) * left
	_turn = goal + (way + push) * left

	if wanted == Vector2.ZERO and _turn.length() < 0.001 and _speed.length() < 0.01:
		_turn = Vector2.ZERO
		_speed = Vector2.ZERO


func _apply(skeleton: Skeleton3D, body: Basis, clip: Vector2) -> void:
	var whole := body * _get_facing(clip + _turn) * _get_facing(clip).transposed()
	var turn := (whole * body.transposed()).get_rotation_quaternion()
	var neck_share := (1.0 - chest_share) * _NECK_SHARE if _neck >= 0 else 0.0
	_rotate(skeleton, _chest, turn, chest_share)
	_rotate(skeleton, _neck, turn, neck_share)
	_rotate(skeleton, _head, turn, 1.0 - chest_share - neck_share)


func _get_facing(angles: Vector2) -> Basis:
	return Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, angles.y)


func _rotate(skeleton: Skeleton3D, bone: int, turn: Quaternion, share: float) -> void:
	if bone < 0 or share <= 0.0:
		return

	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, share)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
