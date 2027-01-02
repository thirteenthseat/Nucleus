@tool
class_name NucleusForearmTwist3D
extends SkeletonModifier3D
## Shares the turn of each hand with its forearm, so that the wrist does not look wrung out.
##
## Child of the Skeleton3D, after the hands. It uses the twist bones of the model wherever they
## hang from, and without them it turns the forearm itself. The hands do not move.

const _LONGEST_TURN: float = deg_to_rad(200.0)
const _HELPERS: Array[String] = ["twist", "roll"]


class Arm:
	var forearm: int = -1
	var hand: int = -1
	## From the elbow to the wrist, in the axes of the forearm.
	var axis := Vector3.UP
	var hand_rest := Quaternion.IDENTITY
	## Twist bones, where they are at rest in the forearm, and how far along it, from 0 to 1.
	var helpers: PackedInt32Array = []
	var helper_rests: Array[Transform3D] = []
	var shares: PackedFloat32Array = []
	var last_turn: float = 0.0


## Only for the bones whose names are not recognized. May be left empty.
@export var bone_map: BoneMap
## Part of the turn for a forearm without twist bones.
@export_range(0.0, 1.0, 0.05) var forearm_share: float = 0.5

var _arms: Array[Arm] = []


func _ready() -> void:
	if not Engine.is_editor_hint():
		rebuild.call_deferred()


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is Skeleton3D:
		return []

	return ["Place this node directly below the Skeleton3D."]


## Reads the skeleton again. Call it after changing the model or the bone map.
func rebuild() -> bool:
	_arms.clear()
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)

	for side: String in NucleusHumanoidBoneMap3D.SIDES:
		var arm := Arm.new()
		arm.forearm = NucleusHumanoidBoneMap3D.find_bone(
			skeleton, mapping, StringName(side + "LowerArm")
		)
		arm.hand = NucleusHumanoidBoneMap3D.find_bone(
			skeleton, mapping, StringName(side + "Hand")
		)

		if mini(arm.forearm, arm.hand) >= 0:
			_read_arm(skeleton, arm)
			_arms.append(arm)

	if _arms.is_empty():
		push_warning("Forearm twist: no arm was found. Set its bones in a BoneMap.")

	return not _arms.is_empty()


## Twist bones in use, of both arms.
func get_twist_bone_count() -> int:
	var count := 0

	for arm: Arm in _arms:
		count += arm.helpers.size()

	return count


func _read_arm(skeleton: Skeleton3D, arm: Arm) -> void:
	var elbow := skeleton.get_bone_global_rest(arm.forearm)
	var hand := elbow.affine_inverse() * skeleton.get_bone_global_rest(arm.hand)
	var length := hand.origin.length()
	arm.axis = hand.origin.normalized()
	arm.hand_rest = hand.basis.get_rotation_quaternion()

	for bone: int in skeleton.get_bone_count():
		if not _is_helper(skeleton, arm, bone):
			continue

		var rest := elbow.affine_inverse() * skeleton.get_bone_global_rest(bone)
		arm.helpers.append(bone)
		arm.helper_rests.append(rest)
		arm.shares.append(clampf(rest.origin.dot(arm.axis) / maxf(length, 0.0001), 0.0, 1.0))


func _is_helper(skeleton: Skeleton3D, arm: Arm, bone: int) -> bool:
	var bone_name := skeleton.get_bone_name(bone).to_lower()

	if not _HELPERS.any(func(part: String) -> bool: return part in bone_name):
		return false

	var parent := skeleton.get_bone_parent(bone)

	while parent >= 0 and parent != arm.hand:
		if parent == arm.forearm:
			return true

		parent = skeleton.get_bone_parent(parent)

	return false


func _process_modification_with_delta(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var skeleton := get_skeleton()

	for arm: Arm in _arms:
		_share_turn(skeleton, arm)


func _share_turn(skeleton: Skeleton3D, arm: Arm) -> void:
	var forearm := skeleton.get_bone_global_pose(arm.forearm)
	var hand := skeleton.get_bone_global_pose(arm.hand)
	var turned := (
		forearm.basis.get_rotation_quaternion().inverse()
		* hand.basis.get_rotation_quaternion() * arm.hand_rest.inverse()
	)
	var turn := _get_turn(turned, arm)

	if arm.helpers.is_empty():
		if is_zero_approx(turn * forearm_share):
			return

		forearm.basis = forearm.basis * Basis(arm.axis, turn * forearm_share)
		skeleton.set_bone_global_pose(arm.forearm, forearm)
	else:
		for index: int in arm.helpers.size():
			var place := arm.helper_rests[index]
			place.basis = Basis(arm.axis, turn * arm.shares[index]) * place.basis
			skeleton.set_bone_global_pose(arm.helpers[index], forearm * place)

	skeleton.set_bone_global_pose(arm.hand, hand)


## Around the forearm only, and without jumping from half a turn to minus half a turn.
func _get_turn(turned: Quaternion, arm: Arm) -> float:
	var along := Vector3(turned.x, turned.y, turned.z).dot(arm.axis)

	# A hand bent back on its forearm has no turn to speak of.
	if Vector2(along, turned.w).length() < 0.05:
		return arm.last_turn

	var turn := wrapf(2.0 * atan2(along, turned.w), -PI, PI)
	var other := turn - signf(turn) * TAU

	if absf(other) < _LONGEST_TURN and absf(other - arm.last_turn) < absf(turn - arm.last_turn):
		turn = other

	arm.last_turn = turn
	return turn
