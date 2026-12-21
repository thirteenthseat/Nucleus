extends Node
## Runs every tests/unit/*_test.gd as a normal project scene, so the Autoloads exist.
## Options after `--`: --suites=a_test.gd,b_test.gd   --timings

const SUITES_FOLDER := "res://tests/unit/"
const SUITES_ARGUMENT := "--suites="


func _ready() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	var wanted := PackedStringArray()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(SUITES_ARGUMENT):
			wanted = argument.trim_prefix(SUITES_ARGUMENT).split(",", false)
	var names := _suite_names()
	for suite_name: String in wanted:
		if suite_name not in names:
			await _finish(0, 0, PackedStringArray(["unknown suite: " + suite_name]))
			return
	if not wanted.is_empty():
		names = wanted

	var checks: int = 0
	var failures := PackedStringArray()
	for suite_name: String in names:
		var started: int = Time.get_ticks_msec()
		var result: Dictionary = await _run_suite(suite_name)
		var suite_checks: int = int(result.get("checks", 0))
		checks += suite_checks
		if suite_checks == 0:
			# A script error ends a function silently: a suite that checked nothing failed.
			failures.append("%s: ran no checks" % suite_name)
		for failure: String in result.get("failures", PackedStringArray()):
			failures.append("%s: %s" % [suite_name, failure])
		if "--timings" in OS.get_cmdline_user_args():
			print("%6d ms  %s" % [Time.get_ticks_msec() - started, suite_name])
	if names.is_empty():
		failures.append("no suites in " + SUITES_FOLDER)
	await _finish(checks, names.size(), failures)


func _suite_names() -> PackedStringArray:
	var names := PackedStringArray()
	for entry: String in ResourceLoader.list_directory(SUITES_FOLDER):
		if entry.ends_with("_test.gd"):
			names.append(entry)
	names.sort()
	return names


func _run_suite(suite_name: String) -> Dictionary:
	# Loaded here so one suite that does not compile does not hide the others.
	var script := load(SUITES_FOLDER + suite_name) as Script
	if script == null or not script.can_instantiate():
		return {}
	var suite: RefCounted = script.new()
	var result: Variant = await suite.call(&"run")
	return result if result is Dictionary else {}


func _finish(checks: int, suites: int, failures: PackedStringArray) -> void:
	var game: String = str(ProjectSettings.get_setting("application/config/name", "Game"))
	for failure: String in failures:
		printerr("  - " + failure)
	if failures.is_empty():
		print("%s tests: PASS (%d checks, %d suites)." % [game, checks, suites])
	else:
		printerr("%s tests: FAIL (%d failures / %d checks)." % [game, failures.size(), checks])
	# Let queued frees settle before leaving.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
