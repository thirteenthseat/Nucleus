class_name Chase
extends NucleusMotionSource2D
## Goes straight for the prey.

var prey: Node2D


func get_desired_velocity(body: CharacterBody2D, max_speed: float) -> Vector2:
	return body.global_position.direction_to(prey.global_position) * max_speed
