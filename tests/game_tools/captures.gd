extends NucleusCaptureRunner
## Pictures of the tools for games, to look at them after a change. They need a window:
## godot --path . --resolution 960x540 res://tests/game_tools/captures.tscn

const DEFAULTS := "res://addons/nucleus/core/settings/defaults/%s.tres"

var _stage: Control


func before() -> void:
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)


func after() -> void:
	_stage.free()


func shot_rows() -> void:
	_menu()


func shot_pause() -> void:
	_menu()
	var stack := NucleusUIScreenStack.new()
	_stage.add_child(stack)
	var list := NucleusUIListScreen.new("Pause")
	list.shade = Color(0.0, 0.0, 0.0, 0.8)
	for text: String in ["Resume", "Options", "Leave"]:
		list.add_choice(text, func() -> void: pass)
	list.add_setting(&"audio/music_volume")
	list.add_setting(&"display/window_mode")
	list.add_back("Back")
	stack.push(list)


func shot_focus_tip() -> void:
	var tip := NucleusUIFocusTip.new()
	tip.delay = 0.0
	var menu: VBoxContainer = _menu()
	_stage.add_child(tip)
	var row := menu.get_child(1) as NucleusUISettingRow
	row.control.tooltip_text = "A long explanation, that needs more than one line to say it all."
	row.focus()
	_use(InputEventJoypadButton.new())
	await until(func() -> bool: return tip.visible)


## Without a window the mouse has no mode: this is the only place that proves it.
func shot_pointer() -> void:
	var pointer := NucleusPointerVisibility.new()
	_stage.add_child(pointer)
	_use(InputEventJoypadButton.new())
	await until(func() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_HIDDEN)
	_use(InputEventMouseButton.new())
	await until(func() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	_use(InputEventJoypadButton.new())
	await until(func() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_HIDDEN)
	pointer.free()
	await until(func() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)


func _menu() -> VBoxContainer:
	var menu := VBoxContainer.new()
	menu.position = Vector2(60.0, 60.0)
	menu.size.x = 520.0
	_stage.add_child(menu)
	for file: String in ["audio_master_volume", "audio_music_volume", "display_window_mode",
			"accessibility_reduced_motion"]:
		var row := NucleusUISettingRow.new()
		row.setting = load(DEFAULTS % file)
		menu.add_child(row)
	return menu


func _use(event: InputEvent) -> void:
	event.set(&"pressed", true)
	NucleusInput.observe(event)
