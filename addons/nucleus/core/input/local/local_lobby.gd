class_name NucleusLocalLobby
extends RefCounted
## Model of a "press to join" lobby: seats bound to one device each and a ready mark. No nodes
## and no input: a screen feeds it device events and draws it. Extend it with what each player
## chooses, using the `_seat_joined`, `_seat_left`, `_can_start` and `_make_seat` hooks.

signal changed

var min_players: int = 2

var _taken: Array[bool] = []
var _sources: Array[int] = []
var _devices: Array[int] = []
var _ready_marks: Array[bool] = []


func _init(places: int = 4) -> void:
	var count: int = maxi(places, 1)
	_taken.resize(count)
	_sources.resize(count)
	_devices.resize(count)
	_ready_marks.resize(count)


## Which kind of device sent the event; ANY for the mouse, touch and emulated events.
static func source_of(event: InputEvent) -> int:
	if event == null or event.device == InputEvent.DEVICE_ID_EMULATION:
		return NucleusInputTypes.Source.ANY
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return NucleusInputTypes.Source.GAMEPAD
	if event is InputEventKey:
		return NucleusInputTypes.Source.KEYBOARD_MOUSE
	return NucleusInputTypes.Source.ANY


## Seat device id of the event: the pad's, or -1 for the only keyboard.
static func device_of(event: InputEvent) -> int:
	return event.device if source_of(event) == NucleusInputTypes.Source.GAMEPAD else -1


func seat_count() -> int:
	return _taken.size()


## Seats the device in its own seat, or in the first free one. -1 when the lobby is full.
func join(source: int, device_id: int) -> int:
	var existing: int = seat_for(source, device_id)
	if existing != -1:
		return existing
	var seat: int = _taken.find(false)
	if seat == -1:
		return -1
	_taken[seat] = true
	_sources[seat] = source
	_devices[seat] = device_id
	_ready_marks[seat] = false
	_seat_joined(seat)
	changed.emit()
	return seat


func leave(seat: int) -> void:
	if not is_taken(seat):
		return
	_taken[seat] = false
	_ready_marks[seat] = false
	_seat_left(seat)
	changed.emit()


func seat_for(source: int, device_id: int) -> int:
	for seat: int in _taken.size():
		if _taken[seat] and _sources[seat] == source and _devices[seat] == device_id:
			return seat
	return -1


func confirm(seat: int) -> void:
	if is_taken(seat) and not _ready_marks[seat]:
		_ready_marks[seat] = true
		changed.emit()


## Takes back one seat's ready mark. False when it had none.
func unready(seat: int) -> bool:
	if not is_ready(seat):
		return false
	_ready_marks[seat] = false
	changed.emit()
	return true


## A ready seat becomes not ready; otherwise the seat is left.
func cancel(seat: int) -> void:
	if not unready(seat):
		leave(seat)


## Everyone confirms again, for example after coming back from the next screen.
func unready_all() -> void:
	if _ready_marks.has(true):
		_ready_marks.fill(false)
		changed.emit()


func is_taken(seat: int) -> bool:
	return seat >= 0 and seat < _taken.size() and _taken[seat]


func is_ready(seat: int) -> bool:
	return is_taken(seat) and _ready_marks[seat]


func occupied() -> Array[int]:
	var seats: Array[int] = []
	for seat: int in _taken.size():
		if _taken[seat]:
			seats.append(seat)
	return seats


## Enough players, all of them ready, and nothing else against it.
func can_start() -> bool:
	var seats: Array[int] = occupied()
	return seats.size() >= min_players and seats.all(is_ready) and _can_start()


## Occupied seats in seat order, without gaps.
func build_seats() -> Array[NucleusLocalSeat]:
	var result: Array[NucleusLocalSeat] = []
	for seat: int in occupied():
		var entry: NucleusLocalSeat = _make_seat(seat)
		entry.source = _sources[seat]
		entry.device_id = _devices[seat]
		entry.slot = seat
		result.append(entry)
	return result


## Hook: prepare the choices of a seat that was just taken.
func _seat_joined(_seat: int) -> void:
	pass


## Hook: forget the choices of a seat that was just left.
func _seat_left(_seat: int) -> void:
	pass


## Hook: extra conditions, such as balanced teams.
func _can_start() -> bool:
	return true


## Hook: a seat with the player's choices. Device and slot are filled in afterwards.
func _make_seat(_seat: int) -> NucleusLocalSeat:
	return NucleusLocalSeat.new()
