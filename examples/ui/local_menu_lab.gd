extends Control
## Menu by depth, option rows, keys that follow the device, a lobby and a frozen game.
## Try it with the keyboard and one or two gamepads; unplug one inside the game.

const MODES: Dictionary = {&"solo": "Everyone alone", &"coop": "Together", &"teams": "Teams"}

var _stack := NucleusUIScreenStack.new()
var _lobby := NucleusLocalLobby.new()
var _steps := NucleusStickSteps.new()
var _mode := NucleusUIOptionStepper.new()
var _lobby_screen: NucleusUIScreen
var _seat_labels: Array[Label] = []
var _status: Label
var _guard: NucleusLocalSeatGuard


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stack)
	_lobby.changed.connect(_show_lobby)
	_build_title()


## Screens handle device events before the interface does: a consumed press still tells
## NucleusInput which device is in use.
func _input(event: InputEvent) -> void:
	if _lobby_screen == null or _stack.current() != _lobby_screen:
		return
	var source: int = NucleusLocalLobby.source_of(event)
	if source == NucleusInputTypes.Source.ANY:
		return
	var device: int = NucleusLocalLobby.device_of(event)
	var seat: int = _lobby.seat_for(source, device)
	var motion := event as InputEventJoypadMotion
	if motion != null:
		if motion.axis == JOY_AXIS_LEFT_X:
			_change_mode(_steps.feed(device, Vector2.AXIS_X, motion.axis_value).x)
		return
	if event.is_echo():
		return
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if seat == -1:
			_lobby.join(source, device)
		else:
			_lobby.confirm(seat)
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if seat != -1:
			_lobby.cancel(seat)
		elif _lobby.occupied().is_empty():
			_lobby_screen.back_requested.emit()
	elif event.is_action_pressed(&"ui_left"):
		_change_mode(-1)
	elif event.is_action_pressed(&"ui_right"):
		_change_mode(1)


func _build_title() -> void:
	var rows := _add_screen("Local menu lab", "%s Accept   %s Back", [&"ui_accept", &"ui_cancel"])
	_mode.set_options(MODES)
	_mode.custom_minimum_size = Vector2(260, 40)
	rows.add_child(_mode)
	var play := Button.new()
	play.text = "Players"
	play.pressed.connect(_build_lobby)
	rows.add_child(play)
	_stack.current().focus_default.call_deferred()


func _build_lobby() -> void:
	var rows := _add_screen(
		"Press accept on each device",
		"%s Join, then ready   %s Leave", [&"ui_accept", &"ui_cancel"],
	)
	_lobby_screen = _stack.current()
	_seat_labels.clear()
	for seat: int in _lobby.seat_count():
		var label := Label.new()
		_seat_labels.append(label)
		rows.add_child(label)
	_show_lobby()


func _show_lobby() -> void:
	for seat: int in _seat_labels.size():
		var state: String = "ready" if _lobby.is_ready(seat) else "choosing"
		_seat_labels[seat].text = "Player %d: %s" % [
			seat + 1, state if _lobby.is_taken(seat) else "free",
		]
	if _lobby.can_start():
		_build_game.call_deferred(_lobby.build_seats())
		_lobby.unready_all()


func _build_game(seats: Array[NucleusLocalSeat]) -> void:
	var rows := _add_screen("Playing: %s" % _mode.text, "%s Leave", [&"ui_cancel"])
	var screen: NucleusUIScreen = _stack.current()
	# The way out must work while the tree is frozen.
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	_status = Label.new()
	rows.add_child(_status)
	_guard = NucleusLocalSeatGuard.new()
	_guard.freeze_changed.connect(_show_missing)
	screen.add_child(_guard)
	_show_missing(false, -1)
	_guard.bind(seats)


func _show_missing(frozen: bool, first: int) -> void:
	_status.text = "Everybody is here."
	if frozen:
		_status.text = "Frozen: connect the gamepad of player %d." % (first + 1)


func _change_mode(direction: int) -> void:
	if direction != 0:
		_mode.step(direction)


func _add_screen(title: String, help: String, keys: Array[StringName]) -> VBoxContainer:
	var screen := NucleusUIScreen.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 12)
	center.add_child(rows)
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(heading)
	var line := NucleusUIInputPromptLine.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -48.0
	line.offset_bottom = -12.0
	line.say(help, keys)
	screen.add_child(line)
	_stack.push(screen)
	return rows
