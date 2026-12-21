extends "res://tests/test_case.gd"
## Guards the rules of AGENTS.md that are easy to break without noticing. Each failure names the
## file and line. Fix the cause; change AGENTS.md first if a new design really needs otherwise.

const SOURCE_ROOT := "res://game/"
## Folders or files whose code decides the game (damage, turns, spawns, score). They take their
## time and their randomness from the match, never from the engine. Empty until you have some.
const RULE_PATHS: Array[String] = []
## Presentation that lives next to the rules it draws.
const VIEW_FILES: Array[String] = []
## Split a script by responsibility before it grows past this.
const MAX_LINES: int = 700
const MAX_COLUMNS: int = 100
const TAB_COLUMNS: String = "    "

## What Nucleus already owns: writing it elsewhere makes two owners fight.
const OWNED_BY_NUCLEUS: Dictionary[String, String] = {
	"DisplayServer\\.window_set_(mode|vsync_mode)\\s*\\(": "NucleusSettings (display)",
	"\\bEngine\\.max_fps\\s*=": "NucleusSettings (graphics/max_fps)",
	"AudioServer\\.set_bus_(volume_db|volume_linear|mute)\\s*\\(": "NucleusSettings (audio)",
	"TranslationServer\\.set_locale\\s*\\(": "NucleusSettings (localization/locale)",
	"\\bInput\\.mouse_mode\\s*=": "NucleusCursor",
	"\\bNucleusInput\\._\\w+": "a public method of NucleusInput, such as observe()",
}
const GLOBAL_RANDOM := (
	"(^|[^.\\w])(randf|randi|randfn|randf_range|randi_range|randomize)\\s*\\("
	+ "|\\.(pick_random|shuffle)\\s*\\("
)
const ENGINE_TIME := "\\bawait\\b|create_timer\\s*\\(|create_tween\\s*\\(|\\bTimer\\.new"

var _scripts: Dictionary[String, PackedStringArray] = {}


func run() -> Dictionary:
	_test_the_guard_itself()
	expect_true(
		DirAccess.dir_exists_absolute(SOURCE_ROOT), "Point SOURCE_ROOT at the game's scripts."
	)
	_collect(SOURCE_ROOT)
	for path: String in _scripts:
		_check_size(path)
		for pattern: String in OWNED_BY_NUCLEUS:
			_forbid(path, pattern, "belongs to " + OWNED_BY_NUCLEUS[pattern])
		if _is_rule(path):
			_forbid(path, GLOBAL_RANDOM, "global randomness: use the match RNG")
			_forbid(path, ENGINE_TIME, "engine time: advance it with the match delta")
	return finish()


## A pattern that no longer matches would approve everything.
func _test_the_guard_itself() -> void:
	expect_true(_finds(GLOBAL_RANDOM, "var a := randf()"), "Sees global randomness.")
	expect_true(_finds(GLOBAL_RANDOM, "cards.shuffle()"), "Sees global shuffles.")
	expect_false(_finds(GLOBAL_RANDOM, "rng.randf()"), "Accepts the match RNG.")
	expect_true(_finds(ENGINE_TIME, "await get_tree().create_timer(1).timeout"), "Sees timers.")
	expect_false(_finds(ENGINE_TIME, "# never await here"), "Ignores comments.")


func _check_size(path: String) -> void:
	var lines: PackedStringArray = _scripts[path]
	expect_true(lines.size() <= MAX_LINES + 1, "%s has %d lines (limit %d): split it." % [
		path, lines.size() - 1, MAX_LINES,
	])
	for index: int in lines.size():
		if lines[index].replace("\t", TAB_COLUMNS).length() > MAX_COLUMNS:
			expect_true(false, "%s:%d is over %d columns." % [path, index + 1, MAX_COLUMNS])


func _forbid(path: String, pattern: String, reason: String) -> void:
	var lines: PackedStringArray = _scripts[path]
	for index: int in lines.size():
		if _finds(pattern, lines[index]):
			expect_true(false, "%s:%d %s." % [path, index + 1, reason])


func _finds(pattern: String, line: String) -> bool:
	var code: String = line.strip_edges()
	return not code.begins_with("#") and RegEx.create_from_string(pattern).search(code) != null


func _is_rule(path: String) -> bool:
	if path.get_file() in VIEW_FILES:
		return false
	return RULE_PATHS.any(func(prefix: String) -> bool: return path.begins_with(prefix))


func _collect(folder: String) -> void:
	for entry: String in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_collect(folder + entry)
		elif entry.ends_with(".gd"):
			_scripts[folder + entry] = FileAccess.get_file_as_string(folder + entry).split("\n")
