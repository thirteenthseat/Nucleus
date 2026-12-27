class_name Enemy
extends CharacterBody2D
## One enemy, shaped by its definition. It arrives after a warning: until then it neither moves,
## hurts nor can be hurt.

## Time the mark is seen on the floor before the enemy appears.
const WARNING_SECONDS: float = 0.9

@export var motor: NucleusCharacterMotor2D
@export var chase: ChaseSource
@export var crowd: NucleusCrowdMotionSource2D
@export var health: NucleusValuePool
@export var receiver: NucleusDamageReceiver
@export var combatant: NucleusEncounterCombatant
@export var arrival: NucleusCooldown
@export var shape: CollisionShape2D

var definition: EnemyDefinition


## Call it before adding the enemy to the tree.
func setup(kind: EnemyDefinition, serial: int, target: Node2D) -> void:
	definition = kind
	name = "%s_%d" % [kind.id, serial]
	combatant.instance_id = StringName(name)
	combatant.participant_id = kind.id
	health.maximum_value = kind.health
	health.initial_value = kind.health
	motor.speed = kind.speed
	motor.enabled = false
	chase.target = target
	crowd.actor_id = serial
	crowd.separation_radius = kind.radius * 2.5
	var circle := CircleShape2D.new()
	circle.radius = kind.radius
	shape.shape = circle
	arrival.became_ready.connect(func() -> void: motor.enabled = true)


## Starts the wait: `delay` seconds unseen, then the warning.
func arrive_after(delay: float) -> void:
	arrival.start(delay + WARNING_SECONDS)


func has_arrived() -> bool:
	return arrival.is_ready()


## 0 while unseen, then grows to 1 as the warning ends.
func warning_progress() -> float:
	return clampf(1.0 - arrival.get_time_left() / WARNING_SECONDS, 0.0, 1.0)


func touches(point: Vector2, radius: float) -> bool:
	return has_arrived() and global_position.distance_to(point) <= definition.radius + radius


func hit_payload() -> NucleusHitPayload:
	return NucleusHitPayload.new(definition.damage, self)


func stop() -> void:
	motor.enabled = false
