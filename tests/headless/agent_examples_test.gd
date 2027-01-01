extends "res://tests/headless/test_case.gd"
## The examples that agents copy must compile, and name only what exists.

const FOLDER := "res://addons/nucleus/agents/"
const FILES: Array[String] = ["core", "gameplay", "ui", "world", "modules"]


func run() -> Dictionary:
	var known: Dictionary[String, bool] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		known[entry["class"]] = true
	for service: String in ["App", "Settings", "Input", "Audio", "Save", "SceneFlow"]:
		known["Nucleus" + service] = true
	var name_finder := RegEx.create_from_string("\\bNucleus[A-Z]\\w+")
	var examples: int = 0
	for file: String in FILES:
		var text: String = FileAccess.get_file_as_string(FOLDER + file + ".md")
		expect_false(text.is_empty(), "%s.md exists." % file)
		for found: RegExMatch in name_finder.search_all(text):
			expect_true(known.has(found.get_string()), "%s.md: %s exists." % [
				file, found.get_string()])
		var title: String = ""
		var blocks: PackedStringArray = text.split("```")
		# Odd pieces are the fenced ones.
		for index: int in blocks.size():
			if index % 2 == 0:
				if blocks[index].contains("\n## "):
					title = blocks[index].get_slice("\n## ", blocks[index].count("\n## "))
					title = title.get_slice("\n", 0)
			elif blocks[index].begins_with("text\n"):
				_check_tree(blocks[index], file)
			elif blocks[index].begins_with("gdscript\n"):
				examples += 1
				var script := GDScript.new()
				script.source_code = blocks[index].trim_prefix("gdscript\n")
				expect_equal(script.reload(), OK, "%s.md, %s: it compiles." % [file, title])
	expect_equal(examples, 21, "The twenty-one systems have an example.")
	return finish()


## In the trees, `NucleusX   property = value` must name a property of that class.
func _check_tree(tree: String, file: String) -> void:
	var node_finder := RegEx.create_from_string("Nucleus[A-Z]\\w+")
	var property_finder := RegEx.create_from_string("\\b([a-z_0-9]+) = ")
	for line: String in tree.split("\n"):
		var node: RegExMatch = node_finder.search(line)
		if node == null:
			continue
		var names: Array[String] = []
		for entry: Dictionary in ProjectSettings.get_global_class_list():
			if entry["class"] == node.get_string():
				for property: Dictionary in (load(entry["path"]) as Script).get_script_property_list():
					names.append(property["name"])
		for found: RegExMatch in property_finder.search_all(line):
			expect_true(found.get_string(1) in names, "%s.md: %s has %s." % [
				file, node.get_string(), found.get_string(1)])
