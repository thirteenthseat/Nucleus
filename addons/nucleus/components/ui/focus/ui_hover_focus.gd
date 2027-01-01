class_name NucleusUIHoverFocus
extends Node
## The mouse takes the focus to whatever it passes over, so that a menu never lights two options.
## It serves everything under its target, also what is added later. Text fields keep asking for a
## click.

## The parent by default.
@export var target: Control

var _has_moved: bool = false


func _ready() -> void:
	if target == null:
		target = get_parent() as Control
	if target == null:
		NucleusLog.error("%s requires a Control target or parent." % get_path(), &"UIFocus")
		set_process(false)
		set_process_input(false)


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	# What moves under a still mouse, like a list, sends events without a way gone.
	if motion != null and not motion.relative.is_zero_approx():
		_has_moved = true


## One step later the viewport already knows what is under the mouse.
func _process(_delta: float) -> void:
	if not _has_moved:
		return
	_has_moved = false
	var found: Control = target.get_viewport().gui_get_hovered_control()
	while found != null and (found == target or target.is_ancestor_of(found)):
		if _takes_focus(found):
			if not found.has_focus():
				found.grab_focus()
			return
		found = found.get_parent() as Control


func _takes_focus(control: Control) -> bool:
	if control is LineEdit or control is TextEdit:
		return false
	if control is BaseButton and (control as BaseButton).disabled:
		return false
	return control.focus_mode in [Control.FOCUS_ALL, Control.FOCUS_CLICK]
