extends SceneTree
## Loads every script, scene, resource and shader of the game, so that the engine reports what is
## wrong in them. Used by the `check` command. Reads the paths from the file in --list=.

const LIST_ARGUMENT := "--list="


func _initialize() -> void:
	# Deferred: the services of the project exist by then.
	_load_all.call_deferred()


func _load_all() -> void:
	var list: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(LIST_ARGUMENT):
			list = argument.trim_prefix(LIST_ARGUMENT)
	var count: int = 0
	for path: String in FileAccess.get_file_as_string(list).split("\n", false):
		if load("res://" + path) == null:
			print("UNLOADED " + path)
		count += 1
	print("LOADED %d" % count)
	quit()
