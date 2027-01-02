@tool
class_name NucleusAnimationRetargeter3D
extends RefCounted
## Writes the clips of one humanoid skeleton as native clips for another one.
##
## The two may differ in names, number of bones, units, axes, size and rest pose (T or A).
## The work is done once: what plays is an ordinary AnimationLibrary, at no extra cost.

## Metadata of each clip with the result of [method measure_ground_speed].
const GROUND_SPEED := &"ground_speed"

## Limbs whose rest direction changes between a T and an A pose, and the bone they point to.
const _POINTS_TO: Dictionary[String, String] = {
	"UpperArm": "LowerArm",
	"LowerArm": "Hand",
	"Hand": "MiddleProximal",
	"UpperLeg": "LowerLeg",
	"LowerLeg": "Foot",
	"ThumbMetacarpal": "ThumbProximal",
	"ThumbProximal": "ThumbDistal",
	"IndexProximal": "IndexIntermediate",
	"IndexIntermediate": "IndexDistal",
	"MiddleProximal": "MiddleIntermediate",
	"MiddleIntermediate": "MiddleDistal",
	"RingProximal": "RingIntermediate",
	"RingIntermediate": "RingDistal",
	"LittleProximal": "LittleIntermediate",
	"LittleIntermediate": "LittleDistal",
}
## Above this turn a limb is no T or A pose and the clips would come out broken.
const _WIDEST_REST_TURN: float = deg_to_rad(125.0)
const _LONGEST_JUMP: int = 30


class Rig:
	var skeleton: Skeleton3D
	var bones: Dictionary[StringName, int] = {}
	var parents := PackedInt32Array()
	var rests: Array[Transform3D] = []
	var global_rests: Array[Transform3D] = []
	## From the axes of the body (right, up, back) to those of the skeleton.
	var frame := Basis.IDENTITY
	var leg_length: float = 0.0


	func place(bone_name: StringName) -> Vector3:
		return global_rests[bones[bone_name]].origin


	## Direction towards another bone, seen from the body.
	func direction(from: StringName, to: StringName) -> Vector3:
		return frame.transposed() * (place(to) - place(from)).normalized()


## Bones of the target that receive a movement, and of the source that give it.
class Link:
	var source: int
	var target: int
	## Applied after the movement of the source: brings the rest of one to that of the other.
	var to_target := Basis.IDENTITY
	var source_rest_inverse := Basis.IDENTITY
	var moves: bool = false


## The keys of the source are kept; between distant ones there are at least these poses a second.
var frames_per_second: float = 30.0
## Keys that can be guessed from the others with less error than this are removed: radians for
## turns and share of the leg for places. 0 keeps them all. Animation.optimize() is not used
## because it also removes the ends of a movement.
var key_tolerance: float = 0.001

var _source: Rig
var _target: Rig
var _links: Array[Link] = []
var _ratio: float = 1.0
## Brings the soles to the height of the rest pose when both bodies stand the same way.
var _standing_offset := Vector3.ZERO
var _problems := PackedStringArray()
var _notes := PackedStringArray()


## Returns false, with the reasons in [method get_problems], if the clips would come out broken.
func setup(
	source: Skeleton3D,
	target: Skeleton3D,
	source_map: BoneMap = null,
	target_map: BoneMap = null,
) -> bool:
	_problems.clear()
	_notes.clear()
	_links.clear()
	_source = _read_rig(source, source_map, "Source")
	_target = _read_rig(target, target_map, "Target")

	if not _problems.is_empty():
		return false

	_ratio = _target.leg_length / _source.leg_length
	_standing_offset = Vector3.ZERO
	_link_bones()

	if _problems.is_empty():
		_level_feet()

	return _problems.is_empty()


## Why these two skeletons cannot share clips. Empty when they can.
func get_problems() -> PackedStringArray:
	return _problems.duplicate()


## What is lost without breaking the clip, such as bones without a pair.
func get_notes() -> PackedStringArray:
	return _notes.duplicate()


func get_linked_bone_count() -> int:
	return _links.size()


## [param target_path] goes from the root node of the player to the target skeleton.
## [param clips] empty takes all of them.
func retarget_library(
	library: AnimationLibrary,
	target_path: NodePath,
	clips: Array[StringName] = [],
) -> AnimationLibrary:
	if library == null or _links.is_empty():
		return null

	var result := AnimationLibrary.new()

	for clip: StringName in library.get_animation_list():
		if clips.is_empty() or clip in clips:
			result.add_animation(clip, retarget(library.get_animation(clip), target_path))

	return result


func retarget(animation: Animation, target_path: NodePath) -> Animation:
	if animation == null or _links.is_empty():
		return null

	var result := Animation.new()
	result.length = animation.length
	result.loop_mode = animation.loop_mode
	result.step = animation.step

	for marker: StringName in animation.get_marker_names():
		result.add_marker(marker, animation.get_marker_time(marker))

	var moved: Array[int] = []
	var turned: Array[int] = []

	for link: Link in _links:
		var path := NodePath(
			"%s:%s" % [target_path, _target.skeleton.get_bone_name(link.target)]
		)
		turned.append(_add_track(result, Animation.TYPE_ROTATION_3D, path))
		moved.append(_add_track(result, Animation.TYPE_POSITION_3D, path) if link.moves else -1)

	var tracks := _read_tracks(animation)

	var times := _read_times(animation, tracks)
	var locals: Array[Array] = []

	for link: Link in _links:
		locals.append([])

	for time: float in times:
		_collect(_solve(_sample(animation, tracks, time)), locals)

	for index: int in _links.size():
		_write_turns(result, turned[index], times, locals[index])

		if moved[index] >= 0:
			_write_places(result, moved[index], times, locals[index])

	result.set_meta(GROUND_SPEED, measure_ground_speed(animation))

	return result


## Metres per second at which the feet of a clip made in place push the floor back, measured on
## the target. Moving the body at this speed is what keeps them from sliding. 0 if they do not.
func measure_ground_speed(animation: Animation) -> float:
	if animation == null or _links.is_empty() or animation.length <= 0.0:
		return 0.0

	var tracks := _read_tracks(animation)
	var steps := maxi(ceili(animation.length * 60.0), 2)
	var size := _target.skeleton.global_basis.get_scale().y if (
		_target.skeleton.is_inside_tree()
	) else 1.0
	var up := _target.frame.y
	var speeds := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var before: Array[Transform3D] = []

	for step: int in steps + 1:
		var poses := _solve(_sample(animation, tracks, animation.length * step / steps))

		for foot: StringName in [&"LeftFoot", &"RightFoot"]:
			if before.is_empty():
				continue

			var bone := _target.bones[foot]
			var sole := _target.global_rests[bone].affine_inverse() * (
				_target.place(foot).slide(up) - _target.frame.z * _target.leg_length * 0.14
			)
			var now := poses[bone] * sole
			var way := (now - before[bone] * sole).slide(up)
			speeds.append(way.dot(_target.frame.z) * size * steps / animation.length)
			heights.append(now.dot(up))

		before = poses

	# While the sole is down; the middle one, as the ends of the contact roll.
	var floor_height := heights.duplicate()
	floor_height.sort()
	var limit := floor_height[0] + _target.leg_length * 0.02
	var held: Array[float] = []

	for index: int in speeds.size():
		if heights[index] <= limit:
			held.append(speeds[index])

	held.sort()
	var middle := held[held.size() / 2]
	return middle if absf(middle) > 0.05 else 0.0


func _add_track(animation: Animation, type: Animation.TrackType, path: NodePath) -> int:
	var track := animation.add_track(type)
	animation.track_set_path(track, path)
	return track


func _read_rig(skeleton: Skeleton3D, bone_map: BoneMap, label: String) -> Rig:
	var rig := Rig.new()
	rig.skeleton = skeleton

	if skeleton == null or skeleton.get_bone_count() == 0:
		_problems.append("%s: there is no skeleton with bones." % label)
		return rig

	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)
	var missing := NucleusHumanoidBoneMap3D.get_missing_bones(skeleton, mapping)

	if not missing.is_empty():
		_problems.append(
			"%s: bones without a pair: %s. Set them in a BoneMap." % [label, ", ".join(missing)]
		)
		return rig

	for bone: int in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		rig.parents.append(parent)
		rig.rests.append(skeleton.get_bone_rest(bone))
		rig.global_rests.append(skeleton.get_bone_global_rest(bone))

	for index: int in mapping.profile.bone_size:
		var bone_name := mapping.profile.get_bone_name(index)
		var bone := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, bone_name)

		if bone >= 0:
			rig.bones[bone_name] = bone

	_measure(rig, mapping, label)
	return rig


func _measure(rig: Rig, mapping: BoneMap, label: String) -> void:
	rig.leg_length = (
		rig.place(&"LeftUpperLeg").distance_to(rig.place(&"LeftLowerLeg"))
		+ rig.place(&"LeftLowerLeg").distance_to(rig.place(&"LeftFoot"))
	)
	rig.frame = NucleusHumanoidBoneMap3D.get_body_frame(rig.skeleton, mapping)

	if is_zero_approx(rig.frame.determinant()) or is_zero_approx(rig.leg_length):
		_problems.append("%s: the rest pose does not stand on two legs." % label)


func _link_bones() -> void:
	var turns: Dictionary[StringName, Basis] = {}
	var alone := PackedStringArray()

	for bone_name: StringName in _target.bones:
		var giver := _giver(bone_name)

		if giver == &"":
			alone.append(bone_name)
			continue

		var turn := _rest_turn(bone_name, turns)
		turns[bone_name] = turn

		if turn.get_rotation_quaternion().get_angle() > _WIDEST_REST_TURN:
			_problems.append(
				"%s rests in an opposite direction: use a T or A rest pose." % bone_name
			)

		var link := Link.new()
		link.source = _source.bones[giver]
		link.target = _target.bones[bone_name]
		link.moves = bone_name == &"Hips" or bone_name == &"Root"
		link.source_rest_inverse = _turn_of(_source.global_rests[link.source]).inverse()
		link.to_target = (
			turn * _target.frame.transposed() * _turn_of(_target.global_rests[link.target])
		)
		_links.append(link)

	# A parent has to be solved before what hangs from it.
	_links.sort_custom(func(a: Link, b: Link) -> bool: return a.target < b.target)

	if not alone.is_empty():
		_notes.append("Stay still, the source has no such bones: %s." % _names(alone))

	var unused := PackedStringArray()

	for bone_name: StringName in _source.bones:
		if not _target.bones.has(bone_name):
			unused.append(bone_name)

	if not unused.is_empty():
		_notes.append("Not used, the target has no such bones: %s." % _names(unused))


## Each name once, without its side.
func _names(bone_names: PackedStringArray) -> String:
	var result := PackedStringArray()

	for bone_name: String in bone_names:
		var plain := bone_name.trim_prefix("Left").trim_prefix("Right")

		if not result.has(plain):
			result.append(plain)

	return ", ".join(result)


## The highest bone of a short torso follows the highest one of a long torso.
func _giver(bone_name: StringName) -> StringName:
	if (
		bone_name == &"Chest"
		and not _target.bones.has(&"UpperChest")
		and _source.bones.has(&"UpperChest")
	):
		return &"UpperChest"

	if bone_name == &"UpperChest" and not _source.bones.has(bone_name):
		return &"Chest" if _source.bones.has(&"Chest") else &""

	return bone_name if _source.bones.has(bone_name) else &""


## Turn that puts a limb of the target, at rest, in the direction of that of the source.
func _rest_turn(bone_name: StringName, turns: Dictionary[StringName, Basis]) -> Basis:
	var side := "Left" if bone_name.begins_with("Left") else "Right"
	var limb := String(bone_name).trim_prefix(side)

	if not _POINTS_TO.has(limb) and "Distal" not in limb:
		return Basis.IDENTITY

	var end := StringName(side + _POINTS_TO.get(limb, ""))

	if _target.bones.has(end) and _source.bones.has(end):
		var from := _target.direction(bone_name, end)
		var to := _source.direction(bone_name, end)

		if from.dot(to) > -0.999:
			return Basis(Quaternion(from, to))

		return Basis(Vector3.BACK, PI)

	# Without a bone to point to, as the limb it hangs from.
	var parent := _target.parents[_target.bones[bone_name]]

	while parent >= 0:
		for other: StringName in turns:
			if _target.bones[other] == parent:
				return turns[other]

		parent = _target.parents[parent]

	return Basis.IDENTITY


func _level_feet() -> void:
	var standing := _solve(_source.global_rests)
	var up := _target.frame.y
	var wanted := 0.0
	var reached := 0.0

	for foot: StringName in [&"LeftFoot", &"RightFoot"]:
		wanted += _target.place(foot).dot(up) * 0.5
		reached += standing[_target.bones[foot]].origin.dot(up) * 0.5

	_standing_offset = up * (wanted - reached)


func _turn_of(transform: Transform3D) -> Basis:
	return transform.basis.orthonormalized()


## For each bone of the source, its position, rotation and scale tracks, or -1.
func _read_tracks(animation: Animation) -> Array[PackedInt32Array]:
	var result: Array[PackedInt32Array] = []

	for bone: int in _source.parents.size():
		result.append(PackedInt32Array([-1, -1]))

	for track: int in animation.get_track_count():
		var type := animation.track_get_type(track)
		var bone := _source.skeleton.find_bone(
			animation.track_get_path(track).get_concatenated_subnames()
		)

		if bone < 0 or not animation.track_is_enabled(track):
			continue

		if type == Animation.TYPE_POSITION_3D:
			result[bone][0] = track
		elif type == Animation.TYPE_ROTATION_3D:
			result[bone][1] = track

	return result


func _read_times(animation: Animation, tracks: Array[PackedInt32Array]) -> PackedFloat32Array:
	var all := PackedFloat32Array([0.0, animation.length])

	for pair: PackedInt32Array in tracks:
		for track: int in pair:
			for key: int in animation.track_get_key_count(track) if track >= 0 else 0:
				all.append(clampf(animation.track_get_key_time(track, key), 0.0, animation.length))

	all.sort()
	var result := PackedFloat32Array([0.0])

	for time: float in all:
		var last := result[-1]

		if time - last < 0.001:
			continue

		var parts := ceili((time - last) * frames_per_second - 0.01)

		for part: int in range(1, parts):
			result.append(lerpf(last, time, float(part) / parts))

		result.append(time)

	return result


func _sample(
	animation: Animation,
	tracks: Array[PackedInt32Array],
	time: float,
) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	poses.resize(tracks.size())

	for bone: int in tracks.size():
		var pose := _source.rests[bone]

		if tracks[bone][0] >= 0:
			pose.origin = (
				animation.position_track_interpolate(tracks[bone][0], time)
				* _source.skeleton.motion_scale
			)

		if tracks[bone][1] >= 0:
			pose.basis = Basis(
				animation.rotation_track_interpolate(tracks[bone][1], time)
			).scaled_local(_source.rests[bone].basis.get_scale())

		var parent := _source.parents[bone]
		poses[bone] = poses[parent] * pose if parent >= 0 else pose

	return poses


## Poses of the target, in skeleton space, for those of the source.
func _solve(source_poses: Array[Transform3D]) -> Array[Transform3D]:
	var into_body := _source.frame.transposed()
	var poses: Array[Transform3D] = []
	poses.resize(_target.parents.size())
	var next := 0

	for bone: int in poses.size():
		var parent := _target.parents[bone]
		var above := poses[parent] if parent >= 0 else Transform3D.IDENTITY
		poses[bone] = above * _target.rests[bone]

		if next >= _links.size() or _links[next].target != bone:
			continue

		var link := _links[next]
		var given := source_poses[link.source]
		var movement := into_body * _turn_of(given) * link.source_rest_inverse * _source.frame
		var size := poses[bone].basis.get_scale()
		poses[bone].basis = (
			(_target.frame * movement * link.to_target).orthonormalized().scaled_local(size)
		)

		if link.moves:
			var way := given.origin - _source.global_rests[link.source].origin
			poses[bone].origin = (
				_target.global_rests[bone].origin + _target.frame * (into_body * way) * _ratio
			)

			if bone == _target.bones[&"Hips"]:
				poses[bone].origin += _standing_offset

		next += 1

	return poses


func _collect(poses: Array[Transform3D], locals: Array[Array]) -> void:
	for index: int in _links.size():
		var bone := _links[index].target
		var parent := _target.parents[bone]
		var above := poses[parent] if parent >= 0 else Transform3D.IDENTITY
		locals[index].append(above.affine_inverse() * poses[bone])


func _write_turns(
	animation: Animation, track: int, times: PackedFloat32Array, poses: Array,
) -> void:
	var turns: Array[Quaternion] = []

	for pose: Transform3D in poses:
		turns.append(pose.basis.get_rotation_quaternion())

	var is_close := func(first: int, last: int, middle: int) -> bool:
		var share := inverse_lerp(times[first], times[last], times[middle])
		return turns[first].slerp(turns[last], share).angle_to(turns[middle]) <= key_tolerance

	for key: int in _pick_keys(times.size(), is_close):
		animation.rotation_track_insert_key(track, times[key], turns[key])


func _write_places(
	animation: Animation, track: int, times: PackedFloat32Array, poses: Array,
) -> void:
	var margin := key_tolerance * _target.leg_length
	var is_close := func(first: int, last: int, middle: int) -> bool:
		var share := inverse_lerp(times[first], times[last], times[middle])
		var guess: Vector3 = poses[first].origin.lerp(poses[last].origin, share)
		return guess.distance_to(poses[middle].origin) <= margin

	for key: int in _pick_keys(times.size(), is_close):
		animation.position_track_insert_key(
			track, times[key], poses[key].origin / _target.skeleton.motion_scale
		)


## Jumps over as many poses as can be guessed from both ends of the jump.
func _pick_keys(count: int, is_close: Callable) -> PackedInt32Array:
	var keys := PackedInt32Array([0])

	if key_tolerance <= 0.0:
		return PackedInt32Array(range(count))

	while keys[-1] < count - 1:
		var first := keys[-1]
		var last := first + 1

		while last + 1 < count and last - first < _LONGEST_JUMP:
			if not _is_jump_close(first, last + 1, is_close):
				break

			last += 1

		keys.append(last)

	return keys


func _is_jump_close(first: int, last: int, is_close: Callable) -> bool:
	for middle: int in range(first + 1, last):
		if not is_close.call(first, last, middle):
			return false

	return true
