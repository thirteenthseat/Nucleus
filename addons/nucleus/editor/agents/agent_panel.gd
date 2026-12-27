@tool
extends ScrollContainer
## Tab of the dock that points the agents of this project to the Nucleus index. It shows what it
## would write and asks before writing.

const Instructions = preload("res://addons/nucleus/editor/agents/agent_instructions.gd")
const STATUS_TEXT: Array[String] = [
	"This project does not mention the index yet.",
	"The agents of this project already know the index.",
	"The lines in this project are from another version.",
	"",
]

## Another folder only in tests.
var root: String = "res://"
var _status: Label
var _preview: TextEdit
var _add: Button
var _remove: Button
var _confirm: ConfirmationDialog
var _planned: Dictionary = {}


func _ready() -> void:
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(content)
	_add_label(content, "Tell AI agents to look at addons/nucleus/AGENTS.md before they write a "
		+ "system that Nucleus already has. Only AGENTS.md and CLAUDE.md of the project change.")
	_status = _add_label(content, "")
	_add = _add_button(content, "Add or update the lines...", false)
	_remove = _add_button(content, "Remove the lines...", true)
	_preview = TextEdit.new()
	_preview.editable = false
	_preview.custom_minimum_size = Vector2(0, 260)
	_preview.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_preview)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Change the instructions for agents"
	_confirm.confirmed.connect(_apply)
	add_child(_confirm)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _status == null:
		return
	var added: Dictionary = Instructions.plan(root)
	var removed: Dictionary = Instructions.plan(root, true)
	_add.disabled = added.error != "" or added.changes.is_empty()
	_remove.disabled = removed.error != "" or removed.changes.is_empty()
	var current: int = Instructions.status(root)
	_status.text = added.error if added.error != "" else STATUS_TEXT[current]
	_preview.text = describe(added)


static func describe(planned: Dictionary) -> String:
	var parts := PackedStringArray()
	for change: Dictionary in planned.changes:
		var name: String = (change.path as String).get_file()
		if change.action == "delete":
			parts.append("DELETE %s: nothing else is in it." % name)
		elif change.action == "create":
			parts.append("CREATE %s:\n\n%s" % [name, change.after])
		elif Instructions.BEGIN in change.after:
			parts.append("CHANGE %s, only this block:\n\n%s\n%s\n%s" % [
				name, Instructions.BEGIN, Instructions.TEXT, Instructions.END])
		else:
			parts.append("CHANGE %s: the Nucleus block goes away." % name)
	return "\n\n".join(parts)


func _ask(remove: bool) -> void:
	_planned = Instructions.plan(root, remove)
	if _planned.error != "" or _planned.changes.is_empty():
		refresh()
		return
	_preview.text = describe(_planned)
	var names := PackedStringArray()
	for change: Dictionary in _planned.changes:
		names.append("%s %s" % [change.action, (change.path as String).get_file()])
	_confirm.dialog_text = "This will %s.\nThe exact text is in the panel." % " and ".join(names)
	_confirm.popup_centered()


func _apply() -> void:
	var error: Error = Instructions.apply(_planned)
	refresh()
	if error != OK:
		_status.text = "Not finished: %s. Look at both files and try again." % error_string(error)


func _add_label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _add_button(parent: Node, text: String, remove: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(_ask.bind(remove))
	parent.add_child(button)
	return button
