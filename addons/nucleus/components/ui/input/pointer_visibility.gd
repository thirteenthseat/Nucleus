class_name NucleusPointerVisibility
extends Node
## Hides the mouse pointer while the player uses a pad and shows it when the mouse moves. One in the
## main scene is enough. A captured mouse belongs to [NucleusMouseCapture] and is left alone.

## Also with the keyboard, for menus without a mouse.
@export var hide_with_keyboard: bool = false

var _is_hiding: bool = false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_set_hiding(false)


## Looked at on each frame because a pause menu may release the mouse while a pad is in use.
func _process(_delta: float) -> void:
	var source: int = NucleusInput.active_source
	_set_hiding(
		source == NucleusInputTypes.Source.GAMEPAD
		or (
			hide_with_keyboard
			and source == NucleusInputTypes.Source.KEYBOARD_MOUSE
			and not NucleusInput.is_pointing
		)
	)


func is_hiding() -> bool:
	return _is_hiding


func _set_hiding(hides: bool) -> void:
	var mode: int = NucleusCursor.get_mode()
	if hides and mode == Input.MOUSE_MODE_VISIBLE:
		NucleusCursor.hide()
	elif hides and mode == Input.MOUSE_MODE_CONFINED:
		NucleusCursor.confine_hidden()
	# Only what this node hid: the game may hide the pointer for its own reasons.
	elif not hides and _is_hiding and mode == Input.MOUSE_MODE_HIDDEN:
		NucleusCursor.show()
	elif not hides and _is_hiding and mode == Input.MOUSE_MODE_CONFINED_HIDDEN:
		NucleusCursor.confine()
	if hides == _is_hiding:
		return
	_is_hiding = hides
	var viewport: Viewport = get_viewport()
	if viewport != null:
		# Nothing stays lit under a pointer that is not seen.
		viewport.notification(NOTIFICATION_VP_MOUSE_EXIT if hides else NOTIFICATION_VP_MOUSE_ENTER)
