extends Node
## Menu, options, pause and saving around the duel.

var _menus := NucleusUIScreenStack.new()
var _pauses := NucleusUIScreenStack.new()
var _pause := NucleusUIPause.new()
var _table: VBoxContainer
var _lives: Label
var _game: Duel


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	for stack: NucleusUIScreenStack in [_menus, _pauses]:
		layer.add_child(stack)
	_pause.screen = _pauses
	_pause.enabled = false
	for helper: Node in [_pause, NucleusPointerVisibility.new(), NucleusGamepadPause.new()]:
		add_child(helper)
	var menu := NucleusUIListScreen.new("Cards")
	menu.add_choice("Play", _play)
	menu.add_choice("Options", _open_options.bind(_menus))
	menu.add_choice("Quit", NucleusApp.request_quit)
	_menus.push(menu)
	var pause := NucleusUIListScreen.new("Pause")
	pause.shade = Color(0.0, 0.0, 0.0, 0.7)
	pause.add_choice("Resume", _pause.resume)
	pause.add_choice("Options", _open_options.bind(_pauses))
	pause.add_choice("Leave", _leave)
	_pauses.push(pause)


func _open_options(stack: NucleusUIScreenStack) -> void:
	var options := NucleusUIListScreen.new("Options")
	for id: StringName in [
		&"audio/master_volume", &"localization/locale", &"game/rival_speed",
	]:
		options.add_setting(id)
	options.add_back("Back")
	stack.push(options)


func _leave() -> void:
	_pause.resume()
	_pause.enabled = false
	_game.queue_free()
	_menus.show()
	_menus.focus_default()


func _play() -> void:
	_game = Duel.new()
	_game.changed.connect(_show_table)
	_game.ended.connect(_on_ended)
	_table = VBoxContainer.new()
	_lives = Label.new()
	_table.add_child(_lives)
	for card: int in Duel.CARDS.size():
		var button := Button.new()
		button.text = "Hit %d" % Duel.CARDS[card]
		button.pressed.connect(func() -> void: _game.play(_game.you, card))
		_table.add_child(button)
	_game.add_child(_table)
	_menus.hide()
	_pause.enabled = true
	add_child(_game)
	(_table.get_child(1) as Button).grab_focus()


func _show_table() -> void:
	_lives.text = "You %d   Rival %d" % [
		_game.lives[_game.you].value, _game.lives[_game.rival].value,
	]


func _on_ended(won: bool) -> void:
	var record: Dictionary = NucleusSave.load_data("cards", {"won": 0, "lost": 0})
	record["won" if won else "lost"] += 1
	NucleusSave.save_manual("cards", record)
	_leave()
