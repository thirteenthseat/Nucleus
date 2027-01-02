class_name NucleusAnimationEventClock
extends RefCounted
## Says how long an AnimationPlayer or AnimationTree can go without being processed before an
## event of its clips is due. Whoever throttles a mixer uses it.
##
## Events are the keys of method, audio, animation and discrete value tracks. A clip that does not
## loop (a hit, a fall) cannot wait at all.

## Metadata of a throttled mixer: the instance id of who throttles it, which has wake().
const OWNER: StringName = &"nucleus_animation_owner"

const _MARGIN: float = 1.25
## Advances that a graph needs to show a transition in its values.
const _SETTLE: int = 2
const _CLIP_MARK: String = "/backward"
const _REQUESTS: Array[String] = ["/request", "/transition_request"]


class Clip:
	var node: AnimationNodeAnimation
	var position_name: StringName
	var delta_name: StringName
	var position: float = -1.0
	var delta: float = -1.0
	var is_playing: bool = false


var _mixer: AnimationMixer
var _player: AnimationPlayer
var _root: AnimationRootNode
var _clips: Array[Clip] = []
var _requests: Array[StringName] = []
var _conditions: Dictionary[StringName, bool] = {}
var _keys: Dictionary[Animation, PackedFloat32Array] = {}
var _is_stale: bool = true
var _wait: float = 0.0
var _settling: int = 0
var _player_clip: String = ""
var _player_position: float = 0.0


## Before changing the state of a mixer that may be throttled. If it is not, it does nothing.
static func wake_mixer(mixer: AnimationMixer) -> void:
	var id: int = mixer.get_meta(OWNER, 0)
	var owner := instance_from_id(id) if id != 0 else null

	if owner != null:
		owner.call(&"wake")


func bind(mixer: AnimationMixer) -> void:
	_mixer = mixer
	_player = mixer as AnimationPlayer
	refresh()


## Reads the clips again, after changing their keys or the graph.
func refresh() -> void:
	_is_stale = true
	_keys.clear()
	_wait = 0.0

	if _player != null:
		_read_player()


## Call it after each advance, with the seconds that it advanced.
func read(advanced: float) -> void:
	if _mixer is AnimationTree:
		_wait = _read_tree(_mixer as AnimationTree, advanced)
	elif _player != null:
		_wait = _read_player()
	else:
		_wait = 0.0


## Whether an event is due [param elapsed] seconds after the last read.
func is_due(elapsed: float) -> bool:
	return elapsed >= _wait


## Whether the game played or moved the clip of an AnimationPlayer since the last read.
func has_new_clip() -> bool:
	if _player == null:
		return false

	return (
		_player.current_animation != _player_clip
		or _player_clip != ""
		and not is_equal_approx(_player.current_animation_position, _player_position)
	)


## Whether the game asked something to an AnimationTree since the last read.
func was_asked() -> bool:
	for request: StringName in _requests:
		if _mixer.get(request):
			return true

	for condition: StringName in _conditions:
		if bool(_mixer.get(condition)) != _conditions[condition]:
			return true

	return false


## What it asked, by parameter.
func get_asked() -> Dictionary[StringName, Variant]:
	var asked: Dictionary[StringName, Variant] = {}

	for request: StringName in _requests:
		var value: Variant = _mixer.get(request)

		if value:
			asked[request] = value

	for condition: StringName in _conditions:
		var value := bool(_mixer.get(condition))

		if value != _conditions[condition]:
			asked[condition] = value

	return asked


## Nothing can wait in the next advances: the graph is about to change.
func expect_change() -> void:
	_settling = _SETTLE + 1
	_wait = 0.0


## Writes back how those parameters were before.
func hold_back(asked: Dictionary[StringName, Variant]) -> void:
	for parameter: StringName in asked:
		if _conditions.has(parameter):
			_mixer.set(parameter, _conditions[parameter])
		elif asked[parameter] is String:
			_mixer.set(parameter, "")
		else:
			_mixer.set(parameter, 0)


func _read_player() -> float:
	_player_clip = _player.current_animation

	if _player_clip == "":
		return INF

	_player_position = _player.current_animation_position

	if _player.has_section():
		return 0.0

	return _get_wait(
		_player.get_animation(_player_clip), _player_position, _player.get_playing_speed()
	)


func _read_tree(tree: AnimationTree, advanced: float) -> float:
	if _is_stale or tree.tree_root != _root:
		_read_graph(tree)

	for condition: StringName in _conditions:
		_conditions[condition] = bool(tree.get(condition))

	if advanced <= 0.0:
		return 0.0

	var wait := INF

	for clip: Clip in _clips:
		var position: float = tree.get(clip.position_name)
		var delta: float = tree.get(clip.delta_name)
		var is_moving := position != clip.position or delta != clip.delta
		clip.position = position
		clip.delta = delta

		var is_new := is_moving and not clip.is_playing

		if is_moving != clip.is_playing:
			clip.is_playing = is_moving
			_settling = _SETTLE

		# The values of a clip that is not playing stay as they were.
		if not is_moving or not tree.has_animation(clip.node.animation):
			continue

		# The speed of a new one is not known until the next time.
		if is_new or clip.node.use_custom_timeline:
			wait = 0.0
			continue

		wait = minf(wait, _get_wait(
			tree.get_animation(clip.node.animation), position, delta / advanced
		) / _MARGIN)

	if _settling > 0:
		_settling -= 1
		return 0.0

	return wait


func _get_wait(clip: Animation, position: float, speed: float) -> float:
	if clip == null or is_zero_approx(speed):
		return INF

	if clip.loop_mode == Animation.LOOP_NONE:
		var is_over := position >= clip.length if speed > 0.0 else position <= 0.0
		return INF if is_over else 0.0

	var nearest := INF

	for key: float in _get_event_times(clip):
		var ahead := fposmod(key - position, clip.length)

		# Going back, or and forth, the closest one on any side is the safe answer.
		if speed < 0.0 or clip.loop_mode == Animation.LOOP_PINGPONG:
			ahead = minf(ahead, clip.length - ahead)

		nearest = minf(nearest, ahead)

	return nearest / absf(speed)


func _get_event_times(clip: Animation) -> PackedFloat32Array:
	if _keys.has(clip):
		return _keys[clip]

	var times := PackedFloat32Array()

	for track: int in clip.get_track_count():
		if clip.track_is_enabled(track) and _has_events(clip, track):
			for key: int in clip.track_get_key_count(track):
				times.append(clip.track_get_key_time(track, key))

	_keys[clip] = times
	return times


func _has_events(clip: Animation, track: int) -> bool:
	match clip.track_get_type(track):
		Animation.TYPE_METHOD, Animation.TYPE_AUDIO, Animation.TYPE_ANIMATION:
			return true
		Animation.TYPE_VALUE:
			return clip.value_track_get_update_mode(track) == Animation.UPDATE_DISCRETE
		_:
			return false


func _read_graph(tree: AnimationTree) -> void:
	_is_stale = false
	_watch_root(tree.tree_root)
	_clips.clear()
	_requests.clear()
	_conditions.clear()

	for property: Dictionary in tree.get_property_list():
		var path: String = property["name"]

		if not path.begins_with("parameters/"):
			continue

		if path.ends_with(_CLIP_MARK):
			_add_clip(path.trim_suffix(_CLIP_MARK))
		elif "/conditions/" in path:
			_conditions[StringName(path)] = false
		elif _REQUESTS.any(path.ends_with):
			_requests.append(StringName(path))


func _watch_root(root: AnimationRootNode) -> void:
	if root == _root:
		return

	if _root != null and _root.tree_changed.is_connected(refresh):
		_root.tree_changed.disconnect(refresh)

	_root = root

	if _root != null:
		_root.tree_changed.connect(refresh)


func _add_clip(path: String) -> void:
	var node: AnimationNode = _root

	for part: String in path.split("/").slice(1):
		node = _get_child(node, part)

	if node is AnimationNodeAnimation:
		var clip := Clip.new()
		clip.node = node
		clip.position_name = StringName(path + "/current_position")
		clip.delta_name = StringName(path + "/current_delta")
		_clips.append(clip)


func _get_child(node: AnimationNode, child: String) -> AnimationNode:
	if node is AnimationNodeBlendTree or node is AnimationNodeStateMachine:
		return node.call(&"get_node", StringName(child))

	if node is AnimationNodeBlendSpace1D or node is AnimationNodeBlendSpace2D:
		var point: int = node.call(&"find_blend_point_by_name", StringName(child))
		return node.call(&"get_blend_point_node", point) if point >= 0 else null

	return null
