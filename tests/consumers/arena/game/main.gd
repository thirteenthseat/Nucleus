extends Node
## Menu, options, pause and saving around the arena.

var _menus := NucleusUIScreenStack.new()
var _pauses := NucleusUIScreenStack.new()
var _pause := NucleusUIPause.new()
var _score := Label.new()
var _game: Arena


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_score)
	for stack: NucleusUIScreenStack in [_menus, _pauses]:
		layer.add_child(stack)
	_pause.screen = _pauses
	_pause.enabled = false
	for helper: Node in [_pause, NucleusPointerVisibility.new(), NucleusGamepadPause.new()]:
		add_child(helper)
	var menu := NucleusUIListScreen.new("Arena")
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
	_score.text = "Best: %d" % NucleusSave.load_data("arena", {"best": 0})["best"]


func _open_options(stack: NucleusUIScreenStack) -> void:
	var options := NucleusUIListScreen.new("Options")
	for id: StringName in [
		&"audio/master_volume", &"accessibility/reduced_motion", &"game/difficulty",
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
	_game = Arena.new()
	_game.scored.connect(func(points: int) -> void: _score.text = str(points))
	_game.ended.connect(_on_ended)
	add_child(_game)
	_menus.hide()
	_pause.enabled = true


func _on_ended(points: int) -> void:
	var best: int = maxi(points, NucleusSave.load_data("arena", {"best": 0})["best"])
	NucleusSave.save_manual("arena", {"best": best})
	_score.text = "Best: %d" % best
	_leave()
