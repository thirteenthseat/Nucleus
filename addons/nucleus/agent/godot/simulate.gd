extends SceneTree
## Plays seeded games with the script of --script= and writes every result to --result=.
##
## The script needs `play(game_seed: int, strategy: StringName) -> Dictionary`, which may await, and
## can offer `strategies() -> Array[StringName]`. A Node is added to the tree; a RefCounted is not.
## The first game of each strategy is played again: with the same seed it must end the same.

const PLAY := &"play"
const STRATEGIES := &"strategies"

var _changed: Array[String] = []
var _wrong: Array[Array] = []


func _initialize() -> void:
	_simulate.call_deferred()


func _simulate() -> void:
	var options: Dictionary[String, String] = {}
	for argument: String in OS.get_cmdline_user_args():
		options[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)
	var script := load(options["--script"]) as GDScript
	if script == null or not script.can_instantiate():
		quit(1)
		return
	var player: Object = script.new()
	if player is Node:
		root.add_child(player as Node)
	if not player.has_method(PLAY):
		printerr("ERROR: %s has no play()" % options["--script"])
		quit(1)
		return
	var strategies: Array = [&""]
	if player.has_method(STRATEGIES):
		strategies = player.call(STRATEGIES)
	var first: int = int(options["--seed"])
	var games: Dictionary[String, Array] = {}
	for strategy: StringName in strategies:
		var rows: Array[Dictionary] = []
		for number: int in int(options["--games"]):
			rows.append(await _play(player, first + number, strategy))
		# Compared as written: that is what anyone will read.
		if JSON.stringify(await _play(player, first, strategy)) != JSON.stringify(rows[0]):
			_changed.append(String(strategy))
		games[String(strategy)] = rows
	if player is Node:
		(player as Node).free()
	var file := FileAccess.open(options["--result"], FileAccess.WRITE)
	file.store_string(JSON.stringify({"games": games, "changed": _changed, "wrong": _wrong}))
	file.close()
	quit()


func _play(player: Object, game_seed: int, strategy: StringName) -> Dictionary:
	var result: Variant = await player.call(PLAY, game_seed, strategy)
	if result is Dictionary and not (result as Dictionary).is_empty():
		return result
	_wrong.append([String(strategy), "seed %d gave no result" % game_seed])
	return {}
