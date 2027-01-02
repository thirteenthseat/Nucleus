@tool
class_name NucleusAnimationAutoQuality3D
extends Node3D
## Chooses the quality of a character by how big it is on the screen and whether it is seen.
##
## Place it at the middle of the body, next to the NucleusAnimationQualityController3D that does
## the work. It only changes what is drawn.

const _FOV: float = 75.0
const _SLACK: float = 1.1

@export var controller: NucleusAnimationQualityController3D:
	set(value):
		controller = value
		update_configuration_warnings()

## For the player, or a boss: always full.
@export var keep_full: bool = false:
	set(value):
		keep_full = value
		refresh()

@export_group("Distances")
## Metres, for a camera of 75 degrees. Zooming in brings the character closer.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var reduced_distance: float = 15.0
@export_range(0.0, 500.0, 0.5, "or_greater", "suffix:m") var minimal_distance: float = 35.0
## For split screen. Empty, the current camera of the viewport.
@export var cameras: Array[Camera3D] = []

@export_group("Off screen")
@export_enum("Minimal", "Reduced", "Full") var off_screen_quality: int = 0
## Box that has to be seen, around this node. Leave room for weapons and big moves.
@export var bounds := AABB(Vector3(-1.0, -1.25, -1.0), Vector3(2.0, 2.5, 2.0)):
	set(value):
		bounds = value

		if _notifier != null:
			_notifier.aabb = value

@export_range(0.0, 5.0, 0.1, "suffix:s") var off_screen_delay: float = 0.5
@export_group("")
@export_range(0.05, 2.0, 0.05, "suffix:s") var check_interval: float = 0.25:
	set(value):
		check_interval = maxf(value, 0.05)

		if _timer != null:
			_timer.start(check_interval)

var _notifier: VisibleOnScreenNotifier3D
var _is_seen: bool = true
var _unseen_time: float = 0.0
var _timer: Timer


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = bounds
	_notifier.screen_entered.connect(_on_seen)
	_notifier.screen_exited.connect(_on_unseen)
	add_child(_notifier, false, INTERNAL_MODE_FRONT)
	# Until the first frames are drawn nobody has been seen.
	_is_seen = false
	_timer = Timer.new()
	_timer.timeout.connect(_check)
	add_child(_timer, false, INTERNAL_MODE_FRONT)
	# Not all the characters on the same frame.
	_timer.start(check_interval * (1.0 + get_instance_id() % 16) / 16.0)


func _check() -> void:
	if not _is_seen:
		_unseen_time += _timer.wait_time

	if _timer.wait_time != check_interval:
		_timer.start(check_interval)

	refresh()


func _get_configuration_warnings() -> PackedStringArray:
	if controller == null:
		return PackedStringArray(["Assign the animation quality controller."])

	return PackedStringArray()


## Chooses now. For cuts of camera and teleports.
func refresh() -> void:
	if controller != null and is_inside_tree() and not Engine.is_editor_hint():
		controller.set_quality(_choose(controller.quality))


func _choose(current: int) -> int:
	if keep_full:
		return NucleusAnimationQualityProfile3D.Quality.FULL

	if not _is_seen and _unseen_time >= off_screen_delay:
		return off_screen_quality

	var distance := _get_distance()

	# A bit more to go down than to come back, or it would flicker at the limit.
	if distance > minimal_distance * _get_slack(
		current, NucleusAnimationQualityProfile3D.Quality.MINIMAL
	):
		return NucleusAnimationQualityProfile3D.Quality.MINIMAL

	if distance > reduced_distance * _get_slack(
		current, NucleusAnimationQualityProfile3D.Quality.REDUCED
	):
		return NucleusAnimationQualityProfile3D.Quality.REDUCED

	return NucleusAnimationQualityProfile3D.Quality.FULL


func _get_slack(current: int, limit: int) -> float:
	return _SLACK if current > limit else 1.0


func _get_distance() -> float:
	if cameras.is_empty():
		return _get_distance_to(get_viewport().get_camera_3d())

	var nearest := INF

	for camera: Camera3D in cameras:
		nearest = minf(nearest, _get_distance_to(camera))

	return nearest


func _get_distance_to(camera: Camera3D) -> float:
	if camera == null or not camera.is_inside_tree():
		return 0.0 if cameras.is_empty() else INF

	var reference := tan(deg_to_rad(_FOV) * 0.5)

	match camera.projection:
		Camera3D.PROJECTION_ORTHOGONAL:
			return camera.size * 0.5 / reference
		Camera3D.PROJECTION_PERSPECTIVE:
			var distance := camera.global_position.distance_to(global_position)
			return distance * tan(deg_to_rad(camera.fov) * 0.5) / reference
		_:
			return camera.global_position.distance_to(global_position)


func _on_seen() -> void:
	_is_seen = true
	_unseen_time = 0.0
	refresh()


func _on_unseen() -> void:
	_is_seen = false
