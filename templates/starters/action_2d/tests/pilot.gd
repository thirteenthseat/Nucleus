class_name TestPilot
extends RefCounted
## A simple player for tests: aims at the nearest enemy and backs off from whoever is close.

const FLEE_DISTANCE: float = 190.0


## Returns where to move and where to aim, each up to length 1.
static func steer(arena: Arena) -> Dictionary[StringName, Vector2]:
	var here: Vector2 = arena.player.global_position
	var aim := Vector2.ZERO
	var nearest: float = INF
	var move: Vector2 = here.direction_to(arena.bounds.get_center()) * 0.4
	for enemy: Enemy in arena.enemies:
		var gap: float = here.distance_to(enemy.global_position)
		if enemy.has_arrived() and gap < nearest:
			nearest = gap
			aim = here.direction_to(enemy.global_position)
		if gap < FLEE_DISTANCE:
			move -= here.direction_to(enemy.global_position) * (1.6 - gap / FLEE_DISTANCE)
	return {&"move": move.limit_length(1.0), &"aim": aim}
