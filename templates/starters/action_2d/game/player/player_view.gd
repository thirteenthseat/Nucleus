extends Node2D
## Draws the player: a round hull with a barrel. Blinks while it cannot be hurt.

const HULL := Color("4fd6c4")
const RIM := Color("e8fffb")
const DOWN := Color("51606b")
const BLINKS_PER_SECOND: float = 8.0

@export var player: Player

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var alive: bool = not player.hearts.is_depleted()
	var hull: Color = HULL if alive else DOWN
	if player.receiver.invulnerable and alive:
		# Reduced motion keeps it dim instead of flashing.
		var steady: bool = NucleusMotionPolicy.is_reduced_motion_enabled()
		if steady or fmod(_time * BLINKS_PER_SECOND, 1.0) < 0.5:
			hull.a = 0.35
	draw_line(player.aim * 8.0, player.aim * Player.MUZZLE, RIM, 7.0, true)
	draw_circle(Vector2.ZERO, Player.RADIUS, hull, true, -1.0, true)
	draw_circle(Vector2.ZERO, Player.RADIUS, RIM, false, 2.0, true)
