extends "res://tests/headless/test_case.gd"
## A component that leaves the tree and comes back, as when a pool moves it, works as before.
##
## The sweep builds every component with lifecycle callbacks and its exported dependencies,
## moves it, and compares what it listens to, whether it processes and its children. Those
## dependencies are empty, so a few report that they lack something of their own.

const ROOTS: Array[String] = [
	"res://addons/nucleus/components",
	"res://addons/nucleus/modules",
	"res://addons/nucleus/core",
]
## Autoloads never move, and scenes with authored children are not built from a script.
const SKIPPED: Array[String] = [
	"application.gd",
	"audio_service.gd",
	"input_service.gd",
	"scene_flow_service.gd",
	"settings_service.gd",
	"development_command_palette.gd",
	"development_tools.gd",
	"ui_modal_host.gd",
	"ui_toast_host.gd",
]
## They stop processing by themselves when idle, or on purpose on leaving the tree.
const SLEEPS: Array[String] = [
	"input_rebind_capture.gd",
	"lan_discovery.gd",
	"resource_load_queue.gd",
	"status_effect_container.gd",
	"ui_hold_to_confirm.gd",
	"ui_typewriter.gd",
]
## They listen only once they are configured or used; other suites cover their return.
const LISTENS_LATER: Array[String] = [
	"directional_sprite_animator_2d.gd",
	"local_seat_guard.gd",
	"nucleus_screen_shader_stack.gd",
	"targeting_agent.gd",
	"terrain_surface_sampler_3d.gd",
	"utility_brain.gd",
]
const TOAST_HOST := "res://addons/nucleus/components/ui/toast/ui_toast_host.tscn"
## Concrete nodes for exported base types.
const CONCRETE: Dictionary[String, String] = {
	"BaseButton": "Button",
	"GeometryInstance3D": "MeshInstance3D",
	"Light3D": "OmniLight3D",
	"PhysicsBody3D": "StaticBody3D",
	"Range": "ProgressBar",
	"Viewport": "SubViewport",
}

var _classes: Dictionary[String, String] = {}
var _tree: SceneTree
var _home: Node
var _away: Node


func run() -> Dictionary:
	_tree = Engine.get_main_loop() as SceneTree
	for info: Dictionary in ProjectSettings.get_global_class_list():
		_classes[info["class"]] = info["path"]
	for root: String in ROOTS:
		_sweep(root)
	_test_pooled_enemy()
	_test_running_timers()
	_test_status_effects()
	_test_status_gate()
	_test_scheduled_update()
	_test_moved_pool()
	_test_local_player()
	_test_ui()
	_test_load_queue()
	_test_monitors()
	_test_commands()
	_test_adaptive_bindings()
	_test_platform()
	_test_save_participant()
	return finish()


func _open() -> void:
	_home = Node3D.new()
	_away = Node3D.new()
	_tree.root.add_child(_home)
	_tree.root.add_child(_away)


func _close() -> void:
	free_test_node(_home)
	free_test_node(_away)


func _add(node: Node) -> Node:
	_home.add_child(node)
	return node


func _sweep(folder: String) -> void:
	for child: String in DirAccess.get_directories_at(folder):
		_sweep(folder.path_join(child))
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd") or file in SKIPPED or file.ends_with("_commands.gd"):
			continue
		var path: String = folder.path_join(file)
		var source: String = FileAccess.get_file_as_string(path)
		if not source.contains("func _exit_tree") and not source.contains("func _enter_tree"):
			continue
		var script := load(path) as Script
		if script != null and script.can_instantiate():
			_sweep_component(script, source)


func _sweep_component(script: Script, source: String) -> void:
	var file: String = script.resource_path.get_file()
	_open()
	var component := script.new() as Node
	for property: Dictionary in component.get_property_list():
		_assign_dependency(component, property)
	_configure(component, file)
	_home.add_child(component)
	var before: Dictionary = _observe(component)
	if source.contains(".disconnect(") and file not in LISTENS_LATER:
		expect_true(before["listens"].size() > 0, "%s listens to something here." % file)
	for destination: Node in [_away, _home]:
		component.reparent(destination, false)
		var after: Dictionary = _observe(component)
		expect_equal(after["listens"], before["listens"], "%s keeps listening." % file)
		expect_equal(after["children"], before["children"], "%s keeps its children." % file)
		if file not in SLEEPS:
			expect_equal(after["runs"], before["runs"], "%s keeps processing." % file)
	_close()


func _assign_dependency(component: Node, property: Dictionary) -> void:
	var wanted: int = PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_EDITOR
	if property["type"] != TYPE_OBJECT or (property["usage"] & wanted) != wanted:
		return
	if component.get(property["name"]) != null:
		return
	var type: String = property["hint_string"]
	type = CONCRETE.get(type, type)
	var value: Object
	if type == "NucleusUIToastHost":
		value = (load(TOAST_HOST) as PackedScene).instantiate()
	elif _classes.has(type):
		var script := load(_classes[type]) as Script
		if script.can_instantiate():
			value = script.new()
	elif type != "Node" and ClassDB.can_instantiate(type):
		value = ClassDB.instantiate(type)
	if value is Node:
		_home.add_child(value)
	if value != null:
		component.set(property["name"], value)


func _configure(component: Node, file: String) -> void:
	match file:
		"attribute_property_binding.gd", "attribute_requirement.gd":
			_define_speed(component.get("attribute_set"))
			component.set("attribute_id", &"speed")
			if "property_path" in component:
				component.set("property_path", NodePath("position:x"))
				component.set("target", _home)
		"status_action_gate.gd":
			component.set("status_tag", &"stun")
		"rebind_button_binding.gd":
			component.set("action", NucleusInputActions.INTERACT)
		"motion_input.gd", "interaction_input.gd":
			component.call("bind_local_player_input", _player())


func _define_speed(attributes: NucleusAttributeSet) -> void:
	var definition := NucleusAttributeDefinition.new()
	definition.attribute_id = &"speed"
	definition.base_value = 3.0
	attributes.definitions = [definition]
	attributes.call("_build_definitions")


func _player() -> NucleusLocalPlayerInput:
	return NucleusLocalPlayerInput.new(0, NucleusInputTypes.Source.TOUCH, -1)


func _observe(component: Node) -> Dictionary:
	var listens: Array[String] = []
	for connection: Dictionary in component.get_incoming_connections():
		var origin: Signal = connection["signal"]
		var callback: Callable = connection["callable"]
		if callback.get_method().contains("::"):
			continue
		listens.append("%s.%s > %s" % [
			origin.get_object_id(), origin.get_name(), callback.get_method()])
	listens.sort()
	return {
		"listens": listens,
		"children": component.get_child_count(true),
		"runs": [component.is_processing(), component.is_physics_processing(),
			component.is_processing_input()],
	}


func _test_pooled_enemy() -> void:
	var enemy := Node3D.new()
	var parts: Array[Node] = [NucleusPoolable.new(), NucleusValuePool.new(),
		NucleusDamageReceiver.new(), NucleusEncounterCombatant.new(),
		NucleusStatusEffectContainer.new(), NucleusStatusDamageTicker.new(),
		NucleusGameplayAction.new(), NucleusCooldown.new()]
	for part: Node in parts:
		(parts[6] if part == parts[7] else enemy).add_child(part)
		part.owner = enemy
	(parts[2] as NucleusDamageReceiver).target_pool = parts[1]
	var combatant := parts[3] as NucleusEncounterCombatant
	combatant.health = parts[1]
	combatant.instance_id = &"one"
	combatant.participant_id = &"enemy"
	(parts[5] as NucleusStatusDamageTicker).status_container = parts[4]
	(parts[5] as NucleusStatusDamageTicker).receiver = parts[2]
	(parts[6] as NucleusGameplayAction).cooldown = parts[7]
	_open()
	var pool := NucleusObjectPool.new()
	pool.packed_scene = PackedScene.new()
	pool.packed_scene.pack(enemy)
	enemy.free()
	pool.active_parent = _away
	pool.prewarm_count = 1
	_add(pool)
	for life: int in 3:
		var instance: Node = pool.acquire()
		var health := instance.get_child(1) as NucleusValuePool
		health.set_value(health.maximum_value)
		var defeats: Array[StringName] = []
		var note: Callable = func(_id: StringName, _who: StringName) -> void:
			defeats.append(_id)
		var member := instance.get_child(3) as NucleusEncounterCombatant
		member.reset_defeat()
		member.defeated.connect(note)
		var available: Array[bool] = []
		var action := instance.get_child(6) as NucleusGameplayAction
		var hear: Callable = func(ready: bool) -> void: available.append(ready)
		action.availability_changed.connect(hear)
		action.cooldown.start(5.0)
		action.cooldown.cancel()
		expect_equal(available, [false, true], "Life %d: its action follows the cooldown." % life)
		health.decrease(health.maximum_value)
		expect_equal(defeats.size(), 1, "Life %d: its defeat is told." % life)
		member.defeated.disconnect(note)
		action.availability_changed.disconnect(hear)
		pool.release(instance)
	_close()


func _test_running_timers() -> void:
	_open()
	var cooldown := _add(NucleusCooldown.new()) as NucleusCooldown
	cooldown.start(30.0)
	cooldown.reparent(_away)
	expect_true(cooldown.is_running(), "A cooldown goes on after moving.")
	expect_true(cooldown.get_time_left() > 25.0, "With the time it had left.")
	var health := _add(NucleusValuePool.new()) as NucleusValuePool
	var receiver := NucleusDamageReceiver.new()
	receiver.target_pool = health
	_home.add_child(receiver)
	receiver.set_invulnerable(true, 30.0)
	receiver.reparent(_away)
	var running: int = 0
	for timer: Node in receiver.get_children(true):
		running += int(not (timer as Timer).is_stopped())
	expect_equal(running, 1, "Invulnerability still ends.")
	receiver.set_invulnerable(false)
	expect_true((receiver.get_child(0) as Timer).is_stopped(), "By the same timer.")
	health.decrease(health.maximum_value * 0.5)
	var regenerator := NucleusRegenerator.new()
	regenerator.target_pool = health
	_home.add_child(regenerator)
	regenerator.reparent(_away)
	regenerator.set_enabled(false)
	for timer: Node in regenerator.get_children(true):
		expect_true((timer as Timer).is_stopped(), "Moved, regeneration can still be stopped.")
	_close()


func _test_status_effects() -> void:
	_open()
	var container := _add(NucleusStatusEffectContainer.new()) as NucleusStatusEffectContainer
	container.apply_effect(_stun())
	container.reparent(_away)
	expect_true(container.is_processing(), "An effect goes on ageing after moving.")
	_close()


func _stun() -> NucleusStatusEffectDefinition:
	var stun := NucleusStatusEffectDefinition.new()
	stun.effect_id = &"stun"
	stun.tags = [&"stun"]
	return stun


func _test_status_gate() -> void:
	_open()
	var container := _add(NucleusStatusEffectContainer.new()) as NucleusStatusEffectContainer
	var actions := NucleusActionSet.new()
	var action := NucleusGameplayAction.new()
	actions.add_child(action)
	_home.add_child(actions)
	actions.rebuild_registry()
	var gate := NucleusStatusActionGate.new()
	gate.status_container = container
	gate.action_set = actions
	gate.status_tag = &"stun"
	_home.add_child(gate)
	container.apply_effect(_stun())
	expect_true(action.is_blocked(), "Stunned, it cannot act.")
	gate.reparent(_away)
	expect_true(action.is_blocked(), "Nor after the gate moves.")
	container.clear_effects()
	expect_false(action.is_blocked(), "Until the effect ends.")
	_close()


func _test_scheduled_update() -> void:
	_open()
	var scheduler := _add(NucleusUpdateScheduler.new()) as NucleusUpdateScheduler
	var update := NucleusScheduledUpdate.new()
	update.scheduler = scheduler
	_home.add_child(update)
	expect_equal(scheduler.get_task_count(), 1, "It has its task.")
	update.reparent(_away)
	expect_equal(update.request(), OK, "And has it after moving.")
	expect_equal(scheduler.get_task_count(), 1, "Only one.")
	_close()


func _test_moved_pool() -> void:
	_open()
	var bullet := Node.new()
	var pool := NucleusObjectPool.new()
	pool.packed_scene = PackedScene.new()
	pool.packed_scene.pack(bullet)
	bullet.free()
	pool.prewarm_count = 2
	pool.allow_growth = false
	_home.add_child(pool)
	pool.reparent(_away)
	expect_equal(pool.get_available_count(), 2, "A moved pool fills itself again.")
	expect_true(pool.acquire() != null, "And serves.")
	_close()


func _test_local_player() -> void:
	_open()
	var player: NucleusLocalPlayerInput = _player()
	for component: Node in [NucleusMotionInput.new(), NucleusInteractionInput.new()]:
		if component is NucleusInteractionInput:
			component.interactor = _add(NucleusInteractor.new())
		_home.add_child(component)
		component.call("bind_local_player_input", player)
		component.reparent(_away)
		expect_true(component.get("local_player_input") == player, "It is still that player's.")
		component.call("unbind_local_player_input")
		component.reparent(_home)
		expect_true(component.get("local_player_input") == null, "Unbound, it stays unbound.")
		component.call("bind_local_player_input", player)
		_home.remove_child(component)
		var other: NucleusLocalPlayerInput = _player()
		component.call("bind_local_player_input", other)
		_home.add_child(component)
		expect_true(component.get("local_player_input") == other, "A change made outside stays.")
		_home.remove_child(component)
		component.call("unbind_local_player_input")
		_home.add_child(component)
		expect_true(component.get("local_player_input") == null, "Unbinding outside too.")
	_close()


func _test_ui() -> void:
	_open()
	var label := _add(RichTextLabel.new()) as RichTextLabel
	label.text = "A long enough line."
	var writer := NucleusUITypewriter.new()
	writer.target = label
	writer.start_on_ready = false
	writer.respect_reduced_motion = false
	_home.add_child(writer)
	writer.restart()
	writer.reparent(_away)
	expect_true(writer.is_processing(), "The text goes on appearing.")
	var button := _add(Button.new()) as Button
	var hold := NucleusUIHoldToConfirm.new()
	hold.target = button
	_home.add_child(hold)
	button.button_down.emit()
	hold.reparent(_away)
	expect_false(hold.is_processing(), "Moving lets go of the button.")
	button.button_down.emit()
	expect_true(hold.is_processing(), "And it can be held again.")
	_close()


func _test_load_queue() -> void:
	_open()
	var queue := _add(NucleusResourceLoadQueue.new()) as NucleusResourceLoadQueue
	queue.state = NucleusResourceLoadQueue.State.RUNNING
	queue.set_process(true)
	queue.reparent(_away)
	expect_true(queue.is_processing(), "A batch goes on loading.")
	queue.state = NucleusResourceLoadQueue.State.IDLE
	_close()


func _test_monitors() -> void:
	_open()
	var sampler := NucleusPerformanceSampler.new()
	sampler.publish_summary_monitors = true
	sampler.start_enabled = false
	_home.add_child(sampler)
	sampler.register_probe(&"moved", func() -> int: return 1, true)
	sampler.reparent(_away)
	expect_true(Performance.has_custom_monitor(&"Nucleus/FrameP95"), "The debugger keeps it.")
	expect_true(Performance.has_custom_monitor(&"NucleusGame/moved"), "And the game's probes.")
	_close()
	expect_false(Performance.has_custom_monitor(&"NucleusGame/moved"), "Until it is gone.")


func _test_commands() -> void:
	_open()
	var registry := _add(NucleusDevelopmentCommandRegistry.new()) as NucleusDevelopmentCommandRegistry
	var sampler := _add(NucleusPerformanceSampler.new())
	for file: String in ["default", "performance", "scene_flow", "scene_object", "validation"]:
		var folder: String = "development_tools/adapters" if file != "performance" else "integrations"
		var script := load(
			"res://addons/nucleus/modules/%s/%s_commands.gd" % [folder, file]) as Script
		var commands := script.new() as Node
		commands.set("registry_path", registry.get_path())
		if file == "performance":
			commands.set("sampler_path", sampler.get_path())
		_home.add_child(commands)
		var count: int = registry.get_commands().size()
		expect_true(count > 0, "%s registers its commands." % file)
		for destination: Node in [_away, _home]:
			commands.reparent(destination)
			expect_equal(registry.get_commands().size(), count, "%s keeps them." % file)
		commands.free()
		expect_equal(registry.get_commands().size(), 0, "%s takes them away." % file)
	_close()


func _test_adaptive_bindings() -> void:
	_open()
	var controller := NucleusAdaptivePerformanceController.new()
	controller.profile = NucleusAdaptivePerformanceProfile.new()
	_home.add_child(controller)
	var stage := Node.new()
	_home.add_child(stage)
	var binding := NucleusAdaptiveWorldWorkloadBinding.new()
	binding.controller = controller
	stage.add_child(binding)
	var queue := NucleusMaterializationQueue.new()
	stage.add_child(queue)
	binding.background_queue = queue
	expect_equal(binding.enable_binding(), OK, "The binding starts.")
	stage.reparent(_away)
	expect_true(binding.is_binding_enabled(), "And is on after moving with its targets.")
	binding.disable_binding()
	stage.reparent(_home)
	expect_false(binding.is_binding_enabled(), "Turned off, it stays off.")
	expect_equal(binding.enable_binding(), OK, "It starts again.")
	_home.remove_child(stage)
	binding.disable_binding()
	_home.add_child(stage)
	expect_false(binding.is_binding_enabled(), "Turned off outside, it stays off.")
	var quality := NucleusAdaptiveQualityBinding.new()
	quality.controller = controller
	quality.display_applier = _tree.root.get_node(
		"NucleusSettings/DisplaySettingsApplier") as NucleusDisplaySettingsApplier
	_home.add_child(quality)
	expect_equal(quality.enable_binding(), OK, "The quality binding starts.")
	quality.reparent(_away)
	expect_true(quality.is_binding_enabled(), "And is on after moving.")
	_away.remove_child(quality)
	quality.disable_binding()
	_away.add_child(quality)
	expect_false(quality.is_binding_enabled(), "Turned off outside, it stays off too.")
	_close()


func _test_platform() -> void:
	_open()
	var service := NucleusPlatformService.new()
	service.initialize_on_ready = true
	_home.add_child(service)
	expect_true(service.provider.is_initialized(), "The provider starts.")
	service.reparent(_away)
	expect_true(service.provider.is_initialized(), "And again after moving.")
	_close()


func _test_save_participant() -> void:
	_open()
	var session := _add(NucleusSaveSession.new()) as NucleusSaveSession
	var world := NucleusWorldStateService.new()
	world.save_session = session
	_home.add_child(world)
	var saved: Dictionary = session.get("_participants")
	expect_true(saved.has(world.save_participant_id), "The world is saved.")
	world.reparent(_away)
	expect_true(saved.has(world.save_participant_id), "And after moving.")
	_close()
