class_name NucleusUIOptionStepper
extends Button
## One row that picks a value with left and right: "< Fullscreen >". Accept or a click moves on
## and a click on the left arrow goes back, so every device works without opening a popup.
## Each push of a stick is one step.

signal value_chosen(value: Variant)

## Off, it stops at the first and at the last.
@export var wraps: bool = true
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
var _stepper_pushes := NucleusStickSteps.new()


func _ready() -> void:
	pressed.connect(_on_pressed)


func _notification(what: int) -> void:
	# The release of the stick may reach another control.
	if what == NOTIFICATION_FOCUS_EXIT:
		_stepper_pushes = NucleusStickSteps.new()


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


## Moves `direction` options. At the ends it wraps or stays, as [member wraps] says.
func step(direction: int) -> void:
	if disabled or not _can_step(direction):
		return
	_show(posmod(_index + direction, _values.size()))
	value_chosen.emit(value())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var motion := event as InputEventJoypadMotion
	if click != null:
		_clicked_back = click.position.x < arrow_zone
	elif motion != null and motion.axis <= JOY_AXIS_RIGHT_Y:
		_push_stick(motion)
	elif event.is_action_pressed(&"ui_left", true):
		accept_event()
		step(-1)
	elif event.is_action_pressed(&"ui_right", true):
		accept_event()
		step(1)


## A stick sends an event for each movement of the same push.
func _push_stick(motion: InputEventJoypadMotion) -> void:
	# The two sticks of a pad are pushed apart.
	var stick: int = motion.device * 2 + motion.axis / 2
	var direction: Vector2i = _stepper_pushes.feed(stick, motion.axis % 2, motion.axis_value)
	if motion.is_action(&"ui_left") or motion.is_action(&"ui_right"):
		accept_event()
	if direction.x == 0:
		return
	# Rolling from down to right ends in a vertical event: ask for the push, not for the event.
	var push := InputEventJoypadMotion.new()
	push.device = motion.device
	push.axis = (motion.axis - motion.axis % 2) as JoyAxis
	push.axis_value = direction.x
	if push.is_action(&"ui_left") or push.is_action(&"ui_right"):
		step(direction.x)


func _draw() -> void:
	for side: int in [-1, 1]:
		if _values.is_empty() or _can_step(side):
			_draw_arrow(side)


func _can_step(direction: int) -> bool:
	if _values.is_empty():
		return false
	var next: int = _index + direction
	return _wraps() or (next >= 0 and next < _values.size())


func _wraps() -> bool:
	return wraps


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
	queue_redraw()


func _on_pressed() -> void:
	var direction: int = -1 if _clicked_back else 1
	_clicked_back = false
	step(direction)
