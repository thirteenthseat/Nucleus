class_name NucleusStickSteps
extends RefCounted
## Turns each push of a stick into one step, per device. Only the dominant axis counts, so a
## slightly diagonal push never does two things; the stick must be let go before the next step.

var push_at: float = 0.5
var release_at: float = 0.3

var _values: Dictionary[int, Vector2] = {}
var _held: Dictionary[int, Vector2i] = {}


## Feed every motion event of the stick: `axis` is Vector2.AXIS_X or AXIS_Y. Returns the
## direction of a new push, or zero.
func feed(device_id: int, axis: int, value: float) -> Vector2i:
	if not is_finite(value) or (axis != Vector2.AXIS_X and axis != Vector2.AXIS_Y):
		return Vector2i.ZERO
	var stick: Vector2 = _values.get(device_id, Vector2.ZERO)
	stick[axis] = value
	_values[device_id] = stick
	var held: Vector2i = _held.get(device_id, Vector2i.ZERO)
	if held != Vector2i.ZERO and stick.dot(Vector2(held)) >= release_at:
		return Vector2i.ZERO
	held = Vector2i.ZERO
	if maxf(absf(stick.x), absf(stick.y)) >= push_at:
		if absf(stick.x) >= absf(stick.y):
			held.x = int(signf(stick.x))
		else:
			held.y = int(signf(stick.y))
	_held[device_id] = held
	return held


func forget(device_id: int) -> void:
	_values.erase(device_id)
	_held.erase(device_id)
