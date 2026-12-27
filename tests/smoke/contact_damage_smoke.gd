extends Node
## Real overlaps in 2D and 3D: a blow hurts once, and a hazard hurts for as long as it touches.

const STEPS_A_SECOND: int = 60

var _checks: int = 0
var _failures: int = 0


class Mover2D extends NucleusHurtbox2D:
	var steps: int = 0

	func _physics_process(_delta: float) -> void:
		steps += 1


func _ready() -> void:
	Engine.physics_ticks_per_second = STEPS_A_SECOND
	_run.call_deferred()


func _run() -> void:
	for flat: bool in [true, false]:
		var where: String = "2D" if flat else "3D"
		await _test_blow(flat, where)
		await _test_hazard(flat, where)
		await _test_invulnerability(flat, where)
		await _test_removal(flat, where)
	await _test_subclass()
	print("Nucleus contact damage smoke: %s (%d checks)." % [
		"PASS" if _failures == 0 else "FAIL", _checks,
	])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_blow(flat: bool, where: String) -> void:
	var body: Dictionary = _body(flat)
	var blow: Node = _hitbox(flat, 0.0)
	await _steps(40)
	_expect(_lost(body), 1.0, where + ": a blow hurts once, however long it stays")
	blow.free()
	body["root"].free()


func _test_hazard(flat: bool, where: String) -> void:
	var body: Dictionary = _body(flat)
	var hazard: Node = _hitbox(flat, 0.25)
	await _steps(10)
	_expect(_lost(body), 1.0, where + ": a hazard hurts on entering")
	await _steps(30)
	_expect(_lost(body), 3.0, where + ": and again every 0.25 s")
	hazard.call("set_enabled", false)
	await _steps(30)
	_expect(_lost(body), 3.0, where + ": not while it is off")
	hazard.call("set_enabled", true)
	await _steps(5)
	_expect(_lost(body), 4.0, where + ": turning it on is a new contact")
	hazard.set("position", _far(flat))
	await _steps(30)
	_expect(_lost(body), 4.0, where + ": nor after leaving")
	hazard.set("position", _here(flat))
	await _steps(5)
	_expect(_lost(body), 5.0, where + ": coming back is a new contact")
	body["hurtbox"].call("set_enabled", false)
	await _steps(30)
	_expect(_lost(body), 5.0, where + ": a hurtbox that is off feels nothing")
	hazard.free()
	body["root"].free()


func _test_invulnerability(flat: bool, where: String) -> void:
	var body: Dictionary = _body(flat)
	var receiver := body["receiver"] as NucleusDamageReceiver
	receiver.set_invulnerable(true)
	var hazard: Node = _hitbox(flat, 0.25)
	await _steps(5)
	_expect(_lost(body), 0.0, where + ": the receiver still rejects hits")
	receiver.set_invulnerable(false)
	await _steps(20)
	_expect(_lost(body), 1.0, where + ": and takes them when it stops, without a new contact")
	hazard.free()
	body["root"].free()


## Dying of a hit often frees the hazard or the body inside the signal.
func _test_removal(flat: bool, where: String) -> void:
	var body: Dictionary = _body(flat)
	var first: Node = _hitbox(flat, 0.1)
	var second: Node = _hitbox(flat, 0.1)
	await _steps(5)
	_expect(_lost(body), 2.0, where + ": two hazards hurt apart")
	(body["receiver"] as NucleusDamageReceiver).hit_received.connect(
		func(_payload: NucleusHitPayload, _damage: float) -> void:
			first.queue_free()
			second.queue_free(), CONNECT_ONE_SHOT)
	await _steps(30)
	_expect(_lost(body), 4.0, where + ": freed hazards stop")
	body["root"].free()


## A game may already process its own hurtbox.
func _test_subclass() -> void:
	var body: Dictionary = _body(true, Mover2D.new())
	var hazard: Node = _hitbox(true, 0.25)
	await _steps(25)
	_expect(_lost(body), 2.0, "A subclass with its own physics step still repeats")
	_checks += 1
	if (body["hurtbox"] as Mover2D).steps < 20:
		_failures += 1
		push_error("The physics step of a subclass keeps running")
	hazard.free()
	body["root"].free()


func _body(flat: bool, hurtbox: Node = null) -> Dictionary:
	var root: Node = Node2D.new() if flat else Node3D.new()
	var pool := NucleusValuePool.new()
	var receiver := NucleusDamageReceiver.new()
	receiver.target_pool = pool
	if hurtbox == null:
		hurtbox = NucleusHurtbox2D.new() if flat else NucleusHurtbox3D.new()
	hurtbox.set("receiver", receiver)
	hurtbox.set("collision_mask", 1)
	hurtbox.add_child(_shape(flat))
	for child: Node in [pool, receiver, hurtbox]:
		root.add_child(child)
	add_child(root)
	return {"root": root, "pool": pool, "receiver": receiver, "hurtbox": hurtbox,
		"full": pool.value}


func _hitbox(flat: bool, seconds: float) -> Node:
	var hitbox: Node = NucleusHitbox2D.new() if flat else NucleusHitbox3D.new()
	hitbox.set("repeat_seconds", seconds)
	hitbox.add_child(_shape(flat))
	add_child(hitbox)
	return hitbox


func _shape(flat: bool) -> Node:
	if flat:
		var circle := CollisionShape2D.new()
		circle.shape = CircleShape2D.new()
		return circle
	var ball := CollisionShape3D.new()
	ball.shape = SphereShape3D.new()
	return ball


func _far(flat: bool) -> Variant:
	return Vector2(900.0, 0.0) if flat else Vector3(900.0, 0.0, 0.0)


func _here(flat: bool) -> Variant:
	return Vector2.ZERO if flat else Vector3.ZERO


func _lost(body: Dictionary) -> float:
	return float(body["full"]) - (body["pool"] as NucleusValuePool).value


func _steps(count: int) -> void:
	for step: int in count:
		await get_tree().physics_frame


func _expect(found: float, wanted: float, what: String) -> void:
	_checks += 1
	if not is_equal_approx(found, wanted):
		_failures += 1
		push_error("%s: expected %s, found %s" % [what, wanted, found])
