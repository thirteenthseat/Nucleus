extends Node2D
## Draws an enemy from its definition: a polygon that points at its prey, or the mark on the
## floor that warns where it will appear.

const HIT_SECONDS: float = 0.1

@export var enemy: Enemy

var _flash: float = 0.0


func _ready() -> void:
	enemy.receiver.hit_received.connect(func(_hit: NucleusHitPayload, _damage: float) -> void:
		_flash = HIT_SECONDS)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var kind: EnemyDefinition = enemy.definition
	if not enemy.has_arrived():
		_draw_warning(kind, enemy.warning_progress())
		return
	var facing: float = enemy.velocity.angle()
	var outline := PackedVector2Array()
	for side: int in kind.sides:
		var angle: float = facing + TAU * side / kind.sides
		outline.append(Vector2.from_angle(angle) * kind.radius * 1.15)
	draw_colored_polygon(outline, Color.WHITE if _flash > 0.0 else kind.color)
	outline.append(outline[0])
	draw_polyline(outline, kind.color.lightened(0.5), 2.0, true)
	if enemy.health.value < enemy.health.maximum_value:
		var width: float = kind.radius * 2.0
		var bar := Rect2(-kind.radius, -kind.radius - 12.0, width, 4.0)
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.6))
		bar.size.x *= enemy.health.get_ratio()
		draw_rect(bar, kind.color.lightened(0.5))


func _draw_warning(kind: EnemyDefinition, progress: float) -> void:
	if progress <= 0.0:
		return
	var ink := Color(kind.color, 0.35 + 0.5 * progress)
	draw_circle(Vector2.ZERO, kind.radius * 1.3, ink, false, 2.0, true)
	draw_circle(Vector2.ZERO, kind.radius * 1.3 * progress, Color(ink, 0.3))
