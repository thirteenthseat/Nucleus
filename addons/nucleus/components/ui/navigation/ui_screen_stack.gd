class_name NucleusUIScreenStack
extends Control
## Menu flow by depth: push to go deeper, pop to return. Only the top screen is visible. The
## screens below keep their state and recover their focus. The stack owns and frees its screens.
##
## Use [NucleusUIPageController] for sibling tabs that replace each other instead.

signal screen_changed(screen: NucleusUIScreen)
## The first screen asked to go back: there is nothing below, so the owner decides.
signal exit_requested

var _screens: Array[NucleusUIScreen] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push(screen: NucleusUIScreen) -> Error:
	if screen == null or screen.get_parent() != null:
		return ERR_INVALID_PARAMETER
	if not _screens.is_empty():
		current().visible = false
	_screens.append(screen)
	screen.back_requested.connect(_on_back_requested.bind(screen))
	add_child(screen)
	screen.visible = true
	screen.focus_default.call_deferred()
	screen_changed.emit(screen)
	return OK


## Instantiates and pushes a scene whose root is a [NucleusUIScreen]. Null when it is not.
func push_scene(scene: PackedScene) -> NucleusUIScreen:
	var root: Node = scene.instantiate() if scene != null else null
	var screen := root as NucleusUIScreen
	if screen == null:
		if root != null:
			root.free()
		return null
	push(screen)
	return screen


## Removes the top screen. The first one is never removed.
func pop() -> bool:
	return _pop_to(_screens.size() - 1)


func pop_to_root() -> bool:
	return _pop_to(1)


func current() -> NucleusUIScreen:
	return null if _screens.is_empty() else _screens.back()


func focus_default() -> void:
	if not _screens.is_empty():
		current().focus_default()


func depth() -> int:
	return _screens.size()


func _pop_to(wanted: int) -> bool:
	if wanted < 1 or wanted >= _screens.size():
		return false
	while _screens.size() > wanted:
		var top: NucleusUIScreen = _screens.pop_back()
		remove_child(top)
		top.queue_free()
	var below: NucleusUIScreen = current()
	below.visible = true
	below.focus_default.call_deferred()
	screen_changed.emit(below)
	return true


func _on_back_requested(screen: NucleusUIScreen) -> void:
	if screen == current() and not pop():
		exit_requested.emit()
