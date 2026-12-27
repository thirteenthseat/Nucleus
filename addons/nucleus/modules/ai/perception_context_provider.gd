@tool
class_name NucleusAIPerceptionContextProvider
extends NucleusAIContextProvider
## Tells the UtilityBrain what a [NucleusPerception] knows: `is_unaware`, `is_suspicious`,
## `is_alert`, `is_searching`, `is_seeing`, `certainty` and `last_known_position`, which is null
## when there is none.

@export var perception: NucleusPerception:
	set(value):
		_disconnect_perception()
		perception = value
		_connect_perception()
		update_configuration_warnings()


func _enter_tree() -> void:
	_connect_perception()


func _exit_tree() -> void:
	_disconnect_perception()


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if perception != null else PackedStringArray([
		"Assign a NucleusPerception.",
	])


func contribute(context: Dictionary) -> void:
	var knows: bool = is_instance_valid(perception)
	var state := NucleusAwareness.State.UNAWARE
	if knows:
		state = perception.get_state()
	context[&"is_unaware"] = state == NucleusAwareness.State.UNAWARE
	context[&"is_suspicious"] = state == NucleusAwareness.State.SUSPICIOUS
	context[&"is_alert"] = state == NucleusAwareness.State.ALERT
	context[&"is_searching"] = state == NucleusAwareness.State.SEARCHING
	context[&"is_seeing"] = knows and perception.is_seeing()
	context[&"certainty"] = perception.get_certainty() if knows else 0.0
	context[&"last_known_position"] = null
	if knows and perception.has_last_known_position():
		if perception.source is Node2D:
			context[&"last_known_position"] = perception.get_last_known_position_2d()
		else:
			context[&"last_known_position"] = perception.get_last_known_position_3d()


func _connect_perception() -> void:
	if Engine.is_editor_hint() or not is_instance_valid(perception) or not is_inside_tree():
		return
	if not perception.state_changed.is_connected(_on_state_changed):
		perception.state_changed.connect(_on_state_changed)


func _disconnect_perception() -> void:
	if is_instance_valid(perception) and perception.state_changed.is_connected(_on_state_changed):
		perception.state_changed.disconnect(_on_state_changed)


func _on_state_changed(
	_current: NucleusAwareness.State, _previous: NucleusAwareness.State,
) -> void:
	notify_context_changed()
