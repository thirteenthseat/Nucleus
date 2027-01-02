@tool
class_name NucleusAnimationQualityController3D
extends Node
## Optional presentation-quality controller for 3D character animation.
##
## FULL restores authored behavior. REDUCED/MINIMAL may throttle pose evaluation
## and disable explicitly listed optional SkeletonModifier3D nodes.
##
## Throttling skips poses, not events: keys of method, audio and discrete tracks are played on
## their frame, and clips that do not loop keep the native rate.

signal quality_changed(quality: int)

@export var animation_tree: AnimationTree:
	set(value):
		_restore_animation_tree_mode()
		animation_tree = value
		_capture_animation_tree_mode()
		_apply_quality()
		update_configuration_warnings()

## For characters that have no AnimationTree.
@export var animation_player: AnimationPlayer:
	set(value):
		_restore_animation_tree_mode()
		animation_player = value
		_capture_animation_tree_mode()
		_apply_quality()
		update_configuration_warnings()

@export var quality_profile: NucleusAnimationQualityProfile3D:
	set(value):
		_disconnect_profile()
		quality_profile = value
		_connect_profile()
		_apply_quality()
		update_configuration_warnings()

@export_enum("Minimal", "Reduced", "Full")
var quality: int = NucleusAnimationQualityProfile3D.Quality.FULL:
	set(value):
		var resolved := clampi(
			value,
			NucleusAnimationQualityProfile3D.Quality.MINIMAL,
			NucleusAnimationQualityProfile3D.Quality.FULL,
		)

		if quality == resolved:
			return

		quality = resolved
		_apply_quality()

		if is_node_ready():
			quality_changed.emit(quality)

@export_group("Pose throttling")
## Call [method wake] before travelling a state machine by hand.
@export var allow_pose_throttling: bool = false:
	set(value):
		allow_pose_throttling = value
		_apply_quality()

@export_group("Optional modifiers")
## Disabled in Reduced and Minimal. Restored to authored state in Full.
@export var full_only_modifiers: Array[SkeletonModifier3D] = []
## Enabled in Reduced/Full and disabled in Minimal.
@export var reduced_or_full_modifiers: Array[SkeletonModifier3D] = []

var _profile_connected: NucleusAnimationQualityProfile3D
var _original_callback_mode: int = -1
var _modifier_states: Dictionary[int, bool] = {}
## The one that is throttled now.
var _mixer: AnimationMixer
var _accumulated_delta: float = 0.0
var _manual_interval: float = 0.0
## Until the next pose. The first one is at a different moment for each character.
var _pose_left: float = 0.0
var _awake_left: float = 0.0
var _clock := NucleusAnimationEventClock.new()


func _enter_tree() -> void:
	if is_node_ready():
		_bind()


func _ready() -> void:
	_bind()


func _bind() -> void:
	_capture_animation_tree_mode()
	_capture_modifier_states()
	_connect_profile()
	_apply_quality()


func _exit_tree() -> void:
	_disconnect_profile()
	_restore_animation_tree_mode()
	_restore_modifiers()


func _process(delta: float) -> void:
	_tick(delta)


func _physics_process(delta: float) -> void:
	_tick(delta)


func _tick(delta: float) -> void:
	var mixer := _mixer

	if not is_instance_valid(mixer) or not mixer.active or not mixer.can_process():
		return

	var is_awake := _awake_left > 0.0
	# Playing a clip after the end of another one brings it back.
	if mixer.is_processing_internal() or mixer.is_physics_processing_internal():
		_set_native_process(mixer, false)

	_accumulated_delta += delta
	_pose_left -= delta
	_awake_left = maxf(_awake_left - delta, 0.0)


	if mixer.callback_mode_process != _original_callback_mode:
		_follow_mode(mixer)
		return

	if _clock.was_asked():
		var asked := _clock.get_asked()
		# The time until now belongs to what was playing, not to what starts.
		_clock.hold_back(asked)
		_advance(mixer, _accumulated_delta - delta)
		_clock.expect_change()

		for parameter: StringName in asked:
			mixer.set(parameter, asked[parameter])

		_advance(mixer, delta)
	elif _clock.has_new_clip():
		# As the engine does on the first frame of a clip.
		_advance(mixer, 0.0)
	elif _pose_left <= 0.0 or is_awake or _clock.is_due(_accumulated_delta):
		_advance(mixer, _accumulated_delta)

	if _pose_left <= 0.0:
		_pose_left = maxf(_pose_left + _manual_interval, 0.0)


func _advance(mixer: AnimationMixer, seconds: float) -> void:
	# A callback of the clip may change the quality.
	_accumulated_delta = 0.0
	mixer.advance(seconds)
	_clock.read(seconds)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()

	if _get_mixer() == null:
		warnings.append(
			"Assign AnimationTree or AnimationPlayer to control pose evaluation quality."
		)

	if quality_profile != null:
		for error: String in quality_profile.get_validation_errors():
			warnings.append("Quality profile: %s" % error)

	if allow_pose_throttling and _has_root_motion():
		warnings.append("Root motion needs every pose: throttling is ignored.")

	return warnings


func set_quality(value: int) -> void:
	quality = value


## Brings the animation up to date, and keeps the native rate for [param seconds] more. Call it
## before travelling a state machine; the components of Nucleus already do.
func wake(seconds: float = 0.0) -> void:
	if _manual_interval <= 0.0:
		return

	_awake_left = maxf(_awake_left, seconds)

	if _accumulated_delta > 0.0 and _get_mixer().active:
		_advance(_get_mixer(), _accumulated_delta)

	_clock.expect_change()


func apply_now() -> void:
	_clock.refresh()

	if _manual_interval > 0.0:
		_follow_mode(_get_mixer())

	_capture_animation_tree_mode()
	_capture_modifier_states()
	_apply_quality()


func _apply_quality() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return

	_apply_modifier_quality()
	_apply_pose_quality()


func _apply_modifier_quality() -> void:
	_capture_modifier_states()

	match quality:
		NucleusAnimationQualityProfile3D.Quality.FULL:
			_restore_modifiers()

		NucleusAnimationQualityProfile3D.Quality.REDUCED:
			_set_modifier_group(full_only_modifiers, false)
			_restore_modifier_group(reduced_or_full_modifiers)

		_:
			_set_modifier_group(full_only_modifiers, false)
			_set_modifier_group(reduced_or_full_modifiers, false)


func _apply_pose_quality() -> void:
	if not _can_throttle():
		_manual_interval = 0.0
		_restore_animation_tree_mode()
		_set_ticking(false)
		return

	_capture_animation_tree_mode()
	var mixer := _get_mixer()
	_mixer = mixer

	if _manual_interval <= 0.0:
		_set_native_process(mixer, false)
		mixer.set_meta(NucleusAnimationEventClock.OWNER, get_instance_id())
		_clock.bind(mixer)
		_pose_left = (get_instance_id() % 16) / 16.0 / quality_profile.get_update_hz(quality)

	_manual_interval = 1.0 / quality_profile.get_update_hz(quality)
	_set_ticking(true)


func _can_throttle() -> bool:
	return (
		allow_pose_throttling
		and quality != NucleusAnimationQualityProfile3D.Quality.FULL
		and quality_profile != null
		and _get_mixer() != null
		and not _has_root_motion()
		# The game already advances this one.
		and _get_mixer().callback_mode_process
		!= AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	)


func _get_mixer() -> AnimationMixer:
	return animation_tree if animation_tree != null else animation_player


func _has_root_motion() -> bool:
	return _get_mixer() != null and not _get_mixer().root_motion_track.is_empty()


## The mode of the mixer is not touched: an AnimationTree starts again when it changes.
func _set_native_process(mixer: AnimationMixer, is_native: bool) -> void:
	var mode := mixer.callback_mode_process
	mixer.set_process_internal(
		is_native and mode == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	)
	mixer.set_physics_process_internal(
		is_native and mode == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	)


## The game changed the mode of the mixer, which makes the engine process it again.
func _follow_mode(mixer: AnimationMixer) -> void:
	_original_callback_mode = mixer.callback_mode_process
	_set_native_process(mixer, false)
	_apply_pose_quality()


func _is_idle(mixer: AnimationMixer) -> bool:
	return mixer is AnimationPlayer and not (mixer as AnimationPlayer).is_playing()


## On the same frames as the mixer had.
func _set_ticking(is_ticking: bool) -> void:
	var is_physics := (
		_original_callback_mode == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	)
	set_process(is_ticking and not is_physics)
	set_physics_process(is_ticking and is_physics)


func _capture_animation_tree_mode() -> void:
	if _get_mixer() == null or _original_callback_mode >= 0:
		return

	_original_callback_mode = _get_mixer().callback_mode_process


func _restore_animation_tree_mode() -> void:
	var mixer := _get_mixer()

	if mixer == null or _original_callback_mode < 0:
		return

	var is_ours := mixer.has_meta(NucleusAnimationEventClock.OWNER)
	var seconds := _accumulated_delta
	_accumulated_delta = 0.0
	_manual_interval = 0.0

	if is_ours:
		mixer.remove_meta(NucleusAnimationEventClock.OWNER)
		_set_native_process(mixer, mixer.active and not _is_idle(mixer))

	_original_callback_mode = -1

	if seconds > 0.0 and mixer.active and mixer.is_inside_tree():
		mixer.advance(seconds)


func _capture_modifier_states() -> void:
	_capture_modifier_group(full_only_modifiers)
	_capture_modifier_group(reduced_or_full_modifiers)


func _capture_modifier_group(
	modifiers: Array[SkeletonModifier3D],
) -> void:
	for modifier: SkeletonModifier3D in modifiers:
		if modifier == null:
			continue

		var key := modifier.get_instance_id()

		if not _modifier_states.has(key):
			_modifier_states[key] = modifier.active


func _restore_modifiers() -> void:
	_restore_modifier_group(full_only_modifiers)
	_restore_modifier_group(reduced_or_full_modifiers)


func _restore_modifier_group(
	modifiers: Array[SkeletonModifier3D],
) -> void:
	for modifier: SkeletonModifier3D in modifiers:
		if modifier == null:
			continue

		var key := modifier.get_instance_id()

		if _modifier_states.has(key):
			if not modifier.active:
				_forget_old_pose(modifier)

			modifier.active = bool(_modifier_states[key])


## The floor or the turn that it had when it was switched off were left behind.
func _forget_old_pose(modifier: SkeletonModifier3D) -> void:
	if modifier is NucleusFootPlacement3D:
		(modifier as NucleusFootPlacement3D).reset()
	elif modifier is NucleusHeadLook3D:
		(modifier as NucleusHeadLook3D).reset()
	elif modifier is NucleusPoseSmoother3D:
		(modifier as NucleusPoseSmoother3D).reset()


func _set_modifier_group(
	modifiers: Array[SkeletonModifier3D],
	active: bool,
) -> void:
	for modifier: SkeletonModifier3D in modifiers:
		if modifier != null:
			modifier.active = active


func _connect_profile() -> void:
	if quality_profile == null or _profile_connected == quality_profile:
		return

	_profile_connected = quality_profile

	if not quality_profile.changed.is_connected(_on_profile_changed):
		quality_profile.changed.connect(_on_profile_changed)


func _disconnect_profile() -> void:
	if _profile_connected == null:
		return

	if _profile_connected.changed.is_connected(_on_profile_changed):
		_profile_connected.changed.disconnect(_on_profile_changed)

	_profile_connected = null


func _on_profile_changed() -> void:
	update_configuration_warnings()
	_apply_quality()
