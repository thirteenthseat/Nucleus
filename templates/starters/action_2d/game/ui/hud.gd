extends Control
## Hearts, wave, enemies left and score of the run. Only reads the arena.

const HEART := Color("ff6b81")
const EMPTY := Color("3a4256")
const HEART_STEP: float = 34.0
const BANNER_SECONDS: float = 1.4

@export var arena: Arena
@export var wave_label: Label
@export var score_label: Label
@export var banner: Label

var _wave: int = 1


func _ready() -> void:
	banner.hide()
	arena.wave_started.connect(_on_wave_started)
	arena.score.changed.connect(_on_score_changed)
	arena.player.hearts.value_changed.connect(queue_redraw.unbind(3))
	arena.enemies_root.child_order_changed.connect(_refresh_wave)
	arena.run_ended.connect(banner.hide.unbind(3))
	_on_score_changed(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_on_score_changed(arena.score.total)


func _draw() -> void:
	var pool: NucleusValuePool = arena.player.hearts
	for index: int in roundi(pool.maximum_value):
		var center := Vector2(58.0 + index * HEART_STEP, 40.0)
		_draw_heart(center, index < roundi(pool.value))


## Lost hearts are hollow, not only grey.
func _draw_heart(center: Vector2, full: bool) -> void:
	var outline := PackedVector2Array()
	for step: int in 24:
		var t: float = TAU * step / 24.0
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		outline.append(center + Vector2(x, -y) * 0.8)
	if full:
		draw_colored_polygon(outline, HEART)
		return
	outline.append(outline[0])
	draw_polyline(outline, EMPTY, 2.0, true)


func _on_wave_started(number: int, _total: int) -> void:
	_wave = number
	_refresh_wave()
	banner.text = tr("Wave %d") % number
	banner.modulate.a = 1.0
	banner.show()
	var fade: Tween = banner.create_tween()
	fade.tween_interval(BANNER_SECONDS * 0.6)
	fade.tween_property(banner, "modulate:a", 0.0, BANNER_SECONDS * 0.4)


func _refresh_wave() -> void:
	wave_label.text = tr("Wave %d/%d    Enemies %d") % [
		_wave, arena.wave_count(), arena.enemies.size(),
	]


func _on_score_changed(total: int) -> void:
	score_label.text = tr("Score %d") % total
	_refresh_wave()
