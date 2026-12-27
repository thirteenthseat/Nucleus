class_name PauseScreen
extends NucleusUIScreen
## Resume, settings or leave. The pause button closes it as well as opens it.

signal settings_requested
signal leave_requested

@export var settings_button: Button
@export var leave_button: Button


func _ready() -> void:
	super()
	settings_button.pressed.connect(settings_requested.emit)
	leave_button.pressed.connect(leave_requested.emit)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(NucleusInputActions.PAUSE):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	super(event)
