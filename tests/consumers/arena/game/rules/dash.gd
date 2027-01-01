class_name Dash
extends NucleusActionEffect
## A push where the player is going.

const PUSH: float = 900.0

var motor: NucleusCharacterMotor2D


func apply(_context: Dictionary) -> Error:
	return motor.request_velocity_impulse(motor.body.velocity.normalized() * PUSH)
