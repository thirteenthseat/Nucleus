# Gameplay examples

Minimal compositions. Each script compiles as it is; names, scenes and numbers belong to the game.
Pieces without an assigned property look for it in their parent or siblings. The warnings of the scene
dock say what is missing.

## Move in 2D

```text
Player (CharacterBody2D)
├── CollisionShape2D
├── NucleusMotionInput           reads move_left, move_right, move_forward, move_back
└── NucleusPlatformerMotor2D     jump_action = "jump"; or NucleusTopDownMotor2D seen from above
```

The motor owns `velocity` and calls `move_and_slide()`: the player script must not. It already has
coyote time, jump buffer and variable height.

```gdscript
extends CharacterBody2D

@export var motor: NucleusPlatformerMotor2D


func _ready() -> void:
	motor.landed.connect(func() -> void: print("dust"))


func slow_down(active: bool) -> void:
	motor.set_speed_multiplier(0.5 if active else 1.0)
```

For enemies, `NucleusCharacterMotor2D` with a `NucleusNavigationMotionSource2D` instead of input.

## Move in 3D

```text
Player (CharacterBody3D)
├── CollisionShape3D
├── Visual (Node3D)              the model
├── NucleusMotionInput
├── NucleusCharacterMotor3D      orientation_source = the camera rig; jump_action = "jump"
└── NucleusMovementFacing3D      target = Visual; motor = the motor
CameraRig (NucleusThirdPersonCameraRig3D)   target = Player; motion_input = that of the player
├── NucleusLookRig3D             motion_input = that of the player; turns the rig
└── SpringArm3D
    └── Camera3D
```

First person: `NucleusLookRig3D` turns the view and `NucleusMouseCapture` holds the mouse. The motor
owns `velocity` here too.

```gdscript
extends CharacterBody3D

@export var motor: NucleusCharacterMotor3D


func set_sprinting(active: bool) -> void:
	motor.set_speed_multiplier(1.6 if active else 1.0)
```

## Camera that follows and shakes

```text
Camera2D
├── NucleusCameraFollow2D        target = the player
└── NucleusCameraFeedback2D      target = the Camera2D
```

```gdscript
extends Node

@export var feedback: NucleusCameraFeedback2D
@export var hit: NucleusCameraImpulseProfile2D


func on_hurt(damage: float) -> void:
	feedback.play_impulse(hit, clampf(damage / 20.0, 0.3, 1.5))
```

It already respects reduced motion. In 3D, `NucleusCameraFeedback3D` on a pivot above the camera.

## Health and damage

```text
Player (CharacterBody2D)
├── Health (NucleusValuePool)        maximum_value = 100
├── NucleusDamageReceiver            target_pool = Health; invulnerability_after_hit = 0.6
└── NucleusHurtbox2D                 receiver = the receiver; its mask sees the hitboxes
    └── CollisionShape2D
Spikes (Node2D)
└── NucleusHitbox2D                  amount = 10; repeat_seconds = 0.5 hurts while touching
    └── CollisionShape2D
```

```gdscript
extends Node

@export var health: NucleusValuePool
@export var receiver: NucleusDamageReceiver


func _ready() -> void:
	health.depleted.connect(_die)
	receiver.hit_received.connect(_on_hit)


func _on_hit(payload: NucleusHitPayload, applied_damage: float) -> void:
	print(applied_damage, payload.has_tag(&"fire"))


func _die() -> void:
	get_parent().queue_free()
```

Heal with `health.increase()`. Automatic recovery: `NucleusRegenerator` under the pool. The same pool
serves stamina or mana. In 3D the areas end in `3D`.

## Interact

```text
Player
└── NucleusInteractor
    ├── NucleusInteractionInput      action = "interact"
    └── NucleusInteractionArea2D     its mask sees the area of the door
        └── CollisionShape2D
Door (Node2D)
├── NucleusInteractable              fallback_prompt = "Open"
└── Area2D
    └── CollisionShape2D
```

```gdscript
extends Node2D

@export var interactable: NucleusInteractable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	interactable.focused.connect(func(_who: NucleusInteractor) -> void: print("show the prompt"))


func _on_interacted(_who: NucleusInteractor, _context: Dictionary) -> void:
	interactable.set_enabled(false)
	print("open")
```

## Choose a target

```text
Turret (Node2D)
├── NucleusTargetingAgent
│   ├── NucleusTargetDistanceFilter2D
│   ├── NucleusTargetLineOfSightFilter2D
│   └── NucleusTargetDistanceScorer2D    prefers the nearest
└── NucleusTargetAreaSensor2D            agent = the agent
    └── CollisionShape2D
```

What can be chosen has a `NucleusTargetable`.

```gdscript
extends Node2D

@export var agent: NucleusTargetingAgent


func _physics_process(_delta: float) -> void:
	if agent.current != null:
		look_at(agent.current.get_position_2d())
```

## Enemies that notice, hear and search

The agent of the example above, with `NucleusTargetAngleFilter2D`, is the sight. Add
`NucleusPerception` with `targeting_agent`, and `NucleusNoiseEmitter` under the player.

```gdscript
extends CharacterBody2D

@export var perception: NucleusPerception


func _physics_process(_delta: float) -> void:
	match perception.get_state():
		NucleusAwareness.State.UNAWARE:
			print("patrol")
		NucleusAwareness.State.ALERT:
			print("chase ", perception.get_last_known_position_2d())
		_:
			print("look around ", perception.get_last_known_position_2d())
```

A step is `noise_emitter.make_noise(9.0)`. Without a targeting agent, the enemy is blind and only hears.

## Reuse objects

For what appears and disappears all the time. Rare objects can simply be instantiated.

```text
Gun (Node2D)
├── NucleusObjectPool        packed_scene = the bullet; prewarm_count = 30
└── NucleusSpawner2D         pool = the pool; origin = the muzzle
Bullet
├── NucleusPoolable
├── NucleusLifetime          duration = 2
└── NucleusPooledLifetimeBinding
```

```gdscript
extends Node2D

@export var spawner: NucleusSpawner2D
@export var pool: NucleusObjectPool


func shoot() -> void:
	var bullet: Node = spawner.spawn({"speed": 600.0})
	if bullet == null:
		push_warning("The pool is empty")


func on_bullet_hit(bullet: Node) -> void:
	pool.release(bullet)
```

Reset the bullet when its `NucleusPoolable` says that it was acquired. Hundreds of bullets in patterns:
`NucleusBulletField2D`.

## Cooldown

```gdscript
extends Node

## A NucleusCooldown node with its duration.
@export var dash: NucleusCooldown


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"dash") and dash.try_start():
		print("dash")
```

`emit_progress` feeds an icon. A single wait needs only Godot's `Timer`.

## States

Each state is a node with its script under the machine, and `state_id`.

```text
Enemy (CharacterBody2D)
└── NucleusStateMachine      initial_state = Idle; actor = Enemy
    ├── Idle                 state_id = "idle"
    └── Chase                state_id = "chase"
```

```gdscript
extends NucleusState

var _time: float = 0.0


func enter(_previous_state: NucleusState, _context: Dictionary) -> void:
	_time = 0.0


func physics_update(delta: float) -> void:
	_time += delta
	if _time > 2.0:
		request_transition(&"chase", {"reason": "bored"})
```

Two or three states with no life of their own are clearer as an `enum`.
