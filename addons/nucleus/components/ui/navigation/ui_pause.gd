class_name NucleusUIPause
extends Node
## Stops the game with an action and shows a screen meanwhile. It is the only one that writes
## `get_tree().paused` for the menu, and it puts back what there was.
##
## For a pad that is lost, [NucleusGamepadPause]; both can be in the same game.

signal paused
signal resumed

## Shown while paused. A [NucleusUIScreen] or [NucleusUIScreenStack] also resumes when the player
## goes back from it.
@export var screen: Control
@export var action: StringName = &"pause"
## Off where there is nothing to stop, like the main menu.
@export var enabled: bool = true

var _is_paused: bool = false
var _paused_before: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if screen == null:
		return
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	screen.hide()
	if screen is NucleusUIScreen:
		(screen as NucleusUIScreen).back_requested.connect(resume)
	elif screen is NucleusUIScreenStack:
		(screen as NucleusUIScreenStack).exit_requested.connect(resume)


func _exit_tree() -> void:
	resume()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not InputMap.has_action(action) or not event.is_action_pressed(action):
		return
	# The same key often goes back too, and then the screen decides how far.
	if _is_paused and screen != null and event.is_action(&"ui_cancel"):
		return
	# Something else stopped the game: a loading, a scene, a lost pad.
	if not _is_paused and get_tree().paused:
		return
	get_viewport().set_input_as_handled()
	if _is_paused:
		resume()
	else:
		pause()


func is_paused() -> bool:
	return _is_paused


func pause() -> void:
	if _is_paused or not is_inside_tree():
		return
	_is_paused = true
	_paused_before = get_tree().paused
	get_tree().paused = true
	if screen != null:
		screen.show()
		if screen is NucleusUIScreen:
			(screen as NucleusUIScreen).focus_default()
		elif screen is NucleusUIScreenStack:
			(screen as NucleusUIScreenStack).focus_default()
	paused.emit()


func resume() -> void:
	if not _is_paused:
		return
	_is_paused = false
	if screen is NucleusUIScreenStack:
		(screen as NucleusUIScreenStack).pop_to_root()
	if screen != null:
		screen.hide()
	if is_inside_tree():
		get_tree().paused = _paused_before
	resumed.emit()
