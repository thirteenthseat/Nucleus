@tool
class_name NucleusHumanoidBoneMap3D
extends RefCounted
## Fills a native BoneMap for a humanoid Skeleton3D whose bones have any usual names.
##
## Names give the limbs; the hierarchy gives the torso and what the names leave open.
## The result is an ordinary BoneMap: correct it by hand and pass it back as [param authored].

const SIDES: Array[String] = ["Left", "Right"]
const REQUIRED: Array[StringName] = [
	&"Hips", &"Head",
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightUpperArm", &"RightLowerArm", &"RightHand",
	&"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot",
	&"RightUpperLeg", &"RightLowerLeg", &"RightFoot",
]

const _PREFIXES: Array[String] = [
	"cc_base_", "bip001_", "bip01_", "mixamorig_", "deform_", "def_", "metarig_", "rig_",
	"bone_", "jnt_", "j_",
]
const _HELPERS: Array[String] = [
	"twist", "roll", "ik", "pole", "target", "ctrl", "leaf", "end", "tip", "nub", "socket",
]
const _LIMBS: Dictionary[String, Array] = {
	"Shoulder": ["shoulder", "clavicle", "collar"],
	"UpperArm": ["upperarm", "uparm", "arm", "humerus"],
	"LowerArm": ["lowerarm", "forearm", "elbow", "radius", "ulna"],
	"Hand": ["hand", "wrist", "palm"],
	"UpperLeg": ["upperleg", "upleg", "thigh", "femur"],
	"LowerLeg": ["lowerleg", "leg", "knee", "calf", "shin", "tibia"],
	"Foot": ["foot", "ankle"],
	"Toes": ["toe", "toes", "toebase", "ball"],
}
## A single bone for all the fingers follows the middle one.
const _FINGERS: Dictionary[String, Array] = {
	"Thumb": ["thumb"],
	"Index": ["index"],
	"Middle": ["middle", "fingers"],
	"Ring": ["ring"],
	"Little": ["little", "pinky"],
}

const _AXIS_SNAP: float = 0.94
const _THUMB_JOINTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const _FINGER_JOINTS: Array[String] = ["Proximal", "Intermediate", "Distal"]


static func suggest(skeleton: Skeleton3D, authored: BoneMap = null) -> BoneMap:
	var result := BoneMap.new()
	result.profile = SkeletonProfileHumanoid.new()

	if skeleton == null:
		return result

	var found: Dictionary[StringName, int] = {}
	_find_limbs(skeleton, found)
	_find_torso(skeleton, found)
	_find_fingers(skeleton, found)

	for index: int in result.profile.bone_size:
		var bone_name := result.profile.get_bone_name(index)
		var chosen := _authored_bone(skeleton, authored, bone_name)

		if chosen == &"" and found.has(bone_name):
			chosen = skeleton.get_bone_name(found[bone_name])

		if chosen != &"":
			result.set_skeleton_bone_name(bone_name, chosen)

	return result


## Bones without which a body cannot borrow clips.
static func get_missing_bones(skeleton: Skeleton3D, bone_map: BoneMap) -> PackedStringArray:
	var missing := PackedStringArray()

	for bone_name: StringName in REQUIRED:
		if find_bone(skeleton, bone_map, bone_name) < 0:
			missing.append(bone_name)

	return missing


## Index in [param skeleton] of a bone of the profile, or -1.
static func find_bone(skeleton: Skeleton3D, bone_map: BoneMap, bone_name: StringName) -> int:
	if skeleton == null or bone_map == null or bone_map.profile == null:
		return -1

	if bone_map.profile.find_bone(bone_name) < 0:
		return -1

	var mapped := bone_map.get_skeleton_bone_name(bone_name)
	return skeleton.find_bone(mapped) if mapped != &"" else -1


## Right, up and back of the body at rest, in the axes of the skeleton, whatever way it looks.
## All zeros when the rest pose does not stand on two legs.
static func get_body_frame(skeleton: Skeleton3D, bone_map: BoneMap) -> Basis:
	var nowhere := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	var places: Array[Vector3] = []

	for bone_name: StringName in [&"Hips", &"Head", &"LeftUpperLeg", &"RightUpperLeg"]:
		var bone := find_bone(skeleton, bone_map, bone_name)

		if bone < 0:
			return nowhere

		places.append(skeleton.get_bone_global_rest(bone).origin)

	var up := _snap_to_axis(places[1] - places[0])

	if up.is_zero_approx():
		return nowhere

	var right := _snap_to_axis((places[3] - places[2]).slide(up)).slide(up).normalized()
	return Basis(right, up, right.cross(up)) if not right.is_zero_approx() else nowhere


## Bodies are modelled along an axis: a head a little ahead must not tilt everything.
static func _snap_to_axis(direction: Vector3) -> Vector3:
	var unit := direction.normalized()
	var longest := unit.abs().max_axis_index()
	var axis := Vector3.ZERO
	axis[longest] = signf(unit[longest])
	return axis if unit.dot(axis) > _AXIS_SNAP else unit


## -1 left, 1 right, 0 neither.
static func get_side(bone_name: String) -> int:
	var lower := bone_name.to_lower()

	if "left" in lower:
		return -1

	if "right" in lower:
		return 1

	var parts := _separate(lower).split("_", false)

	if parts.has("l"):
		return -1

	return 1 if parts.has("r") else 0


## The name without namespace, prefix of the tool, side or separators.
static func get_plain_name(bone_name: String) -> String:
	var value := bone_name.to_lower()
	value = _separate(value.substr(value.rfind(":") + 1))

	for prefix: String in _PREFIXES:
		if value.begins_with(prefix):
			value = value.substr(prefix.length())
			break

	value = value.replace("left", "").replace("right", "")
	var parts := PackedStringArray()

	for part: String in value.split("_", false):
		if part != "l" and part != "r":
			parts.append(part)

	return "".join(parts)


static func _separate(value: String) -> String:
	return value.replace("-", "_").replace(".", "_").replace(" ", "_")


static func _authored_bone(
	skeleton: Skeleton3D,
	authored: BoneMap,
	bone_name: StringName,
) -> StringName:
	var bone := find_bone(skeleton, authored, bone_name)
	return StringName(skeleton.get_bone_name(bone)) if bone >= 0 else &""


static func _is_helper(skeleton: Skeleton3D, bone: int) -> bool:
	for part: String in _separate(skeleton.get_bone_name(bone).to_lower()).split("_", false):
		for helper: String in _HELPERS:
			if part == helper or (helper.length() > 3 and part.ends_with(helper)):
				return true

	return false


static func _find_limbs(skeleton: Skeleton3D, found: Dictionary[StringName, int]) -> void:
	for bone: int in skeleton.get_bone_count():
		var side := get_side(skeleton.get_bone_name(bone))

		if side == 0 or _is_helper(skeleton, bone):
			continue

		var plain := get_plain_name(skeleton.get_bone_name(bone))

		for limb: String in _LIMBS:
			var key := StringName(SIDES[0 if side < 0 else 1] + limb)

			if plain in _LIMBS[limb] and not found.has(key):
				found[key] = bone

	for side: String in SIDES:
		_complete_limb(skeleton, found, side, ["Foot", "LowerLeg", "UpperLeg"])
		_complete_limb(skeleton, found, side, ["Hand", "LowerArm", "UpperArm"])


## Names such as "leg" or "arm" mean different bones in each tool: the chain decides.
static func _complete_limb(
	skeleton: Skeleton3D,
	found: Dictionary[StringName, int],
	side: String,
	chain: Array[String],
) -> void:
	var end := StringName(side + chain[0])
	var middle := StringName(side + chain[1])
	var root := StringName(side + chain[2])

	if not found.has(end) or (found.has(middle) and found.has(root)):
		return

	var middle_bone := skeleton.get_bone_parent(found[end])
	var root_bone := skeleton.get_bone_parent(middle_bone) if middle_bone >= 0 else -1

	if root_bone < 0:
		return

	found[middle] = middle_bone
	found[root] = root_bone


static func _find_torso(skeleton: Skeleton3D, found: Dictionary[StringName, int]) -> void:
	for bone: int in skeleton.get_bone_count():
		var plain := get_plain_name(skeleton.get_bone_name(bone))

		if _is_helper(skeleton, bone):
			continue

		if plain in ["hips", "hip", "pelvis"]:
			_keep_first(found, &"Hips", bone)
		elif plain in ["head", "skull", "cranium"]:
			_keep_first(found, &"Head", bone)
		elif plain.begins_with("neck"):
			_keep_first(found, &"Neck", bone)
		elif plain in ["root", "master", "reference"] and skeleton.get_bone_parent(bone) < 0:
			_keep_first(found, &"Root", bone)

	if not found.has(&"Hips") and found.has(&"LeftUpperLeg"):
		var parent := skeleton.get_bone_parent(found[&"LeftUpperLeg"])

		if parent >= 0:
			found[&"Hips"] = parent

	if not found.has(&"Hips"):
		return

	var top: int = found.get(&"Neck", found.get(&"Head", -1))
	var chain: Array[int] = []
	var current := skeleton.get_bone_parent(top) if top >= 0 else -1

	while current >= 0 and current != found[&"Hips"]:
		chain.push_front(current)
		current = skeleton.get_bone_parent(current)

	if current < 0 or chain.is_empty():
		return

	found[&"Spine"] = chain[0]

	if chain.size() >= 2:
		found[&"Chest"] = chain[chain.size() / 2]

	if chain.size() >= 3:
		found[&"UpperChest"] = chain[-1]


static func _find_fingers(skeleton: Skeleton3D, found: Dictionary[StringName, int]) -> void:
	for side_index: int in SIDES.size():
		var hand: int = found.get(StringName(SIDES[side_index] + "Hand"), -1)

		if hand < 0:
			continue

		for finger: String in _FINGERS:
			var joints: Array[int] = []

			# A bone never comes before its parent, so the joints are found from the palm out.
			for bone: int in skeleton.get_bone_count():
				if _is_finger(skeleton, bone, hand, _FINGERS[finger]):
					joints.append(bone)

			var names := _THUMB_JOINTS if finger == "Thumb" else _FINGER_JOINTS

			for joint: int in mini(joints.size(), names.size()):
				found[StringName(SIDES[side_index] + finger + names[joint])] = joints[joint]


static func _is_finger(skeleton: Skeleton3D, bone: int, hand: int, words: Array) -> bool:
	if _is_helper(skeleton, bone):
		return false

	var plain := get_plain_name(skeleton.get_bone_name(bone)).trim_prefix("hand")

	if "metacarpal" in plain and "thumb" not in plain:
		return false

	plain = plain.trim_prefix("finger") if not plain.begins_with("fingers") else plain

	for word: String in words:
		if plain.begins_with(word):
			return _hangs_from(skeleton, bone, hand)

	return false


static func _hangs_from(skeleton: Skeleton3D, bone: int, ancestor: int) -> bool:
	var current := skeleton.get_bone_parent(bone)

	while current >= 0:
		if current == ancestor:
			return true

		current = skeleton.get_bone_parent(current)

	return false


static func _keep_first(
	found: Dictionary[StringName, int],
	bone_name: StringName,
	bone: int,
) -> void:
	if not found.has(bone_name):
		found[bone_name] = bone
