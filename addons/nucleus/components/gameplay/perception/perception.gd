class_name NucleusPerception
extends Node
## What an enemy sees, hears and remembers. Sight comes from its [NucleusTargetingAgent], with the
## sensors and filters of the scene; without one it is blind. It decides nothing: the game moves,
## attacks and warns the others.

signal state_changed(current: NucleusAwareness.State, previous: NucleusAwareness.State)
signal noise_heard(noise: NucleusNoise)

const GROUP := &"nucleus_perception"

## Give it filters of angle, distance and line of sight: whatever it selects is seen.
@export var targeting_agent: NucleusTargetingAgent
## Empty uses the default numbers.
@export var profile: NucleusPerceptionProfile:
	set(value):
		profile = value
		_awareness.profile = value if value != null else NucleusPerceptionProfile.new()
## The Node2D or Node3D whose position sees and hears. The parent by default.
@export var source: Node
## Off, it forgets everything and perceives nothing.
@export var enabled: bool = true:
	set(value):
		enabled = value
		set_physics_process(value)
		if not value:
			reset()

var _awareness := NucleusAwareness.new()
var _target: NucleusTargetable
var _is_seeing: bool = false
## How close it has been to the place it remembers.
var _closest: float = INF


func _init() -> void:
	# After the agent has chosen.
	process_physics_priority = 110
	_awareness.state_changed.connect(_on_state_changed)


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if source == null:
		source = get_parent()
	set_physics_process(enabled)


func _exit_tree() -> void:
	remove_from_group(GROUP)
	reset()


func _physics_process(delta: float) -> void:
	var seen: NucleusTargetable = targeting_agent.current if targeting_agent != null else null
	var strength: float = _sight_strength(seen)
	_is_seeing = strength > 0.0
	if _is_seeing:
		_target = seen
		_remember(_position_of(seen))
	elif _awareness.has_position:
		var gap: float = _position_here().distance_to(_awareness.last_position)
		if gap < _closest:
			_closest = gap
			_awareness.keep_going()
	_awareness.step(delta, strength)


func get_state() -> NucleusAwareness.State:
	return _awareness.state


## How sure it is, from 0 to 1.
func get_certainty() -> float:
	return _awareness.level


func is_seeing() -> bool:
	return _is_seeing


## The last one it saw, while it remembers. Null if it only heard something or that one is gone.
func get_target() -> NucleusTargetable:
	return _target if is_instance_valid(_target) else null


func has_last_known_position() -> bool:
	return _awareness.has_position


func get_last_known_position_2d() -> Vector2:
	return Vector2(_awareness.last_position.x, _awareness.last_position.y)


func get_last_known_position_3d() -> Vector3:
	return _awareness.last_position


## Makes it sure of a place: a companion warns it, or something wakes it up.
func alert_to_2d(position: Vector2) -> void:
	alert_to_3d(Vector3(position.x, position.y, 0.0))


func alert_to_3d(position: Vector3) -> void:
	if not enabled:
		return
	_remember(position)
	_awareness.make_certain()


## Ends a search, such as when it has already looked there.
func give_up() -> void:
	_awareness.give_up()


## Leaves it as new without telling anyone. Call it when a pool reuses the enemy.
func reset() -> void:
	_target = null
	_is_seeing = false
	_awareness.reset()


## True if it hears it. [NucleusNoiseEmitter] calls it.
func hear(noise: NucleusNoise) -> bool:
	if not enabled or noise == null or not is_instance_valid(noise.origin):
		return false
	if noise.source == source or not _shares_world(noise.origin):
		return false
	var ears: NucleusPerceptionProfile = _awareness.profile
	if NucleusArrayUtils.intersects(ears.ignored_noise_tags, noise.tags):
		return false
	var here: Vector3 = _position_here()
	var gap: float = here.distance_to(noise.position)
	var reach: float = noise.radius * ears.hearing
	if gap < reach and ears.wall_mask != 0 and _is_walled(here, noise):
		reach *= ears.through_walls
	if gap >= reach:
		return false
	if not _is_seeing:
		_remember(noise.position)
	noise_heard.emit(noise)
	_awareness.add(1.0 - gap / reach)
	return true


func _remember(position: Vector3) -> void:
	_awareness.remember(position)
	_closest = _position_here().distance_to(position)


func _sight_strength(seen: NucleusTargetable) -> float:
	if not is_instance_valid(seen):
		return 0.0
	var eyes: NucleusPerceptionProfile = _awareness.profile
	var strength: float = seen.visibility
	if eyes.sight_distance > 0.0:
		var gap: float = _position_here().distance_to(_position_of(seen))
		strength *= lerpf(1.0, eyes.strength_at_limit, minf(gap / eyes.sight_distance, 1.0))
	return strength


func _position_of(seen: NucleusTargetable) -> Vector3:
	if seen.has_position_3d():
		return seen.get_position_3d()
	var flat: Vector2 = seen.get_position_2d()
	return Vector3(flat.x, flat.y, 0.0)


func _position_here() -> Vector3:
	if source is Node3D:
		return (source as Node3D).global_position
	if source is Node2D:
		var flat: Vector2 = (source as Node2D).global_position
		return Vector3(flat.x, flat.y, 0.0)
	return Vector3.ZERO


func _shares_world(other: Node) -> bool:
	if not other.is_inside_tree() or source == null or not source.is_inside_tree():
		return false
	if source is Node3D and other is Node3D:
		return (source as Node3D).get_world_3d() == (other as Node3D).get_world_3d()
	if source is Node2D and other is Node2D:
		return (source as Node2D).get_world_2d() == (other as Node2D).get_world_2d()
	return false


func _is_walled(here: Vector3, noise: NucleusNoise) -> bool:
	var mask: int = _awareness.profile.wall_mask
	var bodies: Array[RID] = _bodies_of(source)
	bodies.append_array(_bodies_of(noise.source))
	if source is Node3D:
		var ray := PhysicsRayQueryParameters3D.create(here, noise.position, mask, bodies)
		var space: PhysicsDirectSpaceState3D = (source as Node3D).get_world_3d().direct_space_state
		return not space.intersect_ray(ray).is_empty()
	var from := Vector2(here.x, here.y)
	var to := Vector2(noise.position.x, noise.position.y)
	var flat_ray := PhysicsRayQueryParameters2D.create(from, to, mask, bodies)
	var flat_space: PhysicsDirectSpaceState2D = (source as Node2D).get_world_2d().direct_space_state
	return not flat_space.intersect_ray(flat_ray).is_empty()


## Neither the one that hears nor the one that makes the noise is a wall.
func _bodies_of(actor: Node) -> Array[RID]:
	var found: Array[RID] = []
	if not is_instance_valid(actor):
		return found
	var nodes: Array[Node] = [actor]
	nodes.append_array(NucleusNodeUtils.descendants(actor))
	for node: Node in nodes:
		if node is CollisionObject3D:
			found.append((node as CollisionObject3D).get_rid())
		elif node is CollisionObject2D:
			found.append((node as CollisionObject2D).get_rid())
	return found


func _on_state_changed(
	current: NucleusAwareness.State, previous: NucleusAwareness.State,
) -> void:
	if current == NucleusAwareness.State.UNAWARE:
		_target = null
	state_changed.emit(current, previous)
