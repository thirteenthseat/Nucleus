extends "res://tests/headless/test_case.gd"
## Two independent consumers of the trail: a pooled projectile and a weapon that swings.

const REDUCED := NucleusSettingIds.ACCESSIBILITY_REDUCED_MOTION


func run() -> Dictionary:
	var kept: Variant = NucleusSettings.get_value(REDUCED)
	NucleusSettings.set_value(REDUCED, false, false)
	_test_weapon()
	_test_projectile()
	_test_reduced_motion()
	NucleusSettings.set_value(REDUCED, kept, false)
	return finish()


func _test_weapon() -> void:
	var binding: NucleusTrailBinding3D = _trail(false)
	expect_false(binding.trail.emitting, "A weapon at rest leaves no trail.")
	binding.begin()
	expect_true(binding.trail.emitting, "The swing starts it.")
	binding.end()
	expect_false(binding.trail.emitting, "And ends it.")
	free_test_node(binding.trail)


func _test_projectile() -> void:
	var body := Node3D.new()
	var poolable := NucleusPoolable.new()
	poolable.name = "Poolable"
	body.add_child(poolable)
	poolable.owner = body
	var trail := Trail3D.new()
	trail.name = "Trail"
	body.add_child(trail)
	trail.owner = body
	var binding := NucleusTrailBinding3D.new()
	binding.trail = trail
	binding.poolable = poolable
	trail.add_child(binding)
	attach_test_node(body)
	expect_false(trail.emitting, "A projectile in the pool waits.")
	for use: int in 2:
		poolable.acquired.emit({})
		expect_true(trail.emitting, "Every use starts it.")
		poolable.released.emit()
		expect_false(trail.emitting, "Every release stops it.")
	free_test_node(body)


func _test_reduced_motion() -> void:
	var binding: NucleusTrailBinding3D = _trail(true)
	expect_float(binding.trail.lifetime, 0.8, "The authored length by default.")
	NucleusSettings.set_value(REDUCED, true, false)
	expect_float(binding.trail.lifetime, 0.2, "Reduced motion shortens it at once.")
	binding.begin()
	expect_float(binding.trail.lifetime, 0.2, "Starting again does not shorten it twice.")
	NucleusSettings.set_value(REDUCED, false, false)
	expect_float(binding.trail.lifetime, 0.8, "And it recovers.")
	binding.reduced_motion_scale = 0.0
	NucleusSettings.set_value(REDUCED, true, false)
	expect_false(binding.trail.emitting, "A game can choose to draw none.")
	NucleusSettings.set_value(REDUCED, false, false)
	free_test_node(binding.trail)


func _trail(emitting: bool) -> NucleusTrailBinding3D:
	var trail := Trail3D.new()
	trail.lifetime = 0.8
	var binding := NucleusTrailBinding3D.new()
	binding.starts_emitting = emitting
	trail.add_child(binding)
	attach_test_node(trail)
	return binding
