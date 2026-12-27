extends "res://tests/headless/test_case.gd"
## The script format and the conversation, without a scene.

const GREETING := """// First night
== saludo
El ascensor se detiene con un golpe seco.
Matilde: Buenas noches. ¿Sube? #MATILDE_SUBE
Matilde: Ya nos conocemos, {jugador}. [si conoce_a_matilde]
? Sí, al quinto. -> subir
? ¿Quién es usted? [si no conoce_a_matilde] -> quien
? (No decir nada)
Matilde: Qué poco hablador.

== quien
Matilde: Llevo aquí más que el ascensor.
! conoce_a_matilde
-> saludo

== subir
@ puerta cerrar despacio
-> fin
"""

var _log: Array[String] = []


func run() -> Dictionary:
	_test_format()
	_test_errors()
	_test_conversation()
	_test_memory()
	_test_misuse()
	_test_signals_that_act()
	_test_endless_loop()
	_test_translation()
	_test_file()
	return finish()


func _test_format() -> void:
	var talk: NucleusDialogue = NucleusDialogue.parse(GREETING)
	expect_equal(Array(talk.errors), [], "The example has no errors.")
	expect_equal(talk.sections.keys(), [&"saludo", &"quien", &"subir"], "Its parts, in order.")
	var steps: Array = talk.sections[&"saludo"]
	expect_equal(steps.size(), 7, "Comments and blank lines do not count.")
	expect_equal(steps[0].speaker, "", "Without a name it narrates.")
	expect_equal(steps[1].speaker, "Matilde", "Who speaks.")
	expect_equal(steps[1].text, "Buenas noches. ¿Sube?", "What is said, without the key.")
	expect_equal(steps[1].key, "MATILDE_SUBE", "The translation key.")
	expect_equal(steps[2].conditions, {&"conoce_a_matilde": true}, "The condition.")
	expect_equal(steps[3].target, &"subir", "Where an answer leads.")
	expect_equal(steps[4].conditions, {&"conoce_a_matilde": false}, "A negated one.")
	expect_equal(steps[5].target, &"", "An answer without an arrow.")
	expect_equal(steps[5].line_number, 8, "Each step knows its line.")
	expect_equal(talk.sections[&"subir"][0].name, &"puerta", "The name of a notice.")
	expect_equal(talk.sections[&"subir"][0].arguments, "cerrar despacio", "And its data.")

	talk = NucleusDialogue.parse("== a\r\n\\Dice: nada.\r\n\\! ojo\r\nSe lee: \\ y [b]ya[/b]\r\n"
		+ "Ana: hola: tú #K [if x and not z]\r\n? Va [si x] -> end\r\n")
	expect_equal(Array(talk.errors), [], "Windows line endings and English words.")
	steps = talk.sections[&"a"]
	expect_equal([steps[0].speaker, steps[0].text], ["", "Dice: nada."], "\\ narrates with a colon.")
	expect_equal(steps[1].text, "! ojo", "\\ starts with a symbol.")
	expect_equal(steps[2].text, "\\ y [b]ya[/b]", "Formatting is kept.")
	expect_equal([steps[3].speaker, steps[3].text], ["Ana", "hola: tú"], "Only the first colon.")
	expect_equal(steps[3].conditions, {&"x": true, &"z": false}, "Two conditions.")
	expect_equal(steps[3].key, "K", "In any order with the key.")
	expect_equal(steps[4].target, &"end", "End is a destination.")


func _test_errors() -> void:
	var talk: NucleusDialogue = NucleusDialogue.parse("\n".join([
		"antes", "== a", "-> nadie", "? -> a", "Ana:", "Ana: x [si ]", "Ana: x [si a b]",
		"Ana: x [si a", "! dos palabras", "@", "== a", "Ana: x", "== vacia", "== fin", "x",
		"== mal nombre", "? x -> dos palabras", "x #K #L",
	]), "res://x.talk")
	var lines: Array[int] = []
	for error: String in talk.errors:
		expect_true(error.begins_with("res://x.talk:"), "It says the file: %s" % error)
		lines.append(int(error.get_slice(":", 2)))
	expect_equal(lines, [1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 16, 17, 18], "All at once, in order.")
	expect_true("nadie" in talk.errors[1], "It names the missing part.")
	expect_equal(NucleusDialogue.parse("").errors.size(), 1, "An empty script is an error.")
	var player: NucleusDialoguePlayer = _player()
	expect_equal(player.start(talk), ERR_INVALID_DATA, "It does not start with errors.")
	expect_equal(player.start(null), ERR_INVALID_DATA, "Nor without a script.")
	player.free()


func _test_conversation() -> void:
	var talk: NucleusDialogue = NucleusDialogue.parse(GREETING)
	var player: NucleusDialoguePlayer = _player()
	player.values = {"jugador": "Ana"}
	expect_equal(player.start(talk), OK, "It starts.")
	expect_equal(_log, ["El ascensor se detiene con un golpe seco."], "With its first line.")
	player.advance()
	player.advance()
	expect_equal(_log.back(), "? Sí, al quinto. | ¿Quién es usted? | (No decir nada)",
		"The line that does not apply is skipped.")
	expect_equal(player.advance(), ERR_UNAVAILABLE, "An answer is needed.")
	expect_equal(player.choose(9), ERR_INVALID_PARAMETER, "One of those.")
	expect_equal(player.choose(1), OK, "Asking.")
	expect_equal(_log.back(), "Matilde: Llevo aquí más que el ascensor.", "It answers.")
	for step: int in 3:
		player.advance()
	expect_equal(_log.back(), "Matilde: Ya nos conocemos, Ana.", "It remembers, and says my name.")
	player.advance()
	expect_equal(_log.back(), "? Sí, al quinto. | (No decir nada)", "What is known is not asked.")
	player.choose(1)
	expect_equal(_log.back(), "Matilde: Qué poco hablador.", "Without an arrow it goes on below.")
	player.advance()
	expect_equal(_log.back(), "finished true", "A part that ends does not fall into the next.")
	expect_false(player.is_active(), "It is over.")
	player.start(talk, &"subir")
	expect_equal(_log.slice(-2), ["@puerta cerrar despacio", "finished true"], "The game is told.")
	player.start(NucleusDialogue.parse("== a\n? No [si x]\nLuego."))
	expect_equal(_log.back(), "Luego.", "Without possible answers it goes on.")
	player.stop()
	expect_equal(_log.back(), "finished false", "Cut short.")
	player.free()


func _test_memory() -> void:
	var memory := NucleusDialogueMemory.new()
	var told: Array[String] = []
	memory.fact_changed.connect(func(fact: StringName, value: bool) -> void:
		told.append("%s %s" % [fact, value]))
	var first: NucleusDialoguePlayer = _player()
	var second: NucleusDialoguePlayer = _player()
	first.memory = memory
	second.memory = memory
	first.start(NucleusDialogue.parse("== a\n! visto\n! visto\n! no nada"))
	expect_equal(told, ["visto true"], "Only changes are told.")
	second.start(NucleusDialogue.parse("== a\nAna: Ya lo sé. [si visto]"))
	expect_equal(_log.back(), "Ana: Ya lo sé.", "What one learns, the other knows.")
	var snapshot: Variant = JSON.parse_string(JSON.stringify(memory.capture_state()))
	memory.clear()
	expect_false(memory.knows(&"visto"), "A new game.")
	expect_equal(memory.restore_state(snapshot), OK, "It survives a saved file.")
	expect_true(memory.knows(&"visto"), "And remembers.")
	for bad: Variant in [{}, {"version": 2, "facts": []}, {"version": 1, "facts": [3]}, null]:
		expect_true(memory.restore_state(bad) != OK, "A bad save is refused: %s" % [bad])
	expect_true(memory.knows(&"visto"), "Without losing anything.")
	first.free()
	second.free()


func _test_misuse() -> void:
	var talk: NucleusDialogue = NucleusDialogue.parse(GREETING)
	var player: NucleusDialoguePlayer = _player()
	expect_equal(player.advance(), ERR_UNAVAILABLE, "Nothing to advance.")
	expect_equal(player.choose(0), ERR_UNAVAILABLE, "Nor to choose.")
	expect_equal(player.start(talk, &"nada"), ERR_DOES_NOT_EXIST, "No such part.")
	player.stop()
	expect_equal(_log, [], "And nothing is told.")
	player.start(talk)
	player.start(talk, &"quien")
	expect_equal(_log.slice(-2), ["finished false", "Matilde: Llevo aquí más que el ascensor."],
		"Starting another ends the first one.")
	player.free()


func _test_signals_that_act() -> void:
	var talk: NucleusDialogue = NucleusDialogue.parse("== a\nUno.\nDos.\n@ corta\nTres.\n== b\nOtra.")
	var player: NucleusDialoguePlayer = _player()
	player.line_started.connect(func(_line: NucleusDialogueLine) -> void: player.advance())
	player.start(talk)
	expect_equal(_log, ["Uno.", "Dos.", "@corta ", "Tres.", "finished true"], "Skipping it all.")
	player.free()
	player = _player()
	player.event_reached.connect(func(_name: StringName, _data: String) -> void: player.stop())
	player.start(talk)
	player.advance()
	player.advance()
	expect_equal(_log.back(), "finished false", "Stopping inside a notice stops.")
	player.free()
	player = _player()
	player.event_reached.connect(
		func(_name: StringName, _data: String) -> void: player.start(talk, &"b"))
	player.start(talk)
	player.advance()
	player.advance()
	expect_equal(_log.slice(-2), ["finished false", "Otra."], "Starting another inside it, too.")
	expect_true(player.is_active(), "And that one waits.")
	player.free()


func _test_endless_loop() -> void:
	var player: NucleusDialoguePlayer = _player()
	player.report_errors = false
	player.start(NucleusDialogue.parse("== a\n-> b\n== b\n-> a"))
	expect_equal(_log, ["finished false"], "It is cut instead of hanging.")
	player.free()


func _test_translation() -> void:
	var translation := Translation.new()
	translation.locale = "xx"
	translation.add_message(&"MATILDE_SUBE", &"Going up, {jugador}?")
	translation.add_message(&"Matilde", &"Mathilda")
	translation.add_message(&"Adiós.", &"Bye.")
	TranslationServer.add_translation(translation)
	var before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("xx")
	var player: NucleusDialoguePlayer = _player()
	player.values = {"jugador": "[b]Ana"}
	player.start(NucleusDialogue.parse(
		"== a\nMatilde: ¿Sube? #MATILDE_SUBE\nAdiós.\nSin traducir. #OTRA"))
	var line: NucleusDialogueLine = player.get_line()
	expect_equal(line.get_speaker_name(), "Mathilda", "Names are translated.")
	expect_equal(line.speaker, "Matilde", "But the game asks for the written one.")
	expect_equal(line.get_text(), "Going up, [b]Ana?", "By key, with the data.")
	expect_equal(line.get_bbcode(), "Going up, [lb]b]Ana?", "Data cannot format the text.")
	player.advance()
	expect_equal(player.get_line().get_text(), "Bye.", "By the line itself.")
	player.advance()
	expect_equal(player.get_line().get_text(), "Sin traducir.", "Or as written.")
	TranslationServer.set_locale(before)
	TranslationServer.remove_translation(translation)
	player.free()
	var entries: Array[PackedStringArray] = NucleusDialogue.parse(
		GREETING).get_translation_entries()
	var sources: Array[String] = []
	for entry: PackedStringArray in entries:
		sources.append(entry[0])
	expect_true("MATILDE_SUBE" in sources, "Keys are collected.")
	expect_true("Sí, al quinto." in sources, "Answers too.")
	expect_equal(sources.count("Matilde"), 1, "Each name once.")


func _test_file() -> void:
	var talk := load("res://tests/fixtures/dialogue/elevator.talk") as NucleusDialogue
	expect_true(talk != null, "Godot opens a script.")
	if talk != null:
		expect_equal(Array(talk.errors), [], "Read without errors.")
		expect_true(talk.has_section(&"visita"), "With its parts.")


func _player() -> NucleusDialoguePlayer:
	_log = []
	var player := NucleusDialoguePlayer.new()
	player.line_started.connect(func(line: NucleusDialogueLine) -> void:
		var who: String = line.speaker + ": " if line.speaker != "" else ""
		_log.append(who + line.get_text()))
	player.choices_offered.connect(func(choices: Array[NucleusDialogueLine]) -> void:
		var texts: Array[String] = []
		for choice: NucleusDialogueLine in choices:
			texts.append(choice.get_text())
		_log.append("? " + " | ".join(texts)))
	player.event_reached.connect(func(name: StringName, data: String) -> void:
		_log.append("@%s %s" % [name, data]))
	player.finished.connect(func(completed: bool) -> void:
		_log.append("finished %s" % completed))
	return player
