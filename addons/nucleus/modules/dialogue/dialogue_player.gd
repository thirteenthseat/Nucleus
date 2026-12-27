class_name NucleusDialoguePlayer
extends Node
## Carries one conversation at a time: who speaks, what comes next and what can be answered. It
## draws nothing and reads no input; [NucleusDialogueView] or the game does.

signal line_started(line: NucleusDialogueLine)
signal choices_offered(choices: Array[NucleusDialogueLine])
## An `@` of the script. The conversation does not wait for it.
signal event_reached(event: StringName, arguments: String)
## `completed` is false when it was cut short.
signal finished(completed: bool)

enum _Waiting { NOTHING, LINE, CHOICE }

## Steps in a row without waiting for anybody. More is a loop.
const STEP_LIMIT: int = 10000

## Shared by those that must remember the same. Empty creates its own.
@export var memory: NucleusDialogueMemory
## Data for each `{name}` of the script. One that is missing stays in sight.
@export var values: Dictionary = {}
## Writes in the log why a conversation is cut.
@export var report_errors: bool = true

var _dialogue: NucleusDialogue
var _steps: Array = []
var _index: int = 0
var _is_active: bool = false
var _is_walking: bool = false
var _waiting: _Waiting = _Waiting.NOTHING
var _line: NucleusDialogueLine
var _choices: Array[NucleusDialogueLine] = []
var _targets: Array[StringName] = []


func _exit_tree() -> void:
	stop()


## Without a section it starts with the first one. It ends the current conversation.
func start(dialogue: NucleusDialogue, section: StringName = &"") -> Error:
	if dialogue == null or not dialogue.errors.is_empty() or dialogue.sections.is_empty():
		return ERR_INVALID_DATA
	var first: StringName = section if section != &"" else dialogue.sections.keys()[0]
	if not dialogue.has_section(first):
		return ERR_DOES_NOT_EXIST
	stop()
	if _is_active:
		# Whoever heard that it finished has already started another.
		return ERR_BUSY
	if memory == null:
		memory = NucleusDialogueMemory.new()
	_dialogue = dialogue
	_is_active = true
	_go_to(first)
	_walk()
	return OK


## Goes on after a line.
func advance() -> Error:
	if _waiting != _Waiting.LINE:
		return ERR_UNAVAILABLE
	_waiting = _Waiting.NOTHING
	_walk()
	return OK


## `index` is the position in the answers offered.
func choose(index: int) -> Error:
	if _waiting != _Waiting.CHOICE:
		return ERR_UNAVAILABLE
	if index < 0 or index >= _targets.size():
		return ERR_INVALID_PARAMETER
	var target: StringName = _targets[index]
	_waiting = _Waiting.NOTHING
	_choices = []
	if target != &"":
		_go_to(target)
	_walk()
	return OK


func stop() -> void:
	if _is_active:
		_finish(false)


func is_active() -> bool:
	return _is_active


func is_waiting_for_line() -> bool:
	return _waiting == _Waiting.LINE


## The last line said, also while the answers are offered. Null without a conversation.
func get_line() -> NucleusDialogueLine:
	return _line


## Empty unless an answer is awaited.
func get_choices() -> Array[NucleusDialogueLine]:
	return _choices.duplicate()


## One loop does all the walking: a listener that acts inside a signal only leaves the state ready
## and this goes on from there.
func _walk() -> void:
	if _is_walking:
		return
	_is_walking = true
	var walked: int = 0
	while _is_active and _waiting == _Waiting.NOTHING:
		walked += 1
		if walked > STEP_LIMIT:
			if report_errors:
				NucleusLog.error("Dialogue loop that waits for nobody: %s" % (
					_dialogue.resource_path), &"Dialogue")
			_finish(false)
			break
		_take_step()
	_is_walking = false


func _take_step() -> void:
	if _index >= _steps.size():
		_finish(true)
		return
	var step: NucleusDialogueStep = _steps[_index]
	if step.kind == NucleusDialogueStep.Kind.CHOICE:
		_offer_choices()
		return
	_index += 1
	if not _applies(step):
		return
	match step.kind:
		NucleusDialogueStep.Kind.LINE:
			_line = NucleusDialogueLine.new(step, values)
			_waiting = _Waiting.LINE
			line_started.emit(_line)
		NucleusDialogueStep.Kind.FACT:
			memory.set_fact(step.name, step.value)
		NucleusDialogueStep.Kind.EVENT:
			event_reached.emit(step.name, step.arguments)
		NucleusDialogueStep.Kind.JUMP:
			_go_to(step.target)


func _offer_choices() -> void:
	_choices = []
	_targets = []
	while _index < _steps.size() and _steps[_index].kind == NucleusDialogueStep.Kind.CHOICE:
		var step: NucleusDialogueStep = _steps[_index]
		_index += 1
		if _applies(step):
			_choices.append(NucleusDialogueLine.new(step, values))
			_targets.append(step.target)
	if not _choices.is_empty():
		_waiting = _Waiting.CHOICE
		choices_offered.emit(get_choices())


func _applies(step: NucleusDialogueStep) -> bool:
	for fact: StringName in step.conditions:
		if memory.knows(fact) != step.conditions[fact]:
			return false
	return true


func _go_to(section: StringName) -> void:
	_index = 0
	# An ending has no steps, and a part without steps ends.
	_steps = _dialogue.sections.get(section, [])


func _finish(completed: bool) -> void:
	_is_active = false
	_waiting = _Waiting.NOTHING
	_line = null
	_choices = []
	finished.emit(completed)
