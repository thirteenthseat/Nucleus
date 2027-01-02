extends RefCounted
## Small humanoid skeletons that differ in names, units, axes and rest pose, as imported ones do.

const UNREAL: Dictionary[String, String] = {
	"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "Neck": "neck_01", "Head": "Head",
	"UpperArm": "upperarm_%s", "LowerArm": "lowerarm_%s", "Hand": "hand_%s",
	"UpperLeg": "thigh_%s", "LowerLeg": "calf_%s", "Foot": "foot_%s",
}
const MIXAMO: Dictionary[String, String] = {
	"Hips": "mixamorig_Hips", "Spine": "mixamorig_Spine", "Chest": "mixamorig_Spine1",
	"Neck": "mixamorig_Neck", "Head": "mixamorig_Head",
	"UpperArm": "mixamorig_%sArm", "LowerArm": "mixamorig_%sForeArm", "Hand": "mixamorig_%sHand",
	"UpperLeg": "mixamorig_%sUpLeg", "LowerLeg": "mixamorig_%sLeg", "Foot": "mixamorig_%sFoot",
}
const LEG: float = 0.84


## [param axes] turns the model inside its skeleton and [param units] is its size in metres; the
## skeleton node undoes both, so every rig stands on its origin looking to -Z.
static func build(
	names: Dictionary[String, String], has_t_pose: bool, units: float = 1.0,
	axes: Basis = Basis.IDENTITY,
) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.transform.basis = axes.transposed().scaled(Vector3.ONE / units)
	var hips := _add(skeleton, names["Hips"], -1, Vector3(0.0, 0.95, 0.0), Vector3.UP, units, axes)
	var spine := _add(skeleton, names["Spine"], hips, Vector3(0, 1.1, 0), Vector3.UP, units, axes)
	var chest := _add(skeleton, names["Chest"], spine, Vector3(0, 1.3, 0), Vector3.UP, units, axes)
	var neck := _add(skeleton, names["Neck"], chest, Vector3(0, 1.5, 0), Vector3.UP, units, axes)
	_add(skeleton, names["Head"], neck, Vector3(0, 1.6, 0), Vector3.UP, units, axes)

	for side: float in [-1.0, 1.0]:
		var tag := ("l" if side < 0.0 else "r") if names == UNREAL else (
			"Left" if side < 0.0 else "Right"
		)
		var way := Vector3(side, 0, 0) if has_t_pose else Vector3(side * 0.3, -1, 0).normalized()
		var at := Vector3(side * 0.18, 1.42, 0)
		var bone := _add(skeleton, names["UpperArm"] % tag, chest, at, way, units, axes)
		bone = _add(skeleton, names["LowerArm"] % tag, bone, at + way * 0.28, way, units, axes)
		_add(skeleton, names["Hand"] % tag, bone, at + way * 0.54, way, units, axes)
		at = Vector3(side * 0.1, 0.93, 0)
		bone = _add(skeleton, names["UpperLeg"] % tag, hips, at, Vector3.DOWN, units, axes)
		at.y = 0.51
		bone = _add(skeleton, names["LowerLeg"] % tag, bone, at, Vector3.DOWN, units, axes)
		at.y = 0.09
		_add(skeleton, names["Foot"] % tag, bone, at, Vector3.FORWARD, units, axes)

	skeleton.reset_bone_poses()
	return skeleton


static func _add(
	skeleton: Skeleton3D, bone_name: String, parent: int, at: Vector3, way: Vector3,
	units: float, axes: Basis,
) -> int:
	var bone := skeleton.add_bone(bone_name)
	var turn := (
		Basis(Vector3.RIGHT, PI) if way == Vector3.DOWN else Basis(Quaternion(Vector3.UP, way))
	)
	var place := Transform3D(axes * turn, axes * at * units)
	skeleton.set_bone_meta(bone, &"place", place)

	if parent >= 0:
		skeleton.set_bone_parent(bone, parent)
		var above: Transform3D = skeleton.get_bone_meta(parent, &"place")
		place = above.affine_inverse() * place

	skeleton.set_bone_rest(bone, place)
	return bone
