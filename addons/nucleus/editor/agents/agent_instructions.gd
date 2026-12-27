@tool
extends RefCounted
## The lines that tell the agents of a project to look at the Nucleus index. Only text between its
## own marks is written, and only when apply() is called with a plan that somebody has seen.

enum Status { MISSING, CURRENT, OLD, BROKEN }

const BEGIN := "<!-- nucleus:begin -->"
const END := "<!-- nucleus:end -->"
const IMPORT := "@AGENTS.md"
const TEXT := """## Nucleus

This project has the Nucleus addon. Before you write a system (saving, settings, audio, input,
camera, movement, damage, UI, AI, dialogue, pooling...), read `addons/nucleus/AGENTS.md`: it lists
what already exists. Use it when it fits. If it does not, say why in one line and write your own in
the game. Never edit `addons/nucleus/`."""


## `error` is empty when it can be applied. `changes` holds path, before, after and what is done;
## before is null for a new file, and after is null for one that is deleted.
static func plan(root: String, remove: bool = false) -> Dictionary:
	var result: Dictionary = {"error": "", "changes": []}
	var agents: Dictionary = _read(root.path_join("AGENTS.md"))
	var claude: Dictionary = _read(root.path_join("CLAUDE.md"))
	for file: Dictionary in [agents, claude]:
		if file.error != "":
			result.error = file.error
			return result
	if remove:
		_add_change(result, agents, _without_block(agents.text))
		var is_ours: bool = claude.text == IMPORT + "\n"
		if is_ours and agents.text != null and _without_block(agents.text) == null:
			_add_change(result, claude, null)
		elif claude.text != null:
			_add_change(result, claude, _without_block(claude.text))
		return result
	_add_change(result, agents, _with_block(agents.text))
	if claude.text == null:
		_add_change(result, claude, IMPORT + "\n")
	elif not IMPORT in claude.text or BEGIN in claude.text:
		_add_change(result, claude, _with_block(claude.text))
	return result


static func status(root: String) -> Status:
	var current: Dictionary = plan(root)
	if current.error != "":
		return Status.BROKEN
	if current.changes.is_empty():
		return Status.CURRENT
	for change: Dictionary in current.changes:
		if change.before != null and BEGIN in change.before:
			return Status.OLD
	return Status.MISSING


## Refuses if a file has changed since the plan was made.
static func apply(planned: Dictionary) -> Error:
	if planned.error != "":
		return ERR_INVALID_DATA
	for change: Dictionary in planned.changes:
		if _read(change.path).text != change.before:
			return ERR_BUSY
	for change: Dictionary in planned.changes:
		if change.after == null:
			var removed: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(change.path))
			if removed != OK:
				return removed
			continue
		var file := FileAccess.open(change.path, FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_buffer((change.after as String).to_utf8_buffer())
		if file.get_error() != OK:
			return file.get_error()
	return OK


static func _add_change(result: Dictionary, file: Dictionary, after: Variant) -> void:
	if file.text == after:
		return
	var action: String = "change"
	if file.text == null:
		action = "create"
	elif after == null:
		action = "delete"
	result.changes.append({
		"path": file.path, "before": file.text, "after": after, "action": action})


## `text` is null when there is no file.
static func _read(path: String) -> Dictionary:
	var file: Dictionary = {"path": path, "text": null, "error": ""}
	if not FileAccess.file_exists(path):
		return file
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if FileAccess.get_open_error() != OK:
		file.error = "%s cannot be read." % path.get_file()
		return file
	var text: String = bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		file.error = "%s is not plain UTF-8. Add the lines by hand." % path.get_file()
		return file
	file.text = text
	var begins: int = text.count(BEGIN)
	if begins != text.count(END) or begins > 1 or text.find(BEGIN) > text.find(END):
		file.error = "%s has broken or repeated Nucleus marks. Fix them by hand." % path.get_file()
	return file


static func _with_block(text: Variant) -> String:
	var before: String = text if text != null else ""
	var ending: String = "\r\n" if "\r\n" in before else "\n"
	var block: String = "\n".join([BEGIN, TEXT, END]).replace("\r", "").replace("\n", ending)
	if BEGIN in before:
		var tail: String = before.substr(before.find(END) + END.length())
		return before.left(before.find(BEGIN)) + block + tail
	if before.is_empty():
		return block + ending
	return before + ("" if before.ends_with("\n") else ending) + ending + block + ending


## Null when nothing else was in the file.
static func _without_block(text: Variant) -> Variant:
	if text == null or not BEGIN in text:
		return text
	var ending: String = "\r\n" if "\r\n" in text else "\n"
	var head: String = text.left(text.find(BEGIN))
	var tail: String = text.substr(text.find(END) + END.length()).trim_prefix(ending)
	if head.ends_with(ending + ending):
		head = head.trim_suffix(ending)
	return null if (head + tail).is_empty() else head + tail
