extends CanvasLayer
## Opens the pause and result screens of a run and goes where they ask.

@export var arena: Arena
@export var pause_screen: PauseScreen
@export var settings_screen: NucleusUIScreen
@export var result_screen: ResultScreen


func _ready() -> void:
	arena.run_ended.connect(_on_run_ended)
	pause_screen.back_requested.connect(_resume)
	pause_screen.leave_requested.connect(_leave)
	pause_screen.settings_requested.connect(_show_settings.bind(true))
	settings_screen.back_requested.connect(_show_settings.bind(false))
	result_screen.back_requested.connect(Stages.go.bind(Stages.TITLE))
	result_screen.again_requested.connect(Stages.go.bind(Stages.ARENA))
	NucleusInput.gamepad_disconnected.connect(_pause.unbind(2))


## The next scene must never start frozen.
func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(NucleusInputActions.PAUSE) and arena.director.running:
		get_viewport().set_input_as_handled()
		_pause()


func _pause() -> void:
	# Already paused, perhaps in the settings: nothing to open on top.
	if get_tree().paused or not arena.director.running or NucleusSceneFlow.is_busy():
		return
	get_tree().paused = true
	pause_screen.show()


func _show_settings(shown: bool) -> void:
	pause_screen.visible = not shown
	settings_screen.visible = shown


func _resume() -> void:
	if NucleusSceneFlow.is_busy():
		return
	pause_screen.hide()
	get_tree().paused = false


## Stays paused until the title replaces the scene.
func _leave() -> void:
	arena.abandon()
	Stages.go(Stages.TITLE)


func _on_run_ended(won: bool, score: int, is_record: bool) -> void:
	if not get_tree().paused:
		result_screen.present(won, score, is_record, arena.best)
