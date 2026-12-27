@tool
class_name ChaseSource
extends NucleusMotionSource2D
## Walks straight at its target. The arena has no obstacles, so no navigation is needed.

var target: Node2D


func get_desired_velocity(body: CharacterBody2D, max_speed: float) -> Vector2:
	if target == null or not is_instance_valid(target):
		return Vector2.ZERO
	return body.global_position.direction_to(target.global_position) * max_speed
