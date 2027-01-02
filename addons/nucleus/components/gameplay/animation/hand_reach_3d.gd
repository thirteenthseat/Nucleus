@tool
class_name NucleusHandReach3D
extends SkeletonModifier3D
## Takes one hand of an animated humanoid to a marker and back: a handle, a ledge, a weapon.
##
## Child of the Skeleton3D, one for each hand. A native TwoBoneIK3D bends the arm. The marker is
## the palm, the same for every rig: its origin in the middle, -Z along the fingers and +Y out of
## the back of the hand. Hang what is carried from a native BoneAttachment3D.

signal reached
signal released

enum Hand {
	LEFT,
	RIGHT,
}

const _NAMES: Array[String] = ["Left", "Right"]

@export var side: Hand = Hand.LEFT
## Only for the bones whose names are not recognized. May be left empty.
@export var bone_map: BoneMap
## Where the palm goes. Use [method reach] and [method release] to change it while playing.
@export var target: Node3D
## Off, the hand keeps the angle of the clip and only its place changes.
@export var turn_hand: bool = true
@export_range(0.0, 2.0, 0.01, "suffix:s") var reach_time: float = 0.25
@export_range(0.0, 2.0, 0.01, "suffix:s") var release_time: float = 0.25

var _ik: TwoBoneIK3D
var _ik_target := Node3D.new()
var _ik_pole := Node3D.new()
var _upper: int = -1
var _lower: int = -1
var _hand: int = -1
var _arm_length: float = 1.0
## Palm seen from the hand bone.
var _palm := Transform3D.IDENTITY
## Where an elbow points at rest: behind, outwards and down, in the axes of the skeleton.
var _elbow_way := Vector3.DOWN
var _weight: float = 0.0
var _is_reaching: bool = false
var _has_arrived: bool = false
## Palm of the last frame, to go from one target to another or leave one that is gone.
var _last := Transform3D.IDENTITY
var _from := Transform3D.IDENTITY
var _change: float = 1.0
var _wanted := Basis.IDENTITY


func _init() -> void:
	add_child(_ik_target, false, INTERNAL_MODE_FRONT)
	add_child(_ik_pole, false, INTERNAL_MODE_FRONT)
	_ik_target.top_level = true
	_ik_pole.top_level = true


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_is_reaching = target != null
	rebuild.call_deferred()


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is Skeleton3D:
		return []

	return ["Place this node directly below the Skeleton3D."]


## Reads the skeleton again. Call it after changing the model, the side or the bone map.
func rebuild() -> bool:
	if is_instance_valid(_ik):
		_ik.queue_free()

	_ik = null
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)
	var frame := NucleusHumanoidBoneMap3D.get_body_frame(skeleton, mapping)
	_upper = _find(skeleton, mapping, "UpperArm")
	_lower = _find(skeleton, mapping, "LowerArm")
	_hand = _find(skeleton, mapping, "Hand")

	if mini(_upper, mini(_lower, _hand)) < 0 or is_zero_approx(frame.determinant()):
		push_warning("Hand reach: the arm or the body were not found. Set them in a BoneMap.")
		return false

	_measure_arm(skeleton, mapping, frame)
	_build_ik(skeleton, frame)
	return true


## Starts to take the hand there. From another target it goes straight, without going back.
func reach(new_target: Node3D, seconds: float = -1.0) -> void:
	if new_target == null:
		release(seconds)
		return

	if seconds >= 0.0:
		reach_time = seconds

	_from = _last
	_change = 0.0 if _weight > 0.0 else 1.0
	target = new_target
	_is_reaching = true
	_has_arrived = false


## Gives the hand back to the clip.
func release(seconds: float = -1.0) -> void:
	if seconds >= 0.0:
		release_time = seconds

	_is_reaching = false
	_has_arrived = false


## 0 the clip, 1 the palm on the target.
func get_weight() -> float:
	return smoothstep(0.0, 1.0, _weight)


## Metres that the arm is short of the target. Useful to lean the body or to refuse.
func get_missing_reach() -> float:
	var skeleton := get_skeleton()

	if skeleton == null or _upper < 0 or not is_instance_valid(target):
		return 0.0

	var place := skeleton.global_transform
	var wrist := (_target_palm(skeleton, place) * _sized_palm(place).affine_inverse()).origin
	var shoulder := place * skeleton.get_bone_global_pose(_upper).origin
	return maxf(
		shoulder.distance_to(wrist) - _arm_length * place.basis.get_scale().y, 0.0
	)


func _find(skeleton: Skeleton3D, mapping: BoneMap, bone_name: String) -> int:
	return NucleusHumanoidBoneMap3D.find_bone(
		skeleton, mapping, StringName(_NAMES[side] + bone_name)
	)


func _measure_arm(skeleton: Skeleton3D, mapping: BoneMap, frame: Basis) -> void:
	var shoulder := skeleton.get_bone_global_rest(_upper).origin
	var elbow := skeleton.get_bone_global_rest(_lower).origin
	var hand := skeleton.get_bone_global_rest(_hand)
	var out := frame.x if side == Hand.RIGHT else -frame.x
	_arm_length = shoulder.distance_to(elbow) + elbow.distance_to(hand.origin)
	_elbow_way = (frame.z + out * 0.5 - frame.y * 1.2).normalized()

	var forearm := (hand.origin - elbow).normalized()
	var fingers := forearm
	var palm_length := elbow.distance_to(hand.origin) * 0.17
	var middle := _find(skeleton, mapping, "MiddleProximal")

	if middle >= 0:
		var knuckle := skeleton.get_bone_global_rest(middle).origin - hand.origin
		fingers = knuckle.normalized()
		palm_length = knuckle.length() * 0.6

	# In a T pose the palms look down. An arm that hangs has turned as a whole from there.
	var back := Basis(Quaternion(out, forearm)) * frame.y if (
		out.dot(forearm) > -0.99
	) else frame.y
	back = back.slide(fingers).normalized()
	_palm = hand.affine_inverse() * Transform3D(
		Basis(fingers.cross(back), back, -fingers).orthonormalized(),
		hand.origin + fingers * palm_length,
	)


func _build_ik(skeleton: Skeleton3D, frame: Basis) -> void:
	_ik = TwoBoneIK3D.new()
	_ik.name = "HandIK%s" % _NAMES[side]
	# It only acts right after this node has aimed it, so switching this off switches both.
	_ik.influence = 0.0
	_ik.active = false
	skeleton.add_child(_ik)
	skeleton.move_child(_ik, get_index() + 1)
	_ik.setting_count = 1
	_ik.set_root_bone(0, _upper)
	_ik.set_middle_bone(0, _lower)
	_ik.set_end_bone(0, _hand)
	var elbow := skeleton.get_bone_global_rest(_lower).basis.orthonormalized()
	_ik.set_pole_direction(0, SkeletonModifier3D.SECONDARY_DIRECTION_CUSTOM)
	_ik.set_pole_direction_vector(0, elbow.transposed() * frame.z)
	_ik.set_target_node(0, _ik.get_path_to(_ik_target))
	_ik.set_pole_node(0, _ik.get_path_to(_ik_pole))
	_ik.modification_processed.connect(_turn_hand)


func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_ik):
		return

	if _is_reaching and not is_instance_valid(target):
		release()

	_advance(delta)

	if _weight <= 0.0:
		return

	var skeleton := get_skeleton()
	var place := skeleton.global_transform
	var palm := _sized_palm(place)
	var hand := (place * skeleton.get_bone_global_pose(_hand)).orthonormalized()
	var goal := _last

	if is_instance_valid(target) and _is_reaching:
		goal = _target_palm(skeleton, place)

		if _change < 1.0:
			goal = _from.interpolate_with(goal, smoothstep(0.0, 1.0, _change))

	_last = goal
	var wrist := goal * palm.affine_inverse()

	if not turn_hand:
		wrist = Transform3D(hand.basis, goal.origin - hand.basis * palm.origin)

	wrist = hand.interpolate_with(wrist, get_weight())
	_wanted = wrist.basis
	_ik_target.global_position = wrist.origin
	_aim_elbow(skeleton, place, wrist.origin)
	_ik.influence = influence
	_ik.active = true


func _advance(delta: float) -> void:
	var before := _weight
	var seconds := reach_time if _is_reaching else release_time
	_weight = move_toward(_weight, float(_is_reaching), delta / maxf(seconds, 0.001))
	_change = move_toward(_change, 1.0, delta / maxf(reach_time, 0.001))

	if _is_reaching and not _has_arrived and _weight >= 1.0 and _change >= 1.0:
		_has_arrived = true
		reached.emit()
	elif before > 0.0 and _weight <= 0.0:
		released.emit()


## The elbow follows that of the clip, and falls where elbows do when the arm is straight.
func _aim_elbow(skeleton: Skeleton3D, place: Transform3D, wrist: Vector3) -> void:
	var shoulder := place * skeleton.get_bone_global_pose(_upper).origin
	var elbow := place * skeleton.get_bone_global_pose(_lower).origin
	var size := place.basis.get_scale().y
	var hand := place * skeleton.get_bone_global_pose(_hand).origin
	var animated := (elbow - shoulder).slide((hand - shoulder).normalized())
	var natural := (place.basis * _elbow_way).normalized() * _arm_length * size * 0.25
	var way := (animated * (1.0 - get_weight() * 0.5) + natural).normalized()
	_ik_pole.global_position = (shoulder + wrist) * 0.5 + way * _arm_length * size


## What hangs from a bone moves after the modifiers: its place is taken from the bone, or the
## hand would follow a carried weapon one frame late.
func _target_palm(skeleton: Skeleton3D, place: Transform3D) -> Transform3D:
	var current := target.get_parent()
	var local := target.transform

	while current is Node3D and current != skeleton:
		if current is BoneAttachment3D and current.get_parent() == skeleton:
			var bone := (current as BoneAttachment3D).bone_idx

			if bone >= 0:
				return (place * skeleton.get_bone_global_pose(bone) * local).orthonormalized()

		local = (current as Node3D).transform * local
		current = current.get_parent()

	return target.global_transform.orthonormalized()


func _sized_palm(place: Transform3D) -> Transform3D:
	return Transform3D(_palm.basis.orthonormalized(), _palm.origin * place.basis.get_scale().y)


## The IK takes the wrist to its place; the hand is turned after it.
func _turn_hand() -> void:
	if _ik.influence <= 0.0:
		# Nobody aimed it: even without influence it has a cost.
		_ik.active = false
		return

	_ik.influence = 0.0
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(_hand)
	var size := pose.basis.get_scale()
	var wanted := skeleton.global_basis.orthonormalized().transposed() * _wanted
	pose.basis = pose.basis.orthonormalized().slerp(wanted, influence).scaled_local(size)
	skeleton.set_bone_global_pose(_hand, pose)
