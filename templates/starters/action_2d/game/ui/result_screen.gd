class_name ResultScreen
extends NucleusUIScreen
## How the run ended. Its buttons wake up after a moment: whoever was still firing must not
## press one by accident.

signal again_requested

const WAKE_SECONDS: float = 0.8
const WON := Color("7ff0a8")
const LOST := Color("ff8a75")

@export var headline: Label
@export var score_label: Label
@export var record_label: Label
@export var again_button: Button


func _ready() -> void:
	super()
	again_button.pressed.connect(again_requested.emit)


func present(won: bool, score: int, is_record: bool, best: BestScore) -> void:
	headline.text = tr("Victory") if won else tr("Defeat")
	headline.add_theme_color_override("font_color", WON if won else LOST)
	score_label.text = tr("Score %d") % score
	record_label.text = tr("New best score!") if is_record else tr("Best score %d") % best.value
	if is_record and best.error != OK:
		record_label.text += " " + tr("(could not be saved)")
	_set_awake(false)
	show()
	get_tree().create_timer(WAKE_SECONDS).timeout.connect(_wake)


func _wake() -> void:
	_set_awake(true)
	focus_default()


func _set_awake(awake: bool) -> void:
	again_button.disabled = not awake
	back_button.disabled = not awake
	back_action = NucleusInputActions.UI_CANCEL if awake else &""
