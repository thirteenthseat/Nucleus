@tool
class_name NucleusDialogueParser
extends RefCounted
## Reads `.talk` scripts. It finds every error at once, with its line.

const IF_WORDS: Array[String] = ["si", "if"]
const NOT_WORDS: Array[String] = ["no", "not"]
const AND_WORDS: Array[String] = ["y", "and"]

static var _condition: RegEx = RegEx.create_from_string("\\s*\\[(?:si|if)\\b([^\\[\\]]*)\\]$")
static var _key: RegEx = RegEx.create_from_string("\\s+#([A-Z][A-Z0-9_]*)$")

var _dialogue := NucleusDialogue.new()
var _path: String = ""
var _number: int = 0
var _found: Array[Array] = []


static func parse(source: String, path: String) -> NucleusDialogue:
	var parser := NucleusDialogueParser.new()
	parser._path = path
	parser._read(source)
	return parser._dialogue


func _read(source: String) -> void:
	var section: StringName = &""
	var opened: Dictionary[StringName, int] = {}
	var is_lost: bool = false
	for raw: String in source.trim_prefix("\uFEFF").split("\n"):
		_number += 1
		var line: String = raw.strip_edges()
		if line.is_empty() or line.begins_with("//"):
			continue
		if line.begins_with("=="):
			# A wrong name still opens a part: its lines are checked, but nobody reaches it.
			section = _read_section(line.trim_prefix("==").strip_edges(), opened)
			continue
		if section == &"":
			if not is_lost:
				_fail("text before the first part. Start with: == name")
			is_lost = true
			continue
		var step: NucleusDialogueStep = _read_step(line)
		step.line_number = _number
		_dialogue.sections[section].append(step)
	if _dialogue.sections.is_empty() and _found.is_empty():
		_number = 1
		_fail("the script is empty")
	for name: StringName in opened:
		_number = opened[name]
		if _dialogue.sections[name].is_empty():
			_fail("part \"%s\" is empty" % name)
	_check_targets()
	# Those found at the end belong between the others.
	_found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for error: Array in _found:
		_dialogue.errors.append("%s:%d: %s" % [_path, error[0], error[1]])


func _read_section(name: String, opened: Dictionary[StringName, int]) -> StringName:
	var section := StringName(name)
	if not _is_name(name) or section in NucleusDialogue.ENDINGS:
		_fail("\"%s\" cannot name a part: one word, and not fin or end" % name)
		section = StringName("%d" % _number)
	elif _dialogue.sections.has(section):
		_fail("part \"%s\" is repeated" % name)
		section = StringName("%d" % _number)
	else:
		opened[section] = _number
	_dialogue.sections[section] = []
	return section


func _read_step(line: String) -> NucleusDialogueStep:
	var step := NucleusDialogueStep.new()
	var is_answer: bool = line.begins_with("?")
	var rest: String = _read_endings(line, step, is_answer)
	if line.begins_with("\\"):
		step.text = rest.substr(1)
	elif is_answer:
		step.kind = NucleusDialogueStep.Kind.CHOICE
		step.text = rest.substr(1).strip_edges()
	elif line.begins_with("->"):
		step.kind = NucleusDialogueStep.Kind.JUMP
		step.target = _read_name(rest.substr(2), "part")
	elif line.begins_with("!"):
		step.kind = NucleusDialogueStep.Kind.FACT
		var words: PackedStringArray = rest.substr(1).strip_edges().split(" ", false, 1)
		step.value = words.size() < 2 or words[0] not in NOT_WORDS
		step.name = _read_name(rest.substr(1) if step.value else words[1], "fact")
	elif line.begins_with("@"):
		step.kind = NucleusDialogueStep.Kind.EVENT
		var event: String = rest.substr(1).strip_edges()
		step.name = _read_name(event.get_slice(" ", 0), "notice")
		step.arguments = event.substr(event.get_slice(" ", 0).length()).strip_edges()
	else:
		var colon: int = rest.find(": ")
		if colon > 0:
			step.speaker = rest.left(colon).strip_edges()
			rest = rest.substr(colon + 2).strip_edges()
		elif rest.ends_with(":") and not " " in rest:
			rest = ""
		step.text = rest
	if step.kind in [NucleusDialogueStep.Kind.LINE, NucleusDialogueStep.Kind.CHOICE]:
		if step.text.is_empty():
			_fail("there is no text")
	elif step.key != "":
		_fail("only lines and answers have a translation key")
	return step


## Takes the condition, the key and the arrow off the end, in any order.
func _read_endings(line: String, step: NucleusDialogueStep, is_answer: bool) -> String:
	var rest: String = line
	var taken: Array[String] = []
	while true:
		var kind: String = ""
		var found: RegExMatch = _condition.search(rest)
		var arrow: int = rest.rfind("->") if is_answer else -1
		if found != null:
			kind = "condition"
			_read_condition(found.get_string(1), step)
			rest = rest.left(found.get_start())
		elif _key.search(rest) != null:
			kind = "key"
			found = _key.search(rest)
			step.key = found.get_string(1)
			rest = rest.left(found.get_start())
		elif arrow > 0:
			kind = "arrow"
			step.target = _read_name(rest.substr(arrow + 2), "part")
			rest = rest.left(arrow).strip_edges()
		else:
			break
		if kind in taken:
			_fail("more than one %s" % kind)
		taken.append(kind)
	for word: String in IF_WORDS:
		if "[%s " % word in rest:
			_fail("a condition goes at the end and closes with ]")
	return rest


func _read_condition(written: String, step: NucleusDialogueStep) -> void:
	var words: PackedStringArray = written.strip_edges().split(" ", false)
	var at: int = 0
	while true:
		var wanted: bool = true
		if at < words.size() and words[at] in NOT_WORDS:
			wanted = false
			at += 1
		if at >= words.size() or not _is_name(words[at]) or words[at] in AND_WORDS:
			break
		step.conditions[StringName(words[at])] = wanted
		at += 1
		if at == words.size():
			return
		if words[at] not in AND_WORDS:
			break
		at += 1
	_fail("wrong condition. Write: [si fact], [si no fact] or [si fact y other]")


func _read_name(written: String, what: String) -> StringName:
	var name: String = written.strip_edges()
	if _is_name(name) and name not in IF_WORDS + NOT_WORDS + AND_WORDS:
		return StringName(name)
	_fail("\"%s\" cannot name a %s: one word, without symbols" % [name, what])
	return &""


func _check_targets() -> void:
	for steps: Array in _dialogue.sections.values():
		for step: NucleusDialogueStep in steps:
			if step.target == &"" or step.target in NucleusDialogue.ENDINGS:
				continue
			if not _dialogue.sections.has(step.target):
				_number = step.line_number
				_fail("there is no part \"%s\"" % step.target)


func _is_name(name: String) -> bool:
	return name.is_valid_unicode_identifier()


## Only the first problem of each line, which is the one that explains the others.
func _fail(message: String) -> void:
	if _found.is_empty() or _found.back()[0] != _number:
		_found.append([_number, message])
