class_name NucleusUIOptionStepper
extends Button
## One row that picks a value with left and right: "< Fullscreen >". Accept or a click moves on
## and a click on the left arrow goes back, so every device works without opening a popup.

signal value_chosen(value: Variant)

@export var arrow_color: Color = Color.WHITE:
	set(value):
		arrow_color = value
		queue_redraw()
## Width of each side that shows an arrow; a click on the left one goes back.
@export_range(4.0, 128.0, 1.0, "or_greater") var arrow_zone: float = 20.0:
	set(value):
		arrow_zone = value
		queue_redraw()

var _values: Array = []
var _labels := PackedStringArray()
var _index: int = -1
var _clicked_back: bool = false


func _ready() -> void:
	pressed.connect(_on_pressed)


## `options`: value -> text (translation key or literal), in order. Shows the first one.
func set_options(options: Dictionary) -> void:
	_values = options.keys()
	_labels = PackedStringArray(options.values())
	_index = -1
	text = ""
	_show(0)


func value() -> Variant:
	return _values[_index] if _index >= 0 else null


## Shows a value without announcing it. Unknown values keep the current one.
func show_value(wanted: Variant) -> void:
	_show(_values.find(wanted))


## Picks a value as the player would. Unknown values are ignored.
func choose(wanted: Variant) -> void:
	if not _values.has(wanted):
		return
	show_value(wanted)
	value_chosen.emit(value())


## Moves `direction` options, wrapping at both ends.
func step(direction: int) -> void:
	if _values.is_empty() or disabled:
		return
	_show(posmod(_index + direction, _values.size()))
	value_chosen.emit(value())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null:
		_clicked_back = click.position.x < arrow_zone
	elif event.is_action_pressed(&"ui_left", true):
		accept_event()
		step(-1)
	elif event.is_action_pressed(&"ui_right", true):
		accept_event()
		step(1)


func _draw() -> void:
	_draw_arrow(-1)
	_draw_arrow(1)


## Override for other art. `side` is -1 on the left and 1 on the right.
func _draw_arrow(side: int) -> void:
	var reach: float = minf(arrow_zone, size.y) * 0.2
	var center := Vector2(arrow_zone / 2.0, size.y / 2.0)
	if side > 0:
		center.x = size.x - center.x
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(reach * side, 0.0),
		center + Vector2(-reach * side, -reach * 1.5),
		center + Vector2(-reach * side, reach * 1.5),
	]), arrow_color)


func _show(index: int) -> void:
	if index < 0 or index >= _values.size():
		return
	_index = index
	text = _labels[index]


func _on_pressed() -> void:
	var direction: int = -1 if _clicked_back else 1
	_clicked_back = false
	step(direction)
