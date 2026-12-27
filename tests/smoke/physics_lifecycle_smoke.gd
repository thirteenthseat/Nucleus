extends Node

var _failures: Array[String] = []
var _refreshes: int = 0
var _paths: int = 0
var _evaluations: int = 0


func _ready() -> void:
	await _check_pool_sleep()
	await _check_collision_release()
	await _check_native_query_results()
	await _check_scheduling()
	await _check_sensor_reentry()
	await _check_decal_reentry()
	if _failures.is_empty():
		print("Physics lifecycle composition: PASS")
	else:
		for failure in _failures:
			push_error(failure)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _ticks(count: int = 3) -> void:
	for index in count:
		await get_tree().physics_frame
	await get_tree().process_frame


func _check_pool_sleep() -> void:
	for body: Node in [RigidBody2D.new(), RigidBody3D.new()]:
		body.set("gravity_scale", 0.0)
		add_child(body)
		await _ticks()
		var adapter := NucleusPoolable.new()
		adapter.target = body
		adapter.manage_process_modes = false
		body.add_child(adapter)
		adapter._capture_baseline(false)
		adapter._set_inactive()
		await _ticks()
		if not bool(body.get("sleeping")):
			_failures.append("Released %s must sleep after physics synchronization." % body.get_class())
		adapter._activate({})
		await _ticks()
		if bool(body.get("sleeping")):
			_failures.append("Acquired %s must restore awake baseline." % body.get_class())
		body.queue_free()
		await _ticks()


## Moved in the tree, as a pool does, a sensor senses again what it already sensed.
func _check_sensor_reentry() -> void:
	for flat: bool in [true, false]:
		var stage: Node = Node2D.new() if flat else Node3D.new()
		var other: Node = Node2D.new() if flat else Node3D.new()
		add_child(stage)
		add_child(other)
		var shape: Node = CollisionShape2D.new() if flat else CollisionShape3D.new()
		shape.set("shape", RectangleShape2D.new() if flat else BoxShape3D.new())
		var body: Node = CharacterBody2D.new() if flat else CharacterBody3D.new()
		body.add_child(shape)
		body.add_child(NucleusTargetable.new())
		body.add_child(NucleusInteractable.new())
		stage.add_child(body)
		var ray: Node = RayCast2D.new() if flat else RayCast3D.new()
		ray.set("position", Vector2(0, -40) if flat else Vector3(0, 4, 0))
		ray.set("target_position", Vector2(0, 60) if flat else Vector3(0, -6, 0))
		var ray_sensor: Node = (
			NucleusTargetRaySensor2D.new() if flat else NucleusTargetRaySensor3D.new())
		ray.add_child(ray_sensor)
		var area_sensor: Node = (
			NucleusTargetAreaSensor2D.new() if flat else NucleusTargetAreaSensor3D.new())
		area_sensor.set("detect_areas", false)
		area_sensor.add_child(shape.duplicate())
		var interaction: Node = (
			NucleusInteractionArea2D.new() if flat else NucleusInteractionArea3D.new())
		interaction.add_child(shape.duplicate())
		var interactor := NucleusInteractor.new()
		stage.add_child(interactor)
		interaction.set("interactor", interactor)
		for sensor: Node in [ray_sensor, area_sensor]:
			var agent := NucleusTargetingAgent.new()
			stage.add_child(agent)
			sensor.set("agent", agent)
		stage.add_child(ray)
		stage.add_child(area_sensor)
		stage.add_child(interaction)
		await _ticks(6)
		for moved: bool in [false, true]:
			if moved:
				for node: Node in [ray, area_sensor, interaction]:
					node.reparent(other)
				await _ticks(6)
			var when: String = "%s, moved: %s" % [body.get_class(), moved]
			for sensor: Node in [ray_sensor, area_sensor]:
				var agent := sensor.get("agent") as NucleusTargetingAgent
				if agent.get_candidates().size() != 1:
					_failures.append("%s must sense its target (%s)." % [sensor.get_class(), when])
			if interactor.current == null:
				_failures.append("The interaction area must find its interactable (%s)." % when)
		stage.queue_free()
		other.queue_free()
		await _ticks()


func _check_decal_reentry() -> void:
	var decal := NucleusSmartDecal3D.new()
	decal.fade_after = 0.1
	decal.fade_duration = 0.05
	add_child(decal)
	var other := Node3D.new()
	add_child(other)
	decal.start_lifetime()
	decal.reparent(other)
	await get_tree().create_timer(0.4).timeout
	if is_instance_valid(decal):
		_failures.append("A decal that moved must still expire.")
	other.queue_free()


func _check_scheduling() -> void:
	var scheduler := NucleusUpdateScheduler.new()
	scheduler.max_callbacks_per_frame = 2
	add_child(scheduler)
	var brain := NucleusAIUtilityBrain.new()
	brain.update_scheduler = scheduler
	brain.evaluation_completed.connect(func(
		_option: NucleusAIUtilityOption, _score: float, _context: Dictionary,
	) -> void: _evaluations += 1)
	add_child(brain)
	await _ticks(20)
	if _evaluations == 0:
		_failures.append("Scheduled utility AI did not evaluate.")
	brain.process_mode = Node.PROCESS_MODE_DISABLED
	var old_evaluations := _evaluations
	await _ticks(20)
	if _evaluations != old_evaluations:
		_failures.append("Scheduled utility AI bypassed disabled processing.")
	remove_child(brain)
	brain.process_mode = Node.PROCESS_MODE_INHERIT
	add_child(brain)
	await _ticks(20)
	if _evaluations <= old_evaluations:
		_failures.append("Utility AI failed to resume after re-entry.")
	brain.queue_free()
	var selector := NucleusTargetingAgent.new()
	selector.update_scheduler = scheduler
	selector.selection_refreshed.connect(func(_target: NucleusTargetable) -> void:
		_refreshes += 1)
	add_child(selector)
	await _ticks(15)
	if _refreshes == 0 or selector.is_physics_processing():
		_failures.append("Targeting must dispatch through its scheduler.")
	remove_child(selector)
	var previous := _refreshes
	await _ticks(15)
	if _refreshes != previous:
		_failures.append("Detached targeting retained a callback.")
	add_child(selector)
	await _ticks(15)
	if _refreshes <= previous:
		_failures.append("Targeting failed to register on re-entry.")
	selector.process_mode = Node.PROCESS_MODE_DISABLED
	previous = _refreshes
	await _ticks(15)
	if _refreshes != previous:
		_failures.append("Scheduler bypassed disabled targeting.")
	selector.queue_free()
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([
		Vector3(-10, 0, -10), Vector3(-10, 0, 10),
		Vector3(10, 0, 10), Vector3(10, 0, -10),
	])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	add_child(region)
	var actor := Node3D.new()
	add_child(actor)
	var agent := NavigationAgent3D.new()
	actor.add_child(agent)
	var follower := NucleusNavigationFollower3D.new()
	follower.agent = agent
	follower.origin = actor
	follower.update_scheduler = scheduler
	follower.target_changed.connect(func(_position: Vector3) -> void: _paths += 1)
	actor.add_child(follower)
	follower.set_target_position(Vector3(5, 0, 0))
	await _ticks(30)
	if _paths == 0 or follower.output_velocity.length() <= 0.0:
		_failures.append("Scheduled 3D navigation did not produce native path velocity.")
	actor.remove_child(follower)
	previous = _paths
	await _ticks(15)
	if _paths != previous:
		_failures.append("Detached navigation retained work.")
	actor.add_child(follower)
	follower.set_target_position(Vector3(-5, 0, 0))
	await _ticks(30)
	if _paths <= previous or follower.output_velocity.x >= 0.0:
		_failures.append("3D navigation did not resume on re-entry.")
	actor.queue_free()
	region.queue_free()
	scheduler.queue_free()
	await _ticks()


func _check_collision_release() -> void:
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	body.add_child(shape)
	shape.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	body.free()
	var pool := NucleusObjectPool.new()
	pool.packed_scene = packed
	pool.prewarm_count = 1
	pool.maximum_size = 1
	add_child(pool)
	var area := Area2D.new()
	var sensor_shape := CollisionShape2D.new()
	sensor_shape.shape = CircleShape2D.new()
	area.add_child(sensor_shape)
	add_child(area)
	var release_on_contact := func(instance: Node2D) -> void: pool.release(instance)
	area.body_entered.connect(release_on_contact)
	var instance := pool.acquire() as CharacterBody2D
	instance.velocity = Vector2(100, 0)
	await _ticks(8)
	if pool.get_active_count() != 0 or not instance.velocity.is_zero_approx():
		_failures.append("Release from overlap callback failed to reset root body.")
	if not (instance.get_child(0) as CollisionShape2D).disabled:
		_failures.append("Deferred release left a collision shape active.")
	area.body_entered.disconnect(release_on_contact)
	var reused := pool.acquire() as CharacterBody2D
	await _ticks()
	if reused != instance or (reused.get_child(0) as CollisionShape2D).disabled:
		_failures.append("Reacquire did not restore the same native collision shape.")
	pool.queue_free()
	area.queue_free()
	await _ticks()


func _static_box_3d(position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = position
	add_child(body)
	return body


func _static_box_2d(position: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	body.position = position
	add_child(body)
	return body


# Exercises the Godot 4.8 `*_into` query paths with real hits and misses, including
# a miss after a hit, where the reused native result keeps stale collider data.
func _check_native_query_results() -> void:
	var base3 := Vector3(500.0, 0.0, 0.0)
	var blocker3 := _static_box_3d(base3, Vector3.ONE * 2.0)
	var target3 := _static_box_3d(base3 + Vector3(0.0, 0.0, 10.0), Vector3.ONE)
	var targetable3 := NucleusTargetable.new()
	targetable3.target_point = target3
	target3.add_child(targetable3)
	var base2 := Vector2(5000.0, 0.0)
	var blocker2 := _static_box_2d(base2, Vector2(20.0, 20.0))
	var target2 := _static_box_2d(base2 + Vector2(0.0, 100.0), Vector2(10.0, 10.0))
	var targetable2 := NucleusTargetable.new()
	targetable2.target_point = target2
	target2.add_child(targetable2)
	var origin3 := Node3D.new()
	add_child(origin3)
	var origin2 := Node2D.new()
	add_child(origin2)
	await _ticks()

	var space3 := get_viewport().world_3d.direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	var blocked3 := Transform3D(Basis.IDENTITY, base3)
	var free3 := Transform3D(Basis.IDENTITY, base3 + Vector3(0.0, 0.0, -20.0))
	if NucleusPlacementQueries3D.is_transform_free(space3, sphere, blocked3):
		_failures.append("3D placement must report an occupied transform.")
	if not NucleusPlacementQueries3D.is_transform_free(space3, sphere, free3):
		_failures.append("3D placement must report an empty transform.")
	var candidates3: Array[Transform3D] = [blocked3, free3]
	if NucleusPlacementQueries3D.find_first_free_index(space3, sphere, candidates3) != 1:
		_failures.append("3D placement must skip the blocked candidate.")

	var space2 := get_viewport().world_2d.direct_space_state
	var circle := CircleShape2D.new()
	circle.radius = 2.0
	var blocked2 := Transform2D(0.0, base2)
	var free2 := Transform2D(0.0, base2 + Vector2(0.0, -200.0))
	if NucleusPlacementQueries2D.is_transform_free(space2, circle, blocked2):
		_failures.append("2D placement must report an occupied transform.")
	var candidates2: Array[Transform2D] = [blocked2, free2]
	if NucleusPlacementQueries2D.find_first_free_index(space2, circle, candidates2) != 1:
		_failures.append("2D placement must skip the blocked candidate.")

	var sight3 := NucleusTargetLineOfSightFilter3D.new()
	sight3.ray_origin = origin3
	sight3.exclude_origin_collision_object = false
	origin3.global_position = base3 + Vector3(0.0, 0.0, 4.0)
	if not sight3.accepts(null, targetable3, {}):
		_failures.append("3D line of sight must accept a visible target.")
	origin3.global_position = base3 + Vector3(0.0, 0.0, -4.0)
	if sight3.accepts(null, targetable3, {}):
		_failures.append("3D line of sight must reject an occluded target.")

	var sight2 := NucleusTargetLineOfSightFilter2D.new()
	sight2.ray_origin = origin2
	sight2.exclude_origin_collision_object = false
	origin2.global_position = base2 + Vector2(0.0, 40.0)
	if not sight2.accepts(null, targetable2, {}):
		_failures.append("2D line of sight must accept a visible target.")
	origin2.global_position = base2 + Vector2(0.0, -40.0)
	if sight2.accepts(null, targetable2, {}):
		_failures.append("2D line of sight must reject an occluded target.")

	# Filters are Nodes used here outside the tree, so they are freed explicitly.
	sight3.free()
	sight2.free()
	for node: Node in [blocker3, target3, blocker2, target2, origin3, origin2]:
		node.queue_free()
	await _ticks()
