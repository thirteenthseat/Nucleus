class_name RunScore
extends RefCounted
## Points of one run. Beating the last wave pays for every heart left.

signal changed(total: int)

const POINTS_PER_HEART: int = 100

var total: int = 0


func add_kill(points: int) -> void:
	_add(maxi(points, 0))


func add_victory(hearts_left: int) -> int:
	var bonus: int = maxi(hearts_left, 0) * POINTS_PER_HEART
	_add(bonus)
	return bonus


func _add(points: int) -> void:
	if points == 0:
		return
	total += points
	changed.emit(total)
