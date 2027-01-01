class_name NucleusGamepadPause
extends Node
## Stops a game of one player when the pad in use is lost: no battery, or the cable came out. It
## goes on when a pad is connected or another device is used. For several players,
## [NucleusLocalSeatGuard].
##
## It writes `get_tree().paused` only when it stops and when it goes on, and then it puts back what
## there was. The game shows the notice.

signal lost(device_id: int, device_name: String)
signal recovered

## Off, it only tells: the game opens its own pause menu.
@export var pause_tree: bool = true
## The first key, click or button goes on and does nothing else. Off, only a pad that is connected
## or [method release]. It does nothing when `pause_tree` is off.
@export var resume_on_any_press: bool = true

var _is_waiting: bool = false
var _paused_before: bool = false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	NucleusInput.gamepad_disconnected.connect(_on_disconnected)
	NucleusInput.gamepad_connected.connect(_on_connected)


func _exit_tree() -> void:
	NucleusInput.gamepad_disconnected.disconnect(_on_disconnected)
	NucleusInput.gamepad_connected.disconnect(_on_connected)
	release()


func _input(event: InputEvent) -> void:
	if not _is_waiting or not pause_tree or not resume_on_any_press:
		return
	var is_press: bool = (
		event is InputEventKey
		or event is InputEventMouseButton
		or event is InputEventJoypadButton
		or event is InputEventScreenTouch
	)
	if is_press and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		release()


func is_waiting() -> bool:
	return _is_waiting


## Goes on without waiting for a device, for example to leave the game.
func release() -> void:
	if not _is_waiting:
		return
	_is_waiting = false
	if pause_tree and is_inside_tree():
		get_tree().paused = _paused_before
	recovered.emit()


func _on_disconnected(device_id: int, device_name: String) -> void:
	# NucleusInput tells it before choosing another device.
	var was_used: bool = (
		NucleusInput.active_source == NucleusInputTypes.Source.GAMEPAD
		and NucleusInput.active_gamepad_id == device_id
	)
	if _is_waiting or not was_used:
		return
	_is_waiting = true
	if pause_tree:
		_paused_before = get_tree().paused
		get_tree().paused = true
	lost.emit(device_id, device_name)


func _on_connected(_device_id: int, _device_name: String) -> void:
	release()
