class_name NucleusCooldown
extends Node
## Reusable one-shot cooldown built on Godot's native Timer.
##
## Cooldown state can be captured/restored so action sets compose directly with
## the existing NucleusSaveSession participant model.
##
## With [member manual_clock] the owner of a deterministic, turn-based or networked
## simulation supplies the time through [method advance]; no Timer or frame is involved.

signal started(duration: float)
signal progress_changed(progress: float)
signal became_ready
signal canceled

@export_range(0.001, 3600.0, 0.001, "or_greater")
var duration: float = 1.0
@export var ignore_time_scale: bool = false
@export var emit_progress: bool = false
## Time passes only through [method advance]. Changing it cancels a running cooldown.
@export var manual_clock: bool = false:
	set(value):
		if value == manual_clock:
			return
		if is_running():
			cancel()
		manual_clock = value

var _timer: Timer
var _manual_left: float = 0.0
var _manual_total: float = 0.0


func _enter_tree() -> void:
	# Moving the node in the tree keeps its timer.
	if _timer != null:
		return
	_timer = Timer.new()
	_timer.name = "CooldownTimer"
	_timer.one_shot = true
	_timer.process_callback = Timer.TIMER_PROCESS_IDLE
	_timer.timeout.connect(_on_timeout)
	add_child(_timer)

	set_process(false)


func _ready() -> void:
	_timer.ignore_time_scale = ignore_time_scale


func _process(_delta: float) -> void:
	if not emit_progress:
		set_process(false)
		return

	progress_changed.emit(get_progress())


func start(custom_duration: float = -1.0) -> void:
	var resolved_duration: float = (
		custom_duration
		if custom_duration > 0.0
		else duration
	)

	resolved_duration = maxf(0.001, resolved_duration)

	if manual_clock:
		_manual_total = resolved_duration
		_manual_left = resolved_duration
	else:
		_timer.start(resolved_duration)
		set_process(emit_progress)

	started.emit(resolved_duration)

	if emit_progress:
		progress_changed.emit(0.0)


func try_start(custom_duration: float = -1.0) -> bool:
	if not is_ready():
		return false

	start(custom_duration)
	return true


func restart(custom_duration: float = -1.0) -> void:
	start(custom_duration)


func cancel() -> void:
	if not is_running():
		return

	if manual_clock:
		_manual_left = 0.0
	else:
		_timer.stop()
	set_process(false)
	canceled.emit()


## Advances a [member manual_clock] cooldown by its owner's own time.
func advance(delta: float) -> Error:
	if not manual_clock:
		return ERR_UNAVAILABLE
	if not is_finite(delta) or delta < 0.0:
		return ERR_INVALID_PARAMETER
	if not is_running() or delta == 0.0:
		return OK
	_manual_left = maxf(0.0, _manual_left - delta)
	if is_running():
		if emit_progress:
			progress_changed.emit(get_progress())
	else:
		_on_timeout()
	return OK


func is_ready() -> bool:
	return not is_running()


func is_running() -> bool:
	if manual_clock:
		return _manual_left > 0.0
	return _timer != null and not _timer.is_stopped()


func get_time_left() -> float:
	if manual_clock:
		return _manual_left
	return _timer.time_left if _timer else 0.0


func get_progress() -> float:
	if not is_running():
		return 1.0

	var total: float = _manual_total if manual_clock else _timer.wait_time

	return clampf(1.0 - get_time_left() / total, 0.0, 1.0)


func capture_state() -> Dictionary:
	return {
		"running": is_running(),
		"time_left": get_time_left(),
	}


func restore_state(data: Dictionary) -> void:
	var should_run: bool = bool(
		data.get("running", false)
	)
	var time_left: float = maxf(
		0.0,
		float(data.get("time_left", 0.0)),
	)

	if should_run and time_left > 0.0:
		start(time_left)
		return

	cancel()


func _on_timeout() -> void:
	set_process(false)

	if emit_progress:
		progress_changed.emit(1.0)

	became_ready.emit()
