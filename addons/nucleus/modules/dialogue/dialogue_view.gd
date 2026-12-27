class_name NucleusDialogueView
extends Node
## Shows a [NucleusDialoguePlayer] in the controls of the game: the line letter by letter, who
## speaks and the answers. How it looks belongs to those controls.

## Each word that begins while it is written, to give it a voice.
signal word_started(letters: int)

@export var player: NucleusDialoguePlayer
## Shown only during a conversation. A click or a touch on it goes on.
@export var panel: Control
@export var text_label: RichTextLabel
@export var name_label: Label
## Where the answers go, such as a VBoxContainer.
@export var choices_container: Container
## Its root is a BaseButton with `text`. Empty uses a Button with the theme.
@export var choice_scene: PackedScene
@export var speakers: Array[NucleusDialogueSpeaker] = []
## Speed of the narrator and of whoever is not in the list.
@export_range(1.0, 1000.0, 1.0, "or_greater") var characters_per_second: float = 40.0
## Seconds that a complete line stays before going on by itself. 0 waits for the player.
@export_range(0.0, 60.0, 0.1, "or_greater") var auto_advance_seconds: float = 0.0
## Completes the line, and then goes on. Empty reads no input.
@export var advance_action: StringName = &"ui_accept"

var _typewriter := NucleusUITypewriter.new()
var _shown: int = 0
var _complete_for: float = 0.0


func _ready() -> void:
	if player == null or text_label == null:
		NucleusLog.error("%s needs a player and a text label." % get_path(), &"Dialogue")
		set_process(false)
		set_process_unhandled_input(false)
		return
	# The texts arrive translated.
	text_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text_label.bbcode_enabled = true
	if name_label != null:
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_typewriter.target = text_label
	# It follows the pause and the speed of the game, like the rest of the conversation.
	_typewriter.ignore_time_scale = false
	_typewriter.progress_changed.connect(_on_progress_changed)
	add_child(_typewriter)
	_typewriter.process_mode = Node.PROCESS_MODE_INHERIT
	player.line_started.connect(_on_line_started)
	player.choices_offered.connect(_on_choices_offered)
	player.finished.connect(_on_finished)
	if panel != null:
		panel.gui_input.connect(_on_panel_input)
		# By default the text keeps the clicks that the panel waits for.
		if text_label.mouse_filter == Control.MOUSE_FILTER_STOP:
			text_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_open(player.is_active())
	if player.get_line() != null:
		_on_line_started(player.get_line())
	if not player.get_choices().is_empty():
		_on_choices_offered(player.get_choices())


func _process(delta: float) -> void:
	if auto_advance_seconds <= 0.0 or not player.is_waiting_for_line() or is_writing():
		return
	_complete_for += delta
	if _complete_for >= auto_advance_seconds:
		player.advance()


func _unhandled_input(event: InputEvent) -> void:
	if advance_action == &"" or not player.is_waiting_for_line():
		return
	if event.is_action_pressed(advance_action):
		get_viewport().set_input_as_handled()
		advance()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_translate_again()


func is_writing() -> bool:
	return _typewriter.is_revealing()


## Completes the line, or goes on if it already was.
func advance() -> void:
	if is_writing():
		_typewriter.skip()
	else:
		player.advance()


func _on_line_started(line: NucleusDialogueLine) -> void:
	_clear_choices()
	_set_open(true)
	_shown = 0
	_complete_for = 0.0
	_write(line)
	_typewriter.restart()


func _write(line: NucleusDialogueLine) -> void:
	var speaker: NucleusDialogueSpeaker = _find_speaker(line.speaker)
	_typewriter.characters_per_second = characters_per_second
	if speaker != null:
		_typewriter.characters_per_second = speaker.characters_per_second
	text_label.text = line.get_bbcode()
	if name_label == null:
		return
	name_label.visible = line.speaker != ""
	name_label.text = line.get_speaker_name()
	name_label.remove_theme_color_override(&"font_color")
	if speaker != null:
		name_label.add_theme_color_override(&"font_color", speaker.color)
		if speaker.display_name != "":
			name_label.text = tr(speaker.display_name)


func _on_choices_offered(choices: Array[NucleusDialogueLine]) -> void:
	_set_open(true)
	_clear_choices()
	if choices_container == null:
		NucleusLog.error("%s has no container for the answers." % get_path(), &"Dialogue")
		return
	choices_container.show()
	for index: int in choices.size():
		var button: BaseButton = _create_choice()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.set(&"text", choices[index].get_text())
		button.pressed.connect(player.choose.bind(index))
		choices_container.add_child(button)
		if index == 0:
			button.grab_focus()


func _create_choice() -> BaseButton:
	if choice_scene != null:
		var made: Node = choice_scene.instantiate()
		if made is BaseButton:
			return made
		made.free()
		NucleusLog.error("The root of the answer scene must be a button.", &"Dialogue")
	return Button.new()


func _clear_choices() -> void:
	if choices_container == null:
		return
	choices_container.hide()
	for child: Node in choices_container.get_children():
		choices_container.remove_child(child)
		# It may be the button being pressed.
		child.queue_free()


func _on_finished(_completed: bool) -> void:
	# The game may have started another one already.
	if not player.is_active():
		_typewriter.skip()
		_clear_choices()
		_set_open(false)


func _set_open(open: bool) -> void:
	if panel != null:
		panel.visible = open


func _on_panel_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if player.is_waiting_for_line():
		panel.accept_event()
		advance()


func _translate_again() -> void:
	var line: NucleusDialogueLine = player.get_line() if player != null else null
	if line == null or text_label == null:
		return
	_write(line)
	_typewriter.reveal_immediately()
	var choices: Array[NucleusDialogueLine] = player.get_choices()
	if choices_container == null or choices_container.get_child_count() != choices.size():
		return
	for index: int in choices.size():
		choices_container.get_child(index).set(&"text", choices[index].get_text())


func _on_progress_changed(visible: int, _total: int) -> void:
	# What is shown at once is not spoken.
	if is_writing():
		var said: String = text_label.get_parsed_text()
		for at: int in range(_shown, mini(visible, said.length())):
			if _is_letter(said, at) and not _is_letter(said, at - 1):
				var end: int = at
				while _is_letter(said, end):
					end += 1
				word_started.emit(end - at)
	_shown = visible


func _find_speaker(id: String) -> NucleusDialogueSpeaker:
	for speaker: NucleusDialogueSpeaker in speakers:
		if speaker != null and speaker.id == id and id != "":
			return speaker
	return null


static func _is_letter(said: String, at: int) -> bool:
	return at >= 0 and at < said.length() and ("a" + said[at]).is_valid_unicode_identifier()
