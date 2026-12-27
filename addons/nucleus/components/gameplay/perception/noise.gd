class_name NucleusNoise
extends RefCounted
## One noise: who made it, where, and how far it is heard in the open.

## Who made it: nobody hears their own noises.
var source: Node
## The Node2D or Node3D it came from. It gives the world of the noise.
var origin: Node
## Where it was. 2D uses x and y.
var position := Vector3.ZERO
var radius: float = 0.0
var tags: Array[StringName] = []


func _init(
	noise_source: Node, noise_origin: Node, noise_radius: float,
	noise_tags: Array[StringName] = [],
) -> void:
	source = noise_source
	origin = noise_origin
	radius = maxf(0.0, noise_radius)
	tags = noise_tags.duplicate()
	if origin is Node3D:
		position = (origin as Node3D).global_position
	elif origin is Node2D:
		var flat: Vector2 = (origin as Node2D).global_position
		position = Vector3(flat.x, flat.y, 0.0)


func has_tag(tag: StringName) -> bool:
	return tag in tags
