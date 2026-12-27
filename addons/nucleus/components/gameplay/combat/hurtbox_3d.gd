class_name NucleusHurtbox3D
extends Area3D
## 3D Area that converts overlapping Nucleus hitboxes into runtime hit payloads.
##
## Hits once on entering, and again while they touch if the hitbox has `repeat_seconds`.

signal hit_detected(
	payload: NucleusHitPayload,
	hitbox: NucleusHitbox3D,
)

@export var receiver: NucleusDamageReceiver
@export var enabled: bool = true

## Seconds since the last hit of each repeating contact, by instance id: a hit may free the hitbox.
var _repeating_contacts: Dictionary[int, float] = {}


func _init() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0


func _ready() -> void:
	if receiver == null:
		receiver = _find_receiver()

	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	set_enabled(enabled)


# The internal step leaves _physics_process free for the scripts that extend this one.
func _notification(what: int) -> void:
	if what == NOTIFICATION_INTERNAL_PHYSICS_PROCESS:
		_repeat_hits(get_physics_process_delta_time())


func set_enabled(active: bool) -> void:
	enabled = active
	set_deferred("monitoring", active)


func _find_receiver() -> NucleusDamageReceiver:
	var parent: Node = get_parent()

	if parent == null:
		return null

	for node: Node in NucleusNodeUtils.descendants(parent):
		if node is NucleusDamageReceiver:
			return node as NucleusDamageReceiver

	return null


func _on_area_entered(area: Area3D) -> void:
	if not enabled or not (area is NucleusHitbox3D):
		return

	var hitbox := area as NucleusHitbox3D
	if hitbox.repeat_seconds > 0.0:
		_repeating_contacts[hitbox.get_instance_id()] = 0.0
		set_physics_process_internal(true)
	_deliver_hit(hitbox)


func _on_area_exited(area: Area3D) -> void:
	_repeating_contacts.erase(area.get_instance_id())
	if _repeating_contacts.is_empty():
		set_physics_process_internal(false)


## At most one hit of each contact in a step, so a slow frame never lands several at once.
func _repeat_hits(delta: float) -> void:
	for id: int in _repeating_contacts.keys():
		var hitbox := instance_from_id(id) as NucleusHitbox3D
		# A previous hit may have ended this contact or turned either side off.
		if hitbox == null or not _repeating_contacts.has(id) or not enabled or not hitbox.enabled:
			continue
		_repeating_contacts[id] += delta
		if hitbox.repeat_seconds > 0.0 and _repeating_contacts[id] >= hitbox.repeat_seconds:
			_repeating_contacts[id] = fmod(_repeating_contacts[id], hitbox.repeat_seconds)
			_deliver_hit(hitbox)


func _deliver_hit(hitbox: NucleusHitbox3D) -> void:
	var payload: NucleusHitPayload = hitbox.create_payload()

	hit_detected.emit(payload, hitbox)

	if receiver:
		receiver.receive_hit(payload)
