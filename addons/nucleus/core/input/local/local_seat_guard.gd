class_name NucleusLocalSeatGuard
extends Node
## Gives each seat its device during a local game and freezes the tree while a needed device is
## missing. The same pad is recognised when it comes back under another id, and a pad that was
## absent at the start takes the first empty seat.
##
## It writes `get_tree().paused` only when it freezes and when it stops, and then restores the
## value it found, so a manual pause survives. The game shows who is missing and the way out.

## The seat got its device, at the start or later. The input stays the same after reconnecting.
signal seat_bound(index: int, input: NucleusLocalPlayerInput)
signal seat_lost(index: int)
signal seat_restored(index: int)
## `first_missing` is the lowest seat that stops the game, or -1. Emitted after the pause
## changed, and also when another seat becomes the first one.
signal freeze_changed(frozen: bool, first_missing: int)

## Without it the guard only reports, for games that cannot stop.
@export var freeze_tree: bool = true

## Whether a missing seat must stop the game; an eliminated player need not. (index) -> bool.
var needs_device: Callable = func(_index: int) -> bool: return true
## Connected gamepad ids; tests may replace it. () -> Array[int].
var connected_pads: Callable = func() -> Array[int]: return Input.get_connected_joypads()
var session: NucleusLocalInputSession

var _seats: Array[NucleusLocalSeat] = []
var _missing: Dictionary[int, bool] = {}
var _frozen: bool = false
var _first_missing: int = -1
var _paused_before: bool = false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	release()
	if NucleusInput.gamepad_connected.is_connected(_on_gamepad_connected):
		NucleusInput.gamepad_connected.disconnect(_on_gamepad_connected)


## Takes the seats of this game, once. Accepts an array of any [NucleusLocalSeat] subclass and
## writes the device ids that change into them.
func bind(seats: Array) -> Error:
	if session != null:
		return ERR_ALREADY_IN_USE
	if not is_inside_tree() or seats.is_empty():
		return ERR_INVALID_PARAMETER
	for seat: Variant in seats:
		if not seat is NucleusLocalSeat:
			return ERR_INVALID_PARAMETER
	_seats.assign(seats)
	session = NucleusLocalInputSession.new()
	session.max_players = _seats.size()
	session.reserve_keyboard_mouse_player = false
	session.auto_join_gamepads = false
	session.single_player_hot_swap = false
	add_child(session)
	session.player_device_disconnected.connect(_on_device_disconnected)
	session.player_device_reconnected.connect(_on_device_reconnected)
	NucleusInput.gamepad_connected.connect(_on_gamepad_connected)
	for index: int in _seats.size():
		_join(index)
	refresh()
	return OK


func is_frozen() -> bool:
	return _frozen


func is_missing(index: int) -> bool:
	return _missing.has(index)


## Decides again. Call it when `needs_device` may answer differently.
func refresh() -> void:
	var first: int = -1
	for index: int in _missing:
		if bool(needs_device.call(index)) and (first == -1 or index < first):
			first = index
	if first == _first_missing:
		return
	_first_missing = first
	_set_frozen(first != -1)
	freeze_changed.emit(_frozen, first)


## Stops freezing without waiting for the device, for example to leave the game.
func release() -> void:
	_first_missing = -1
	_set_frozen(false)


## The pad for a gamepad seat: its own when connected and free, else any connected one that no
## player holds and no other seat expects. -1 when there is none.
func pick_pad(index: int) -> int:
	var connected: Array = connected_pads.call()
	var own: int = _seats[index].device_id
	if own in connected and session.get_player_for_gamepad(own) == null:
		return own
	for pad: int in connected:
		if session.get_player_for_gamepad(pad) == null and not _is_expected(pad, index):
			return pad
	return -1


func _set_frozen(freeze: bool) -> void:
	if freeze == _frozen:
		return
	_frozen = freeze
	if not freeze_tree or not is_inside_tree():
		return
	if freeze:
		_paused_before = get_tree().paused
		get_tree().paused = true
	else:
		get_tree().paused = _paused_before


func _is_expected(pad: int, except_index: int) -> bool:
	for index: int in _seats.size():
		var seat: NucleusLocalSeat = _seats[index]
		if (
				index != except_index
				and seat.source == NucleusInputTypes.Source.GAMEPAD
				and seat.device_id == pad
		):
			return true
	return false


func _join(index: int) -> void:
	var seat: NucleusLocalSeat = _seats[index]
	var input: NucleusLocalPlayerInput
	if seat.source == NucleusInputTypes.Source.GAMEPAD:
		var pad: int = pick_pad(index)
		if pad != -1:
			input = session.join_gamepad(pad, index)
	else:
		input = session.join_keyboard_mouse(index)
	if input == null:
		_missing[index] = true
		return
	if input.is_gamepad():
		seat.device_id = input.device_id
	_missing.erase(index)
	seat_bound.emit(index, input)


func _on_device_disconnected(input: NucleusLocalPlayerInput) -> void:
	_missing[input.player_index] = true
	seat_lost.emit(input.player_index)
	refresh()


func _on_device_reconnected(input: NucleusLocalPlayerInput) -> void:
	var index: int = input.player_index
	if index >= 0 and index < _seats.size() and input.is_gamepad():
		_seats[index].device_id = input.device_id
	_missing.erase(index)
	seat_restored.emit(index)
	refresh()


## Seats that already hold a disconnected player are recovered by the session instead.
func _on_gamepad_connected(device_id: int, _device_name: String) -> void:
	if session.get_player_for_gamepad(device_id) != null:
		return
	var chosen: int = -1
	for index: int in _seats.size():
		if not _missing.has(index) or session.has_player(index):
			continue
		if _seats[index].source != NucleusInputTypes.Source.GAMEPAD:
			continue
		if _seats[index].device_id == device_id:
			chosen = index
			break
		if chosen == -1:
			chosen = index
	if chosen != -1:
		_join(chosen)
	refresh()
