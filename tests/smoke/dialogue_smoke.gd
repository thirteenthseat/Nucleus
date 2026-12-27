extends Control
## Two independent consumers with real frames: the visitor of a lift, whose lines pass by
## themselves, and an adventure with answers, input and memory.

var _checks: int = 0
var _failures: int = 0
var _player: NucleusDialoguePlayer
var _view: NucleusDialogueView
var _panel: PanelContainer
var _text: RichTextLabel
var _name: Label
var _choices: VBoxContainer


func _ready() -> void:
	size = Vector2(640.0, 360.0)
	_run.call_deferred()


func _run() -> void:
	await _test_visitor()
	await _test_adventure()
	await _test_click_and_scene()
	await _test_pause()
	await _test_language()
	await _test_restart_and_teardown()
	print("Nucleus dialogue smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_visitor() -> void:
	_build()
	var quick := NucleusDialogueSpeaker.new()
	quick.id = "Tomás"
	quick.characters_per_second = 60.0
	var slow := NucleusDialogueSpeaker.new()
	slow.id = "Matilde"
	slow.display_name = "Doña Matilde"
	slow.color = Color.RED
	slow.characters_per_second = 20.0
	_view.speakers = [quick, slow]
	_view.auto_advance_seconds = 0.2
	var words: Array[int] = []
	_view.word_started.connect(func(letters: int) -> void: words.append(letters))
	_expect(_panel.visible, false, "Nothing is shown before")
	_player.start(NucleusDialogue.parse("== a\nMatilde: Sí, ¿sube usted?\nTomás: Sí, ¿sube usted?"))
	_expect(_panel.visible, true, "It opens")
	_expect(_name.text, "Doña Matilde", "Her name on screen")
	_expect(_name.get_theme_color(&"font_color"), Color.RED, "In her colour")
	var first: int = await _frames_until(func() -> bool: return not _view.is_writing())
	_expect(words, [2, 4, 5], "A voice for each word")
	await _frames_until(func() -> bool: return _name.text == "Tomás")
	_expect(_view.is_writing(), true, "The next one comes by itself")
	var second: int = await _frames_until(func() -> bool: return not _view.is_writing())
	_expect(first > second * 1.5, true, "Each at their pace: %d and %d" % [first, second])
	await _frames_until(func() -> bool: return not _player.is_active())
	_expect(_panel.visible, false, "And it closes")
	_clear()


func _test_adventure() -> void:
	_build()
	_player.start(NucleusDialogue.parse("\n".join(["== a", "Un guardia.",
		"? ¿Quién eres? -> b", "? Adiós. -> fin", "== b", "Guardia: Nadie.", "! visto"])))
	_expect(_name.visible, false, "The narrator has no name")
	await _press_accept()
	_expect(_view.is_writing(), false, "First it completes the line")
	_expect(_player.is_waiting_for_line(), true, "Without passing it")
	await _press_accept()
	_expect(_choices.get_child_count(), 2, "Then come the answers")
	_expect(_text.text, "Un guardia.", "The question stays in sight")
	_expect(_choices.get_child(0).has_focus(), true, "Ready for a pad")
	await _press_accept()
	_expect(_name.text, "Guardia", "Chosen with the same key")
	_expect(_choices.get_child_count(), 0, "The answers go away")
	await _press_accept()
	await _press_accept()
	_expect(_player.is_active(), false, "It ends")
	_expect(_player.memory.knows(&"visto"), true, "And it is remembered")
	_clear()


func _test_click_and_scene() -> void:
	_build()
	var made := CheckBox.new()
	_view.choice_scene = PackedScene.new()
	_view.choice_scene.pack(made)
	made.free()
	_player.values = {"nombre": "[b]Ana[/b]"}
	_player.start(NucleusDialogue.parse("== a\nHola, {nombre}.\n? Ya. -> fin"))
	_expect(_text.get_parsed_text(), "Hola, [b]Ana[/b].", "A name does not format the text")
	await get_tree().process_frame
	await _click(_text.get_global_rect().get_center())
	_expect(_view.is_writing(), false, "A click completes it")
	await _click(_text.get_global_rect().get_center())
	_expect(_choices.get_child(0) is CheckBox, true, "The game's own button")
	await get_tree().process_frame
	await _click((_choices.get_child(0) as Control).get_global_rect().get_center())
	_expect(_player.is_active(), false, "Which answers with the mouse")
	_clear()


func _test_pause() -> void:
	_build()
	_player.start(NucleusDialogue.parse("== a\nUna frase bastante larga para la pausa."))
	await _frames(20)
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view.process_mode = Node.PROCESS_MODE_PAUSABLE
	var before: int = _text.visible_characters
	await _frames(30)
	_expect(_text.visible_characters, before, "The text waits for the game")
	get_tree().paused = false
	await _frames(2)
	_expect(_text.visible_characters <= before + 4, true, "And does not jump on return")
	process_mode = Node.PROCESS_MODE_INHERIT
	_clear()


func _test_language() -> void:
	var translation := Translation.new()
	translation.locale = "xx"
	translation.add_message(&"Hola.", &"Hello.")
	translation.add_message(&"Sí.", &"Yes.")
	TranslationServer.add_translation(translation)
	var before: String = TranslationServer.get_locale()
	_build()
	_player.start(NucleusDialogue.parse("== a\nHola.\n? Sí."))
	TranslationServer.set_locale("xx")
	await get_tree().process_frame
	_expect(_text.text, "Hello.", "It changes on screen")
	_expect(_view.is_writing(), false, "Complete")
	_view.advance()
	_expect((_choices.get_child(0) as Button).text, "Yes.", "Answers are translated")
	TranslationServer.set_locale(before)
	await get_tree().process_frame
	_expect((_choices.get_child(0) as Button).text, "Sí.", "And change too")
	_clear()
	TranslationServer.remove_translation(translation)


func _test_restart_and_teardown() -> void:
	_build()
	var talk: NucleusDialogue = NucleusDialogue.parse("== a\nHola.")
	var ends: Array[bool] = []
	_player.finished.connect(func(completed: bool) -> void:
		ends.append(completed)
		if ends.size() == 1:
			_player.start(talk))
	_player.start(talk)
	_player.stop()
	_expect(_panel.visible, true, "Started again on ending, it stays open")
	_expect(_player.is_active(), true, "And talking")
	_clear()
	_expect(ends, [false, false], "Leaving the scene cuts it")
	await _frames(2)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(20.0, 20.0)
	_panel.custom_minimum_size = Vector2(400.0, 200.0)
	var column := VBoxContainer.new()
	_name = Label.new()
	_text = RichTextLabel.new()
	_text.custom_minimum_size = Vector2(300.0, 60.0)
	_choices = VBoxContainer.new()
	for part: Control in [_name, _text, _choices]:
		column.add_child(part)
	_panel.add_child(column)
	add_child(_panel)
	_player = NucleusDialoguePlayer.new()
	add_child(_player)
	_view = NucleusDialogueView.new()
	_view.player = _player
	_view.panel = _panel
	_view.text_label = _text
	_view.name_label = _name
	_view.choices_container = _choices
	add_child(_view)


func _clear() -> void:
	for node: Node in [_player, _view, _panel]:
		node.free()


func _press_accept() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		get_viewport().push_input(event)
	await get_tree().process_frame


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	get_viewport().push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = pressed
		get_viewport().push_input(event, true)
	await get_tree().process_frame


func _frames(count: int) -> void:
	for step: int in count:
		await get_tree().process_frame


func _frames_until(done: Callable) -> int:
	var count: int = 0
	while not done.call() and count < 600:
		await get_tree().process_frame
		count += 1
	return count


func _expect(found: Variant, wanted: Variant, what: String) -> void:
	_checks += 1
	if found != wanted:
		_failures += 1
		push_error("%s: expected %s, found %s" % [what, wanted, found])
