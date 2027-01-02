@tool
class_name NucleusAnimationLibrarySetup3D
extends Node
## Gives a character the clips of another humanoid skeleton, baked once as a native library.
##
## Bake in the editor to keep the file, or call [method bake] while loading. Characters with the
## same skeleton share the same file.

const _MADE_BY := &"nucleus_retargeted"

@export_group("Source")
## Imported scene with a Skeleton3D and an AnimationPlayer.
@export var source_scene: PackedScene:
	set(value):
		source_scene = value
		update_configuration_warnings()
## Only for the bones whose names are not recognized. May be left empty.
@export var source_map: BoneMap
## Empty takes all the clips.
@export var clips: Array[StringName] = []

@export_group("Character")
@export var skeleton: Skeleton3D:
	set(value):
		skeleton = value
		update_configuration_warnings()
## Only for the bones whose names are not recognized. May be left empty.
@export var skeleton_map: BoneMap
@export var animation_player: AnimationPlayer:
	set(value):
		animation_player = value
		update_configuration_warnings()
## The clips play as "library/clip".
@export var library_name: StringName = &"shared"

@export_group("Result")
## Where the editor saves the library. Empty keeps it inside the scene.
@export_file("*.res", "*.tres") var output_path: String = ""

@export_tool_button("Check")
var check_action: Callable = _print_check

@export_tool_button("Bake")
var bake_action: Callable = _bake_in_editor


func _get_configuration_warnings() -> PackedStringArray:
	return _get_missing_parts()


## Problems first, and then what would be lost. Changes nothing.
func check() -> PackedStringArray:
	var result := _get_missing_parts()

	if not result.is_empty():
		return result

	var source := source_scene.instantiate()
	var retargeter := NucleusAnimationRetargeter3D.new()
	retargeter.setup(
		NucleusAnimationRigInspector3D.find_skeleton(source), skeleton, source_map, skeleton_map
	)
	result.append_array(retargeter.get_problems())
	result.append_array(retargeter.get_notes())
	source.free()
	return result


## Adds the library to the player and returns it, or null with the reason as an error.
func bake() -> AnimationLibrary:
	var missing := _get_missing_parts()

	if not missing.is_empty():
		push_error("Animation library: %s" % " ".join(missing))
		return null

	if not _is_ours(library_name):
		push_error("Animation library: '%s' was not baked here. Use another name." % library_name)
		return null

	var source := source_scene.instantiate()
	var library := _retarget(source)
	source.free()

	if library == null:
		return null

	library.set_meta(_MADE_BY, source_scene.resource_path)

	if animation_player.has_animation_library(library_name):
		animation_player.remove_animation_library(library_name)

	animation_player.add_animation_library(library_name, library)
	return library


func _retarget(source: Node) -> AnimationLibrary:
	var source_player := NucleusAnimationRigInspector3D.find_animation_player(source)
	var root := animation_player.get_node_or_null(animation_player.root_node)

	if source_player == null or root == null:
		push_error("Animation library: a player or the root node of the character is missing.")
		return null

	var retargeter := NucleusAnimationRetargeter3D.new()

	if not retargeter.setup(
		NucleusAnimationRigInspector3D.find_skeleton(source), skeleton, source_map, skeleton_map
	):
		push_error("Animation library: %s" % " ".join(retargeter.get_problems()))
		return null

	var result := AnimationLibrary.new()

	for source_library: StringName in source_player.get_animation_library_list():
		var part := retargeter.retarget_library(
			source_player.get_animation_library(source_library),
			root.get_path_to(skeleton),
			clips,
		)

		for clip: StringName in part.get_animation_list():
			if not result.has_animation(clip):
				result.add_animation(clip, part.get_animation(clip))

	for clip: StringName in clips:
		if not result.has_animation(clip):
			push_warning("Animation library: the source has no clip '%s'." % clip)

	return result


func _is_ours(name_to_use: StringName) -> bool:
	return (
		not animation_player.has_animation_library(name_to_use)
		or animation_player.get_animation_library(name_to_use).has_meta(_MADE_BY)
	)


func _get_missing_parts() -> PackedStringArray:
	var missing := PackedStringArray()

	if source_scene == null:
		missing.append("Assign the scene that has the clips.")

	if skeleton == null:
		missing.append("Assign the skeleton of the character.")

	if animation_player == null:
		missing.append("Assign the AnimationPlayer that will play the clips.")

	return missing


func _print_check() -> void:
	var lines := check()
	print("Animation library: %s" % ("everything fits." if lines.is_empty() else "\n".join(lines)))


func _bake_in_editor() -> void:
	var library := bake()

	if library == null:
		return

	if not output_path.is_empty():
		var error := ResourceSaver.save(library, output_path)

		if error != OK:
			push_error("Animation library: could not save %s (%s)." % [
				output_path, error_string(error)
			])
			return

		library.take_over_path(output_path)

	print("Animation library: %d clips." % library.get_animation_list_size())
