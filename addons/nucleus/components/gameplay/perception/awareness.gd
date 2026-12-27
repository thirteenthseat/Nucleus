class_name NucleusAwareness
extends RefCounted
## What an enemy knows: notices little by little, remembers the place, searches and gives up.
## Rules only, without nodes or a clock of its own. [NucleusPerception] feeds it in a scene.

signal state_changed(current: State, previous: State)

enum State {
	## Knows nothing.
	UNAWARE,
	## Something was seen or heard, and where.
	SUSPICIOUS,
	## Sure.
	ALERT,
	## Was sure and lost track.
	SEARCHING,
}

var profile := NucleusPerceptionProfile.new()
## How sure it is, from 0 to 1.
var level: float = 0.0
var state: State = State.UNAWARE
## Where it last perceived something. Only with [member has_position]. 2D uses x and y.
var last_position := Vector3.ZERO
var has_position: bool = false

## Seconds since the certainty ran out.
var _quiet: float = 0.0


## `strength` goes from 0, perceives nothing, to 1, in plain sight.
func step(delta: float, strength: float) -> void:
	if delta <= 0.0:
		return
	if strength > 0.0:
		_quiet = 0.0
		level = minf(1.0, level + minf(strength, 1.0) * delta / profile.notice_seconds)
		# Searching it already knows that somebody is near: suspecting is enough.
		if level >= 1.0 or (state == State.SEARCHING and level >= profile.suspicion_at):
			_change(State.ALERT)
		elif state == State.UNAWARE and level >= profile.suspicion_at:
			_change(State.SUSPICIOUS)
		return
	var fading: float = level * profile.forget_seconds
	if delta < fading:
		level -= delta / profile.forget_seconds
		return
	level = 0.0
	# What is left of the step counts, so that the frame rate does not matter.
	_quiet += delta - fading
	if state == State.ALERT:
		_change(State.SEARCHING)
	var patience: float = 0.0
	if state == State.SEARCHING:
		patience = profile.search_seconds
	elif state == State.SUSPICIOUS:
		patience = profile.suspicion_seconds
	if level <= 0.0 and _quiet >= patience:
		give_up()


## A noise or any other sudden hint. It always makes it suspect at least.
func add(amount: float) -> void:
	_quiet = 0.0
	level = clampf(maxf(level + amount, profile.suspicion_at), 0.0, 1.0)
	if level >= 1.0:
		_change(State.ALERT)
	elif state == State.UNAWARE:
		_change(State.SUSPICIOUS)


## Its patience starts again: it is still on its way to the place.
func keep_going() -> void:
	_quiet = 0.0


func make_certain() -> void:
	_quiet = 0.0
	level = 1.0
	_change(State.ALERT)


func remember(position: Vector3) -> void:
	last_position = position
	has_position = true


## Forgets everything and tells it.
func give_up() -> void:
	_forget()
	_change(State.UNAWARE)


## Leaves it as new without telling anyone.
func reset() -> void:
	_forget()
	state = State.UNAWARE


func _forget() -> void:
	level = 0.0
	has_position = false
	_quiet = 0.0


func _change(next: State) -> void:
	if next == state:
		return
	var previous: State = state
	state = next
	state_changed.emit(state, previous)
