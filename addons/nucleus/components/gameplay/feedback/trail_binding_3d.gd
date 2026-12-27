class_name NucleusTrailBinding3D
extends Node
## Connects a native Trail3D to the life of what it follows. Trail3D draws; this shortens it with
## reduced motion, and wipes it when its owner starts again elsewhere, so that a reused
## projectile or a teleport does not leave a stroke across the level.

@export var trail: Trail3D
## Optional: starts on every acquire and is wiped on every release.
@export var poolable: NucleusPoolable
@export var starts_emitting: bool = true
@export_group("Accessibility")
@export var respect_reduced_motion: bool = true
## Share of the length that is left with reduced motion. 0 draws no trail.
@export_range(0.0, 1.0, 0.05) var reduced_motion_scale: float = 0.25

var _lifetime: float = 0.0
var _max_length: float = 0.0


func _ready() -> void:
	if trail == null:
		trail = get_parent() as Trail3D
	if trail == null:
		push_error("%s needs a Trail3D." % get_path())
		return
	_lifetime = trail.lifetime
	_max_length = trail.max_length
	trail.emitting = false
	NucleusSettings.setting_changed.connect(_on_setting_changed)
	if poolable != null:
		poolable.acquired.connect(begin.unbind(1))
		poolable.released.connect(wipe)
	elif starts_emitting:
		begin()


## Starts a new stroke from where it is now: a swing, a dash, a shot.
func begin() -> void:
	if trail == null:
		return
	_apply_motion()
	trail.clear()
	trail.emitting = _scale() > 0.0


## Stops drawing. What is left fades on its own.
func end() -> void:
	if trail != null:
		trail.emitting = false


## Stops and removes what was drawn.
func wipe() -> void:
	end()
	if trail != null:
		trail.clear()


## Call it after moving the owner at once, or the trail joins both places.
func teleported() -> void:
	if trail != null:
		trail.clear()


func _scale() -> float:
	return NucleusMotionPolicy.get_motion_scale(respect_reduced_motion, reduced_motion_scale)


## Always from the authored values, so changing the preference twice loses nothing.
func _apply_motion() -> void:
	trail.lifetime = _lifetime * _scale()
	trail.max_length = _max_length * _scale()


func _on_setting_changed(id: StringName, _value: Variant, _previous: Variant) -> void:
	if id != NucleusSettingIds.ACCESSIBILITY_REDUCED_MOTION:
		return
	_apply_motion()
	if _scale() <= 0.0:
		wipe()
