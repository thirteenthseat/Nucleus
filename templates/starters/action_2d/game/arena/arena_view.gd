extends Node2D
## Floor and walls of the arena.

const FLOOR := Color("1a2030")
const GRID := Color("232b3f")
const WALL := Color("5d6b8a")
const CELL: float = 60.0

@export var arena: Arena


func _draw() -> void:
	var area: Rect2 = arena.bounds
	draw_rect(area, FLOOR)
	for column: int in range(1, ceili(area.size.x / CELL)):
		var x: float = area.position.x + column * CELL
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), GRID, 1.0)
	for row: int in range(1, ceili(area.size.y / CELL)):
		var y: float = area.position.y + row * CELL
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), GRID, 1.0)
	draw_rect(area.grow(3.0), WALL, false, 6.0)
