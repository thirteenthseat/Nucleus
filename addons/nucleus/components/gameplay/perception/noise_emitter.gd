class_name NucleusNoiseEmitter
extends Node
## Makes the noises of a body: steps, a shot, something that falls. It plays no sound: it tells
## every [NucleusPerception] of the same 2D or 3D world that is near enough.

## Who makes them. The parent by default.
@export var source: Node
## The Node2D or Node3D they come from. The source by default. Keep it off the floor when walls
## muffle, or the floor may count as one.
@export var origin: Node


func _ready() -> void:
	if source == null:
		source = get_parent()
	if origin == null:
		origin = source


## `radius` is how far it is heard in the open. Returns how many heard it.
func make_noise(radius: float, tags: Array[StringName] = []) -> int:
	if not is_inside_tree() or radius <= 0.0 or not (origin is Node2D or origin is Node3D):
		return 0
	var noise := NucleusNoise.new(source, origin, radius, tags)
	var count: int = 0
	for node: Variant in get_tree().get_nodes_in_group(NucleusPerception.GROUP):
		# Whoever heard it first may have freed another.
		if is_instance_valid(node) and (node as NucleusPerception).hear(noise):
			count += 1
	return count
