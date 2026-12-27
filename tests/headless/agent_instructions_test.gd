extends "res://tests/headless/test_case.gd"
## The button of the dock that writes in the AGENTS.md and CLAUDE.md of a project.

const Instructions = preload("res://addons/nucleus/editor/agents/agent_instructions.gd")
const AgentPanel = preload("res://addons/nucleus/editor/agents/agent_panel.gd")
const ROOT := "user://agent_instructions_test"

var _block: String = "\n".join([Instructions.BEGIN, Instructions.TEXT, Instructions.END])


func run() -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ROOT)
	_test_new_project()
	_test_existing_files()
	_test_windows_endings()
	_test_update()
	_test_refusals()
	_test_panel()
	_set_files(null, null)
	DirAccess.remove_absolute(ROOT)
	return finish()


func _test_new_project() -> void:
	_set_files(null, null)
	expect_equal(Instructions.status(ROOT), Instructions.Status.MISSING, "Nothing yet.")
	expect_equal(Instructions.apply(Instructions.plan(ROOT)), OK, "It writes.")
	expect_equal(_file("AGENTS.md"), _block + "\n", "Only the block.")
	expect_equal(_file("CLAUDE.md"), "@AGENTS.md\n", "Claude Code follows it.")
	expect_equal(Instructions.status(ROOT), Instructions.Status.CURRENT, "Up to date.")
	expect_equal(Instructions.plan(ROOT).changes, [], "Twice is once.")
	expect_equal(Instructions.apply(Instructions.plan(ROOT, true)), OK, "It goes away.")
	expect_true(_file("AGENTS.md") == null and _file("CLAUDE.md") == null, "Leaving nothing.")


func _test_existing_files() -> void:
	var rules: String = "# My game\n\nÁrbol, 日本.\n"
	_set_files(rules, "@AGENTS.md\n\nMine.\n")
	Instructions.apply(Instructions.plan(ROOT))
	expect_equal(_file("AGENTS.md"), rules + "\n" + _block + "\n", "It goes at the end.")
	expect_equal(_file("CLAUDE.md"), "@AGENTS.md\n\nMine.\n", "One that imports it stays as it is.")
	Instructions.apply(Instructions.plan(ROOT, true))
	expect_equal(_file("AGENTS.md"), rules, "Removing leaves it as it was.")
	expect_equal(_file("CLAUDE.md"), "@AGENTS.md\n\nMine.\n", "Also the other.")
	_set_files(rules, "Mine, without final newline")
	Instructions.apply(Instructions.plan(ROOT))
	expect_equal(_file("CLAUDE.md"), "Mine, without final newline\n\n" + _block + "\n",
		"One that does not import it gets the block.")
	_set_files(rules, "@AGENTS.md\n")
	Instructions.apply(Instructions.plan(ROOT))
	Instructions.apply(Instructions.plan(ROOT, true))
	expect_equal(_file("CLAUDE.md"), "@AGENTS.md\n", "While AGENTS.md lives, its import lives.")


func _test_windows_endings() -> void:
	_set_files("Uno\r\nDos\r\n", "@AGENTS.md\r\n")
	Instructions.apply(Instructions.plan(ROOT))
	var text: String = _file("AGENTS.md")
	expect_equal(text.count("\n"), text.count("\r\n"), "Every ending is of Windows.")
	expect_equal(Instructions.status(ROOT), Instructions.Status.CURRENT, "And it is recognized.")
	Instructions.apply(Instructions.plan(ROOT, true))
	expect_equal(_file("AGENTS.md"), "Uno\r\nDos\r\n", "Byte by byte.")


func _test_update() -> void:
	_set_files("Antes\n" + Instructions.BEGIN + "\nold\n" + Instructions.END + " y después",
		"@AGENTS.md\n")
	expect_equal(Instructions.status(ROOT), Instructions.Status.OLD, "From another version.")
	Instructions.apply(Instructions.plan(ROOT))
	expect_equal(_file("AGENTS.md"), "Antes\n" + _block + " y después", "Only what is inside changes.")


func _test_refusals() -> void:
	for text: String in [Instructions.BEGIN + "\nx", "x\n" + Instructions.END,
			Instructions.END + Instructions.BEGIN, _block + _block]:
		_set_files(text, null)
		var planned: Dictionary = Instructions.plan(ROOT)
		expect_true(planned.error != "", "Broken marks are refused.")
		expect_equal(Instructions.apply(planned), ERR_INVALID_DATA, "Nothing is written.")
		expect_equal(_file("AGENTS.md"), text, "It stays as it was.")
		expect_true(_file("CLAUDE.md") == null, "And nothing is created.")
	var file := FileAccess.open(ROOT.path_join("AGENTS.md"), FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x41, 0x00, 0x42]))
	file.close()
	expect_true(Instructions.plan(ROOT).error != "", "What is not text is refused.")
	_set_files("Uno\n", null)
	var stale: Dictionary = Instructions.plan(ROOT)
	_set_files("Otro\n", null)
	expect_equal(Instructions.apply(stale), ERR_BUSY, "Changed meanwhile: it asks again.")
	expect_equal(_file("AGENTS.md"), "Otro\n", "Without losing the change.")


func _test_panel() -> void:
	_set_files("Uno\n", null)
	var panel: Control = AgentPanel.new()
	panel.root = ROOT
	attach_test_node(panel)
	expect_equal(panel._status.text, AgentPanel.STATUS_TEXT[0], "It says how things are.")
	expect_true(Instructions.TEXT in panel._preview.text, "It shows the exact text.")
	expect_true("CREATE CLAUDE.md" in panel._preview.text, "And what it creates.")
	expect_true(panel._remove.disabled and not panel._add.disabled, "Only what can be done.")
	expect_equal(_file("AGENTS.md"), "Uno\n", "Opening it writes nothing.")
	panel._planned = Instructions.plan(ROOT)
	panel._apply()
	expect_equal(panel._status.text, AgentPanel.STATUS_TEXT[1], "After confirming it is done.")
	expect_true(panel._add.disabled and not panel._remove.disabled, "Now it can be removed.")
	free_test_node(panel)


func _set_files(agents: Variant, claude: Variant) -> void:
	for pair: Array in [["AGENTS.md", agents], ["CLAUDE.md", claude]]:
		var path: String = ROOT.path_join(pair[0])
		if pair[1] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			continue
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer((pair[1] as String).to_utf8_buffer())


func _file(name: String) -> Variant:
	var path: String = ROOT.path_join(name)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
