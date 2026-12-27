class_name Player
extends CharacterBody2D
## The body the player drives. It turns input into intents (move, aim, fire); the arena decides
## what a shot does and who gets hurt.

const RADIUS: float = 15.0
const MUZZLE: float = 22.0

@export var motion: NucleusMotionInput
@export var motor: NucleusCharacterMotor2D
@export var hearts: NucleusValuePool
@export var receiver: NucleusDamageReceiver
@export var fire_cooldown: NucleusCooldown

var aim := Vector2.RIGHT


## Looking aims; otherwise the shot goes where the player walks.
func update_aim() -> void:
	var look: Vector2 = motion.get_look_vector()
	if look.is_zero_approx():
		look = motion.get_move_vector()
	if not look.is_zero_approx():
		aim = look.normalized()


## Pushing the aim fires too, so one stick or one hand on the arrows is enough.
func wants_to_fire() -> bool:
	return (
		motion.is_action_pressed(NucleusInputActions.PRIMARY_ACTION)
		or not motion.get_look_vector().is_zero_approx()
	)


func muzzle() -> Vector2:
	return global_position + aim * MUZZLE


func hearts_left() -> int:
	return roundi(hearts.value)


func stop() -> void:
	motion.enabled = false
