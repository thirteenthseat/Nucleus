extends Node
## Builds and runs the examples with most wiring, with the scripts taken from the files that agents
## read: compiling does not prove that a composition works.

const FOLDER := "res://addons/nucleus/agents/"

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_damage()
	await _test_interaction()
	await _test_target()
	await _test_pool()
	await _test_states()
	await _test_menu()
	await _test_camera_3d()
	await _test_movement_and_feedback()
	_test_save()
	_test_loot()
	await _test_text()
	print("Nucleus agent examples smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_damage() -> void:
	var stage: Node2D = _stage()
	var player := CharacterBody2D.new()
	var health := NucleusValuePool.new()
	var receiver := NucleusDamageReceiver.new()
	receiver.target_pool = health
	receiver.invulnerability_after_hit = 0.6
	var hurtbox := NucleusHurtbox2D.new()
	hurtbox.receiver = receiver
	var example: Node = _example("gameplay", "Health and damage", Node.new())
	example.health = health
	example.receiver = receiver
	for node: Node in [health, receiver, _with_shape(hurtbox), example]:
		player.add_child(node)
	stage.add_child(player)
	var spikes := NucleusHitbox2D.new()
	spikes.amount = 10.0
	spikes.repeat_seconds = 0.5
	stage.add_child(_with_shape(spikes))
	await _steps(5)
	_expect(health.value, 90.0, "The spikes hurt")
	await _steps(60)
	_expect(health.value < 90.0, true, "And keep hurting")
	health.empty()
	await _steps(2)
	_expect(is_instance_valid(player), false, "Without health it dies")
	stage.free()


func _test_interaction() -> void:
	var stage: Node2D = _stage()
	var interactor := NucleusInteractor.new()
	var input := NucleusInteractionInput.new()
	interactor.add_child(input)
	interactor.add_child(_with_shape(NucleusInteractionArea2D.new()))
	var player := Node2D.new()
	player.add_child(interactor)
	stage.add_child(player)
	var door := _example("gameplay", "Interact", Node2D.new()) as Node2D
	var interactable := NucleusInteractable.new()
	door.interactable = interactable
	door.add_child(interactable)
	door.add_child(_with_shape(Area2D.new()))
	stage.add_child(door)
	await _steps(5)
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	get_viewport().push_input(event)
	_expect(interactable.enabled, false, "The key opens the door")
	stage.free()


func _test_target() -> void:
	var stage: Node2D = _stage()
	var turret := _example("gameplay", "Choose a target", Node2D.new()) as Node2D
	var agent := NucleusTargetingAgent.new()
	agent.add_child(NucleusTargetDistanceFilter2D.new())
	agent.add_child(NucleusTargetLineOfSightFilter2D.new())
	agent.add_child(NucleusTargetDistanceScorer2D.new())
	turret.agent = agent
	turret.add_child(agent)
	var sensor := NucleusTargetAreaSensor2D.new()
	sensor.agent = agent
	turret.add_child(_with_shape(sensor, 300.0))
	stage.add_child(turret)
	var enemy := CharacterBody2D.new()
	enemy.position = Vector2(0.0, 100.0)
	enemy.add_child(NucleusTargetable.new())
	stage.add_child(_with_shape(enemy))
	await _steps(20)
	_expect(is_equal_approx(turret.rotation, PI / 2.0), true, "The turret looks at the enemy")
	stage.free()


func _test_pool() -> void:
	var stage: Node2D = _stage()
	var bullet := Node2D.new()
	var parts: Array[Node] = [
		NucleusPoolable.new(), NucleusLifetime.new(), NucleusPooledLifetimeBinding.new()]
	for part: Node in parts:
		bullet.add_child(part)
		part.owner = bullet
	(bullet.get_child(1) as NucleusLifetime).duration = 0.2
	var pool := NucleusObjectPool.new()
	pool.packed_scene = PackedScene.new()
	pool.packed_scene.pack(bullet)
	bullet.free()
	pool.prewarm_count = 3
	var gun: Node = _example("gameplay", "Reuse objects", Node2D.new())
	var spawner := NucleusSpawner2D.new()
	spawner.pool = pool
	gun.pool = pool
	gun.spawner = spawner
	gun.add_child(pool)
	gun.add_child(spawner)
	stage.add_child(gun)
	await _steps(2)
	# More times than bullets, so that they are reused.
	for shot: int in 5:
		gun.shoot()
		_expect(pool.get_active_count(), 1, "A bullet comes out")
		await _steps(30)
		_expect(pool.get_active_count(), 0, "And comes back by itself")
	gun.shoot()
	gun.on_bullet_hit(pool.get_active_instances()[0])
	_expect([pool.get_active_count(), pool.get_total_count()], [0, 3], "Or on hitting")
	stage.free()


func _test_states() -> void:
	var enemy := CharacterBody2D.new()
	var machine := NucleusStateMachine.new()
	var idle: Node = _example("gameplay", "States", Node.new())
	idle.state_id = &"idle"
	var chase := NucleusState.new()
	chase.state_id = &"chase"
	machine.add_child(idle)
	machine.add_child(chase)
	machine.initial_state = idle
	machine.actor = enemy
	enemy.add_child(machine)
	add_child(enemy)
	var changes: Array[StringName] = []
	machine.state_changed.connect(
		func(_from: NucleusState, to: NucleusState, _context: Dictionary) -> void:
			changes.append(to.get_state_id()))
	await _steps(140)
	_expect(changes, [&"chase"] as Array[StringName], "It gets bored of waiting")
	enemy.free()


func _test_menu() -> void:
	var menu: Node = _example("ui", "Menu screens and focus", Control.new())
	menu.stack = NucleusUIScreenStack.new()
	menu.main_menu = _screen("Main")
	menu.options = _screen("Options")
	menu.add_child(menu.stack)
	add_child(menu)
	_expect(menu.stack.current().name, &"Main", "The first screen")
	menu.open_options()
	await _steps(2)
	_expect(menu.stack.current().name, &"Options", "The second one")
	_expect(menu.stack.current().get_child(0).has_focus(), true, "With its focus")
	menu.stack.pop()
	_expect(menu.stack.current().name, &"Main", "And back")
	menu.free()


func _test_camera_3d() -> void:
	var stage := Node3D.new()
	var player := CharacterBody3D.new()
	var input := NucleusMotionInput.new()
	input.pointer_requires_captured_mouse = false
	player.add_child(input)
	stage.add_child(player)
	var rig := NucleusThirdPersonCameraRig3D.new()
	rig.target = player
	rig.motion_input = input
	var look := NucleusLookRig3D.new()
	look.motion_input = input
	rig.add_child(look)
	var arm := SpringArm3D.new()
	arm.add_child(Camera3D.new())
	rig.add_child(arm)
	stage.add_child(rig)
	add_child(stage)
	await _steps(2)
	input.add_pointer_delta(Vector2(200.0, 0.0))
	await _steps(3)
	_expect(absf(rig.rotation.y) > 0.01, true, "The mouse turns the camera")
	stage.free()


func _test_movement_and_feedback() -> void:
	var stage: Node2D = _stage()
	var player: Node = _example("gameplay", "Move in 2D", CharacterBody2D.new())
	player.motor = NucleusPlatformerMotor2D.new()
	player.add_child(NucleusMotionInput.new())
	player.add_child(player.motor)
	stage.add_child(player)
	var camera := Camera2D.new()
	var follow := NucleusCameraFollow2D.new()
	follow.target = player
	var feedback := NucleusCameraFeedback2D.new()
	feedback.target = camera
	camera.add_child(follow)
	camera.add_child(feedback)
	stage.add_child(camera)
	var shaker: Node = _example("gameplay", "Camera that follows and shakes", Node.new())
	shaker.feedback = feedback
	shaker.hit = NucleusCameraImpulseProfile2D.new()
	stage.add_child(shaker)
	Input.action_press(&"move_right")
	await _steps(20)
	Input.action_release(&"move_right")
	_expect((player as Node2D).position.x > 10.0, true, "It walks")
	_expect(camera.position.x > 10.0, true, "The camera follows")
	shaker.on_hurt(20.0)
	var moved: float = 0.0
	for step: int in 8:
		await get_tree().process_frame
		moved = maxf(moved, camera.offset.length())
	_expect(moved > 0.0, true, "And shakes")
	stage.free()


func _test_save() -> void:
	var keeper: Node = _example("core", "Save and load", Node.new())
	keeper.session = NucleusSaveSession.new()
	keeper.session.slot_id = "agent_examples_smoke"
	keeper.player = Node2D.new()
	keeper.player.position = Vector2(3.0, 4.0)
	keeper.add_child(keeper.session)
	keeper.add_child(keeper.player)
	add_child(keeper)
	keeper.save_game()
	keeper.player.position = Vector2.ZERO
	_expect(keeper.continue_game(), true, "It loads")
	_expect(keeper.player.position, Vector2(3.0, 4.0), "What it saved")
	NucleusSave.delete_slot("agent_examples_smoke")
	keeper.free()


func _test_loot() -> void:
	var coin := NucleusItemDefinition.new()
	coin.item_id = &"coin"
	coin.max_stack_size = 99
	var entry := NucleusLootEntry.new()
	entry.entry_id = &"coin"
	entry.payload = coin
	entry.guaranteed = true
	entry.minimum_amount = 5
	entry.maximum_amount = 5
	var chest: Node = _example("modules", "Random loot", Node.new())
	chest.roller = NucleusLootRoller.new()
	chest.roller.table = NucleusLootTable.new()
	chest.roller.table.entries.append(entry)
	chest.roller.table.rolls = 0
	chest.inventory = NucleusInventory.new()
	chest.inventory.catalog = NucleusItemCatalog.new()
	chest.inventory.catalog.items.append(coin)
	var bag: Node = _example("modules", "Inventory", Node.new())
	bag.inventory = chest.inventory
	chest.add_child(chest.roller)
	chest.add_child(chest.inventory)
	add_child(chest)
	add_child(bag)
	chest.open_chest()
	_expect(chest.inventory.get_count(&"coin"), 5, "The chest gives its coins")
	_expect(bag.pick_up(&"coin", 3), 0, "Everything fits")
	_expect(chest.inventory.get_count(&"coin"), 8, "And adds up")
	bag.free()
	chest.free()


func _test_text() -> void:
	var label: Node = _example("ui", "Text letter by letter", RichTextLabel.new())
	label.typewriter = NucleusUITypewriter.new()
	label.add_child(label.typewriter)
	add_child(label)
	label.say("Hello there")
	_expect(label.typewriter.is_revealing(), true, "It writes")
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	get_viewport().push_input(event)
	_expect(label.typewriter.is_revealing(), false, "And a key completes it")
	label.free()
	await _steps(1)


func _screen(title: String) -> PackedScene:
	var screen := NucleusUIScreen.new()
	screen.name = title
	var button := Button.new()
	screen.add_child(button)
	button.owner = screen
	screen.initial_focus = button
	var scene := PackedScene.new()
	scene.pack(screen)
	screen.free()
	return scene


func _example(file: String, title: String, node: Node) -> Node:
	var text: String = FileAccess.get_file_as_string(FOLDER + file + ".md")
	var section: String = text.get_slice("\n## " + title + "\n", 1)
	var script := GDScript.new()
	script.source_code = section.get_slice("```gdscript\n", 1).get_slice("```", 0)
	_expect(script.reload(), OK, "%s, %s compiles" % [file, title])
	node.set_script(script)
	return node


func _stage() -> Node2D:
	var stage := Node2D.new()
	add_child(stage)
	return stage


func _with_shape(body: Node, radius: float = 20.0) -> Node:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = radius
	body.add_child(shape)
	return body


func _steps(count: int) -> void:
	for step: int in count:
		await get_tree().physics_frame


func _expect(found: Variant, wanted: Variant, what: String) -> void:
	_checks += 1
	if found != wanted:
		_failures += 1
		push_error("%s: expected %s, found %s" % [what, wanted, found])
