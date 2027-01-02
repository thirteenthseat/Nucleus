@tool
class_name NucleusPoseSmoother3D
extends SkeletonModifier3D
## Hides the jump between two poses that do not match: a clip played without blending, a blend cut
## short, a state that changes twice in a row.
##
## Child of the Skeleton3D, before everything else. The new clip starts on its frame and at its
## speed, so hits are not late; only the difference with the old pose fades away. What moves fast
## without jumping is not touched.

## Hips that go farther than this share of the leg are in another place, not in another pose.
const _LONGEST_MOVE: float = 0.6
const _OVER: float = 0.002
const _FRAME: float = 1.0 / 60.0
## Real kicks and blows change 40 degrees from one frame to the next. Without a new clip, only what
## is well over that is a jump.
const _ANY_JUMP: float = deg_to_rad(65.0)
## Poses, after a clip starts, in which its jump may show.
const _WATCHED_POSES: int = 3
const _BONES: Array[StringName] = [
	&"Hips", &"Spine", &"Chest", &"UpperChest", &"Neck", &"Head",
	&"LeftShoulder", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightShoulder", &"RightUpperArm", &"RightLowerArm", &"RightHand",
	&"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot",
	&"RightUpperLeg", &"RightLowerLeg", &"RightFoot",
]

## What moves the skeleton: the AnimationTree, or the AnimationPlayer if there is no tree. It says
## when another clip starts.
@export var mixer: AnimationMixer:
	set(value):
		_listen(false)
		mixer = value
		_listen(true)
		update_configuration_warnings()

## Only for the bones whose names are not recognized. May be left empty.
@export var bone_map: BoneMap
## What the difference takes to fade away.
@export_range(0.02, 1.0, 0.01, "suffix:s") var fade_time: float = 0.18
## Smaller changes of a bone when a clip starts are left as they are.
@export_range(1.0, 45.0, 1.0, "radians_as_degrees") var jump_angle: float = deg_to_rad(6.0)

var _bones: PackedInt32Array = []
var _leg_length: float = 1.0
## Of each bone: pose of the clip, its last step, pose shown, and difference that is fading.
var _clip: Array[Quaternion] = []
var _steps: Array[Quaternion] = []
var _shown: Array[Quaternion] = []
var _offsets: Array[Quaternion] = []
var _clip_hips := Vector3.ZERO
var _shown_hips := Vector3.ZERO
var _hips_offset := Vector3.ZERO
var _has_pose: bool = false
var _fade: float = -1.0
var _still_time: float = 0.0
var _watched: int = 0


func _ready() -> void:
	if not Engine.is_editor_hint():
		rebuild.call_deferred()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()

	if not get_parent() is Skeleton3D:
		warnings.append("Place this node directly below the Skeleton3D.")

	if mixer == null:
		warnings.append("Assign the AnimationTree or AnimationPlayer that moves the skeleton.")

	return warnings


## Reads the skeleton again. Call it after changing the model or the bone map.
func rebuild() -> bool:
	_bones.clear()
	reset()
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)

	for bone_name: StringName in _BONES:
		var bone := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, bone_name)

		# The hips go first: their place is watched too.
		if bone >= 0:
			_bones.append(bone)
		elif bone_name == &"Hips":
			push_warning("Pose smoother: the hips were not found. Set them in a BoneMap.")
			return false

	for values: Array[Quaternion] in [_clip, _steps, _shown, _offsets]:
		values.resize(_bones.size())
		values.fill(Quaternion.IDENTITY)

	var foot := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"LeftFoot")
	_leg_length = skeleton.get_bone_global_rest(_bones[0]).origin.distance_to(
		skeleton.get_bone_global_rest(maxi(foot, 0)).origin
	)
	return true


## The next pose is shown as it is. For cuts of camera and respawns.
func reset() -> void:
	_has_pose = false
	_fade = -1.0
	_still_time = 0.0


## Whether a jump is being hidden now.
func is_smoothing() -> bool:
	return _fade >= 0.0


func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() or _bones.is_empty() or delta <= 0.0:
		return

	var skeleton := get_skeleton()
	var hips := skeleton.get_bone_pose_position(_bones[0])
	var poses: Array[Quaternion] = []
	var has_moved := hips != _clip_hips

	for index: int in _bones.size():
		var pose := skeleton.get_bone_pose_rotation(_bones[index])
		poses.append(pose)
		has_moved = has_moved or pose != _clip[index]

	if _has_pose:
		_still_time += delta

		# A character that saves has the same pose for some frames.
		if has_moved:
			_read_steps(poses, hips, _still_time)
			_still_time = 0.0
	else:
		_steps.fill(Quaternion.IDENTITY)

	_clip = poses
	_clip_hips = hips
	_has_pose = true

	if _fade < 0.0:
		# The array is not written again, only replaced.
		_shown = poses
		_shown_hips = hips
		return

	_show(skeleton, delta)


func _read_steps(poses: Array[Quaternion], hips: Vector3, seconds: float) -> void:
	var frames := maxf(seconds / _FRAME, 1.0)
	# The same push moves a bone four times as much in twice the time.
	var limit := jump_angle if _watched > 0 else _ANY_JUMP * frames * frames
	_watched = maxi(_watched - 1, 0)
	var has_jumped := false

	for index: int in _bones.size():
		if (_steps[index] * _clip[index]).angle_to(poses[index]) > limit:
			has_jumped = true
			break

	if not has_jumped:
		for index: int in _bones.size():
			_steps[index] = poses[index] * _clip[index].inverse()

		return

	for index: int in _bones.size():
		_offsets[index] = (_shown[index] * poses[index].inverse()).normalized()
		_steps[index] = Quaternion.IDENTITY

	_hips_offset = _shown_hips - hips

	if _hips_offset.length() > _leg_length * _LONGEST_MOVE:
		_hips_offset = Vector3.ZERO

	_fade = 0.0
	_watched = 0


func _listen(is_on: bool) -> void:
	if mixer == null or Engine.is_editor_hint():
		return

	if is_on and not mixer.animation_started.is_connected(_on_clip_started):
		mixer.animation_started.connect(_on_clip_started)
	elif not is_on and mixer.animation_started.is_connected(_on_clip_started):
		mixer.animation_started.disconnect(_on_clip_started)


func _on_clip_started(_clip_name: StringName) -> void:
	_watched = _WATCHED_POSES


func _show(skeleton: Skeleton3D, delta: float) -> void:
	# It starts from rest and ends at rest.
	var time := _fade * 5.0 / fade_time
	var left := (1.0 + time) * exp(-time)
	_fade += delta

	if left < _OVER:
		_fade = -1.0
		_shown = _clip
		_shown_hips = _clip_hips
		return

	var shown: Array[Quaternion] = []

	for index: int in _bones.size():
		var pose := Quaternion.IDENTITY.slerp(_offsets[index], left) * _clip[index]
		shown.append(pose)
		skeleton.set_bone_pose_rotation(_bones[index], pose)

	_shown = shown
	_shown_hips = _clip_hips + _hips_offset * left
	skeleton.set_bone_pose_position(_bones[0], _shown_hips)
