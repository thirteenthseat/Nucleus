class_name NucleusUIScreen
extends Control
## One full screen of a menu flow: keeps focus inside, and turns the cancel action or a button
## into "back". It never navigates: it asks, and its owner (often a NucleusUIScreenStack)
## decides. Layout, text and look stay in the inheriting scene.

signal back_requested

## Focused the first time the screen is shown. Empty uses the first focusable control.
@export var initial_focus: Control
## Pressing it asks to go back. Empty disables it.
@export var back_action: StringName = &"ui_cancel"
## Optional button that also asks to go back.
@export var back_button: BaseButton

var _scope: NucleusUIFocusScope


func _ready() -> void:
	_scope = _find_scope()
	if back_button != null:
		back_button.pressed.connect(back_requested.emit)


## Focuses the last focused control, the initial one, or the first that accepts focus.
func focus_default() -> void:
	if _scope != null:
		_scope.focus_preferred()


func _unhandled_input(event: InputEvent) -> void:
	if back_action == &"" or not is_visible_in_tree():
		return
	if event.is_action_pressed(back_action):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## A scope authored in the scene keeps its own target; otherwise the whole screen is one.
func _find_scope() -> NucleusUIFocusScope:
	for child: Node in get_children():
		if child is NucleusUIFocusScope:
			return child as NucleusUIFocusScope
	var scope := NucleusUIFocusScope.new()
	scope.target = self
	scope.initial_focus = initial_focus
	add_child(scope)
	return scope
