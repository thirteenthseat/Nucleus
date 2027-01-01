class_name NucleusTestRunner
extends Node
## Runs the tests of a game: every [NucleusTestCase] in files called `*_test.gd` or `test_*.gd`.
## As a scene the Autoloads exist. The progress and the preferences of the player are not touched.
##
## godot --headless --path . res://addons/nucleus/modules/testing/test_runner.tscn -- [options]
## --folder=res://tests  --suites=jump_test,save_test
##   --only=part_of_a_name  --seconds=30  --timings
##
## A test also fails when it checks nothing, a script stops with an error, it never ends or it
## leaves nodes behind. Exit code: 0 if everything passed.

@export_dir var folder: String = "res://tests"
## Starts alone and closes the game at the end. Off, call [method run].
@export var run_on_start: bool = true
## Real seconds for each test.
@export_range(1.0, 600.0, 1.0, "or_greater") var seconds_per_test: float = 30.0

var show_timings: bool = false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if run_on_start:
		_run_from_console.call_deferred()


## Empty arguments run everything. Returns `suites`, `tests`, `checks` and `failures`, a list.
func run(wanted := PackedStringArray(), only: String = "") -> Dictionary:
	var failures := PackedStringArray()
	var totals: Dictionary = {"suites": 0, "tests": 0, "checks": 0, "failures": failures}
	var watcher := ErrorWatcher.new()
	OS.add_logger(watcher)
	var missing: Array = Array(wanted)
	for path: String in _find_files(folder):
		var suite_name: String = path.get_file().get_basename()
		if not wanted.is_empty() and suite_name not in wanted:
			continue
		missing.erase(suite_name)
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			failures.append("%s: it does not compile" % suite_name)
			continue
		if not _is_case(script):
			continue
		totals["suites"] += 1
		for method: Dictionary in script.get_script_method_list():
			var test: String = method["name"]
			if not test.begins_with("test_") or (only != "" and not test.contains(only)):
				continue
			var started: int = Time.get_ticks_msec()
			var case: NucleusTestCase = await _run_test(script, test, watcher)
			totals["tests"] += 1
			totals["checks"] += case.checks
			for problem: String in case.problems:
				failures.append("%s.%s: %s" % [suite_name, test, problem])
			if show_timings:
				print("%6d ms  %s.%s" % [Time.get_ticks_msec() - started, suite_name, test])
	OS.remove_logger(watcher)
	for suite_name: String in missing:
		failures.append("there is no suite called %s" % suite_name)
	if totals["tests"] == 0 and failures.is_empty():
		failures.append("there are no tests in %s" % folder)
	totals["failures"] = failures
	return totals


func _run_from_console() -> void:
	var wanted := PackedStringArray()
	var only: String = ""
	for argument: String in OS.get_cmdline_user_args():
		var value: String = argument.get_slice("=", 1)
		if argument.begins_with("--folder="):
			folder = value
		elif argument.begins_with("--suites="):
			for suite_name: String in value.split(",", false):
				wanted.append(suite_name.trim_suffix(".gd"))
		elif argument.begins_with("--only="):
			only = value
		elif argument.begins_with("--seconds="):
			seconds_per_test = maxf(1.0, value.to_float())
		elif argument == "--timings":
			show_timings = true
		else:
			printerr("Unknown option: %s" % argument)
			get_tree().quit(2)
			return
	var totals: Dictionary = await run(wanted, only)
	var failures: PackedStringArray = totals["failures"]
	for failure: String in failures:
		printerr("  - " + failure)
	var summary: String = "%d tests, %d checks, %d suites" % [
		totals["tests"], totals["checks"], totals["suites"]
	]
	if failures.is_empty():
		print("Tests: PASS (%s)." % summary)
	else:
		printerr("Tests: FAIL (%d failures; %s)." % [failures.size(), summary])
	# What was queued to be freed leaves before closing.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)


func _run_test(script: GDScript, test: String, watcher: ErrorWatcher) -> NucleusTestCase:
	var tree: SceneTree = get_tree()
	var before: Array[Node] = tree.root.get_children()
	var time_scale: float = Engine.time_scale
	var is_paused: bool = tree.paused
	var case: NucleusTestCase = script.new()
	case.tree = tree
	# Each test begins without saves and with the preferences as they were.
	if NucleusSave.begin_rehearsal() not in [OK, ERR_ALREADY_IN_USE]:
		case.problems.append("the progress of the player cannot be protected")
		return case
	NucleusSettings.begin_rehearsal()
	watcher.take()
	# A script that stops after an await never answers: it is watched, not awaited.
	var progress: Dictionary = {"done": false}
	_call_test(case, test, progress)
	var errors := PackedStringArray()
	var limit: int = Time.get_ticks_msec() + int(seconds_per_test * 1000.0)
	while not progress["done"] and Time.get_ticks_msec() < limit:
		await tree.process_frame
		errors.append_array(watcher.take())
		if not errors.is_empty():
			limit = mini(limit, Time.get_ticks_msec() + 1000)
	errors.append_array(watcher.take())
	for error: String in errors:
		case.problems.append("script error: " + error)
	if not progress["done"]:
		case.problems.append("it did not finish")
	elif case.checks == 0:
		case.problems.append("it checked nothing")
	case.free_nodes()
	NucleusSettings.end_rehearsal()
	NucleusSave.end_rehearsal()
	Engine.time_scale = time_scale
	tree.paused = is_paused
	# What stays would hear the input and the signals of the next test.
	for node: Node in tree.root.get_children():
		if node not in before and not node.is_queued_for_deletion():
			case.problems.append("it left %s in the tree" % node.name)
			node.free()
	return case


func _call_test(case: NucleusTestCase, test: String, progress: Dictionary) -> void:
	await case.call(&"before")
	await case.call(StringName(test))
	await case.call(&"after")
	progress["done"] = true


func _find_files(from: String) -> PackedStringArray:
	var found := PackedStringArray()
	for entry: String in ResourceLoader.list_directory(from):
		var path: String = from.path_join(entry)
		if entry.ends_with("/"):
			found.append_array(_find_files(path.trim_suffix("/")))
		elif entry.ends_with("_test.gd") or (entry.begins_with("test_") and entry.ends_with(".gd")):
			found.append(path)
	found.sort()
	return found


func _is_case(script: Script) -> bool:
	var base: Script = script.get_base_script()
	while base != null:
		if base == NucleusTestCase:
			return true
		base = base.get_base_script()
	return false


## Keeps the script errors, which may come from any thread.
class ErrorWatcher extends Logger:
	var _mutex := Mutex.new()
	var _errors := PackedStringArray()

	func take() -> PackedStringArray:
		_mutex.lock()
		var taken: PackedStringArray = _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return taken

	func _log_error(
		_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace],
	) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		_errors.append("%s (%s:%d)" % [code if rationale.is_empty() else rationale, file, line])
		_mutex.unlock()
