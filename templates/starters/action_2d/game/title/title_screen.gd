extends NucleusUIScreen
## First screen: play, settings, quit and the score to beat.

@export var play_button: Button
@export var settings_button: Button
@export var quit_button: Button
@export var settings_screen: NucleusUIScreen
@export var menu: Control
@export var best_label: Label

## Another slot in tests.
var best: BestScore


func _ready() -> void:
	super()
	if best == null:
		best = BestScore.new()
	_refresh()
	play_button.pressed.connect(Stages.go.bind(Stages.ARENA))
	settings_button.pressed.connect(_show_settings.bind(true))
	settings_screen.back_requested.connect(_show_settings.bind(false))
	quit_button.pressed.connect(NucleusApp.request_quit)
	# A browser tab cannot close itself.
	quit_button.visible = NucleusApp.can_quit_programmatically()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh()


func _refresh() -> void:
	best_label.text = tr("Best score %d") % best.value if best.value > 0 else tr("No score yet")


func _show_settings(shown: bool) -> void:
	menu.visible = not shown
	settings_screen.visible = shown
	if not shown:
		settings_button.grab_focus()
