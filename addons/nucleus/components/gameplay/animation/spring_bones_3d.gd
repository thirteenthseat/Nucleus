@tool
class_name NucleusSpringBones3D
extends SkeletonModifier3D
## Sets up a native SpringBoneSimulator3D for the hair, tails and cloth of a model: it finds their
## bones, fits the forces to the size of the skeleton and keeps them out of the body.
##
## Child of the Skeleton3D, after everything else. Use one node for each kind of thing: what one
## names in [member roots] is left alone by the others.

const _TELEPORT: float = 2.0
const _ENDS: Array[String] = ["end", "leaf", "tip", "nub"]
## Radii of the body, in lengths from the hips to the head.
const _HEAD_RADIUS: float = 0.17
const _BODY_RADIUS: float = 0.2
const _LEG_RADIUS: float = 0.13

## First bone of each chain. Empty, the bones are looked for by their names.
@export var roots: Array[StringName] = []
## Parts of a name that hangs: any word of the bone that starts like one of these.
@export var name_parts: PackedStringArray = [
	"hair", "ponytail", "pigtail", "braid", "bang", "fringe", "tail", "skirt", "dress", "cape",
	"cloak", "coat", "cloth", "scarf", "ribbon", "strap", "tassel", "antenna", "earring",
]

@export_group("Movement")
## How much it wants to go back to the pose of the clip.
@export_range(0.0, 4.0, 0.01, "or_greater") var stiffness: float = 0.6
## How soon it stops swinging.
@export_range(0.0, 1.0, 0.01) var drag: float = 0.35
@export_range(0.0, 4.0, 0.01, "or_greater") var gravity: float = 0.15
## Push in the axes of the world. It may change while playing.
@export var wind := Vector3.ZERO:
	set(value):
		wind = value
		_aim_forces()
## A vehicle or a lift whose movement is not felt. May be left empty.
@export var moves_with: Node3D

@export_group("Body")
@export var avoid_body: bool = true
@export var bone_map: BoneMap
## Thickness of each chain.
@export_range(0.0, 0.2, 0.005, "suffix:m") var radius: float = 0.02

var _springs: SpringBoneSimulator3D
## What the springs take as still. It has the size of the skeleton, because the native node mixes
## the lengths of the bones with metres.
var _still := Node3D.new()
## A metre in the units of the skeleton.
var _metre: float = 1.0
var _was_processed: bool = false
var _has_place: bool = false
var _last_place := Transform3D.IDENTITY
var _last_carrier := Transform3D.IDENTITY


func _init() -> void:
	add_child(_still, false, INTERNAL_MODE_FRONT)
	_still.top_level = true


func _ready() -> void:
	if not Engine.is_editor_hint():
		rebuild.call_deferred()


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is Skeleton3D:
		return []

	return ["Place this node directly below the Skeleton3D."]


## Reads the skeleton again. Call it after changing the model or any value.
func rebuild() -> bool:
	if is_instance_valid(_springs):
		_springs.queue_free()

	_springs = null
	_has_place = false
	var skeleton := get_skeleton()

	if skeleton == null or not is_inside_tree():
		return false

	var chains := find_chains()

	if chains.is_empty():
		push_warning("Spring bones: nothing that hangs was found. Name its first bones in roots.")
		return false

	_springs = SpringBoneSimulator3D.new()
	_springs.name = "Springs"
	skeleton.add_child(_springs)
	skeleton.move_child(_springs, get_index() + 1)
	_springs.setting_count = chains.size()
	# Metres, in the units of the skeleton.
	var size := skeleton.global_basis.get_scale().y
	_metre = 1.0 / size if size > 0.0 else 1.0

	for index: int in chains.size():
		_set_chain(skeleton, index, chains[index])

	if avoid_body:
		_add_body(skeleton, chains)

	_springs.modification_processed.connect(_on_springs_processed)
	return true


## Forgets the swing. For teleports, respawns and cuts.
func reset() -> void:
	_has_place = false

	if is_instance_valid(_springs):
		_springs.reset()


## The native node, for curves or more collisions, in the units of the skeleton.
## [method rebuild] makes another one.
func get_springs() -> SpringBoneSimulator3D:
	return _springs


## Bones of each chain, from the first to the last one. A branch is a chain of its own.
func find_chains() -> Array[PackedInt32Array]:
	var chains: Array[PackedInt32Array] = []
	var skeleton := get_skeleton()

	if skeleton == null:
		return chains

	for bone: int in _find_roots(skeleton):
		_follow(skeleton, bone, chains)

	return chains


func _find_roots(skeleton: Skeleton3D) -> PackedInt32Array:
	var found := PackedInt32Array()

	for bone_name: StringName in roots:
		var bone := skeleton.find_bone(bone_name)

		if bone >= 0:
			found.append(bone)
		else:
			push_warning("Spring bones: there is no bone '%s'." % bone_name)

	if not roots.is_empty():
		return found

	var taken := _get_taken(skeleton)
	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)

	for bone: int in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		var parent := skeleton.get_bone_parent(bone)

		if (
			_hangs(bone_name)
			and not (parent >= 0 and _hangs(skeleton.get_bone_name(parent)))
			and not taken.has(bone_name)
			and mapping.find_profile_bone_name(bone_name) == &""
		):
			found.append(bone)

	return found


func _get_taken(skeleton: Skeleton3D) -> Array[StringName]:
	var taken: Array[StringName] = []

	for node: Node in skeleton.get_children():
		if node is NucleusSpringBones3D and node != self:
			taken.append_array((node as NucleusSpringBones3D).roots)

	return taken


func _hangs(bone_name: String) -> bool:
	for word: String in _get_words(bone_name):
		for part: String in name_parts:
			if word.begins_with(part):
				return true

	return false


func _get_words(bone_name: String) -> PackedStringArray:
	var plain := bone_name.to_snake_case().to_lower()

	for mark: String in [":", "-", ".", " "]:
		plain = plain.replace(mark, "_")

	return plain.split("_", false)


func _follow(skeleton: Skeleton3D, root: int, chains: Array[PackedInt32Array]) -> void:
	var chain := PackedInt32Array([root])
	var branches := PackedInt32Array()
	var next := skeleton.get_bone_children(root)

	while not next.is_empty():
		for index: int in range(1, next.size()):
			branches.append(next[index])

		chain.append(next[0])
		next = skeleton.get_bone_children(next[0])

	chains.append(chain)

	for branch: int in branches:
		_follow(skeleton, branch, chains)


func _set_chain(skeleton: Skeleton3D, index: int, chain: PackedInt32Array) -> void:
	var last := chain[-1]
	_springs.set_root_bone(index, chain[0])
	_springs.set_end_bone(index, last)
	var is_end := _ENDS.any(
		func(word: String) -> bool: return word in _get_words(skeleton.get_bone_name(last))
	)

	# Without more bones after it, the last one would be stiff.
	if chain.size() == 1 or not is_end:
		var length := skeleton.get_bone_rest(last).origin.length()
		_springs.set_extend_end_bone(index, true)
		_springs.set_end_bone_direction(index, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		_springs.set_end_bone_length(index, length if chain.size() > 1 else 0.1 * _metre)

	_springs.set_stiffness(index, stiffness * _metre)
	_springs.set_drag(index, drag)
	_springs.set_gravity(index, gravity * _metre)
	_springs.set_radius(index, radius * _metre)
	_springs.set_enable_all_child_collisions(index, avoid_body)
	_springs.set_center_from(index, SpringBoneSimulator3D.CENTER_FROM_NODE)
	_springs.set_center_node(index, _springs.get_path_to(_still))


func _add_body(skeleton: Skeleton3D, chains: Array[PackedInt32Array]) -> void:
	var mapping := NucleusHumanoidBoneMap3D.suggest(skeleton, bone_map)
	var hips := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Hips")
	var head := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Head")
	var neck := NucleusHumanoidBoneMap3D.find_bone(skeleton, mapping, &"Neck")

	if mini(hips, head) < 0:
		return

	var low := skeleton.get_bone_global_rest(hips).origin
	var high := skeleton.get_bone_global_rest(head).origin
	var size := low.distance_to(high)
	var up := (high - low).normalized()
	var top := skeleton.get_bone_global_rest(neck).origin if neck >= 0 else high
	var joints := _get_rest_joints(skeleton, chains)
	var thick := radius * _metre
	_add_capsule(skeleton, head, high + up * size * 0.1, high + up * size * 0.2,
		size * _HEAD_RADIUS, joints, thick)
	var chest := skeleton.get_bone_parent(neck if neck >= 0 else head)
	var middle := low.lerp(top, 0.5)
	_add_capsule(skeleton, hips, low, middle, size * _BODY_RADIUS, joints, thick)
	_add_capsule(skeleton, maxi(chest, hips), middle, top - up * size * _BODY_RADIUS,
		size * _BODY_RADIUS, joints, thick)

	for side: String in NucleusHumanoidBoneMap3D.SIDES:
		var thigh := NucleusHumanoidBoneMap3D.find_bone(
			skeleton, mapping, StringName(side + "UpperLeg")
		)
		var knee := NucleusHumanoidBoneMap3D.find_bone(
			skeleton, mapping, StringName(side + "LowerLeg")
		)

		if mini(thigh, knee) >= 0:
			_add_capsule(
				skeleton, thigh, skeleton.get_bone_global_rest(thigh).origin,
				skeleton.get_bone_global_rest(knee).origin, size * _LEG_RADIUS, joints, thick,
			)


## Where the bones are at rest, but for the first ones, which are fixed to the body.
func _get_rest_joints(
	skeleton: Skeleton3D, chains: Array[PackedInt32Array],
) -> PackedVector3Array:
	var joints := PackedVector3Array()

	for chain: PackedInt32Array in chains:
		for index: int in range(1, chain.size()):
			joints.append(skeleton.get_bone_global_rest(chain[index]).origin)

	return joints


## Never so thick that it pushes what hangs when nothing moves.
func _add_capsule(
	skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, wanted: float,
	joints: PackedVector3Array, thick: float,
) -> void:
	var width := wanted

	for joint: Vector3 in joints:
		var nearest := Geometry3D.get_closest_point_to_segment(joint, from, to)
		width = minf(width, joint.distance_to(nearest) - thick)

	if width < wanted * 0.25:
		return

	var along := to - from
	var capsule := SpringBoneCollisionCapsule3D.new()
	capsule.radius = width
	capsule.height = along.length() + width * 2.0
	_springs.add_child(capsule)
	capsule.bone = bone
	var turn := (
		Basis(Quaternion(Vector3.UP, along.normalized()))
		if along.normalized().dot(Vector3.UP) > -0.999 else Basis(Vector3.RIGHT, PI)
	)
	var place := skeleton.get_bone_global_rest(bone).affine_inverse() * Transform3D(
		turn, (from + to) * 0.5
	)
	capsule.position_offset = place.origin
	capsule.rotation_offset = place.basis.get_rotation_quaternion()


func _process_modification_with_delta(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_springs):
		return

	_was_processed = true
	_springs.influence = influence

	if not _springs.active:
		_springs.active = true
		reset()

	_move_still(get_skeleton().global_transform)


func _move_still(place: Transform3D) -> void:
	var carrier := moves_with.global_transform if is_instance_valid(moves_with) else (
		Transform3D.IDENTITY
	)

	var before := _still.global_transform

	if not _has_place:
		_still.global_transform = place
	elif place.origin.distance_to(_last_place.origin) > _TELEPORT:
		# The swing goes with the body, as if it had always been there.
		_still.global_transform = place * _last_place.affine_inverse() * _still.global_transform
	elif carrier != _last_carrier:
		_still.global_transform = (
			carrier * _last_carrier.affine_inverse() * _still.global_transform
		)

	_has_place = true
	_last_place = place
	_last_carrier = carrier

	if _still.global_transform != before:
		_aim_forces()


## The native node measures the forces from what it takes as still.
func _aim_forces() -> void:
	if not is_instance_valid(_springs) or not _still.is_inside_tree():
		return

	var turn := _still.global_basis.orthonormalized().transposed()
	_springs.external_force = turn * wind * _metre

	for index: int in _springs.setting_count:
		_springs.set_gravity_direction(index, turn * Vector3.DOWN)


## It goes after this node: if nobody was before it, this one was switched off.
func _on_springs_processed() -> void:
	if not _was_processed:
		_springs.active = false

	_was_processed = false
