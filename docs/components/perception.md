# Perception: enemies that notice, hear and search

`NucleusPerception` says what an enemy knows and where it believes the player is. It works in 2D
and 3D. Moving, attacking, sounds and warning the others belong to the game.

| State | It knows | A game usually |
| --- | --- | --- |
| `UNAWARE` | Nothing | Patrols |
| `SUSPICIOUS` | Something was seen or heard, and where | Stops, looks, goes there |
| `ALERT` | It is sure | Chases |
| `SEARCHING` | It lost track, and remembers the place | Looks around there |

## A guard that sees

```text
Guard (CharacterBody2D)
├── NucleusTargetingAgent          whatever it selects is seen
│   ├── NucleusTargetAngleFilter2D
│   ├── NucleusTargetDistanceFilter2D
│   └── NucleusTargetLineOfSightFilter2D
├── NucleusTargetAreaSensor2D      with its CollisionShape2D; assign `agent`
└── NucleusPerception              assign `targeting_agent`
```

The player needs a `NucleusTargetable`. In 3D the same nodes end in `3D`, except the agent,
the targetable and the perception, which serve both.

```gdscript
func _ready() -> void:
	perception.state_changed.connect(_on_state_changed)


func _on_state_changed(current: NucleusAwareness.State, _previous: NucleusAwareness.State) -> void:
	match current:
		NucleusAwareness.State.UNAWARE:
			patrol()
		NucleusAwareness.State.ALERT:
			chase()
		_:
			go_to(perception.get_last_known_position_2d())
```

While it chases, read the last known position on each step: it follows the player only while seen.
The signal comes when the state changes. For a second noise in the same state, use `noise_heard`.

Lower `visibility` of the `NucleusTargetable` when the player crouches or hides in the dark.

## Noises

```gdscript
# Under the player. The radius is how far it is heard in the open.
noise_emitter.make_noise(3.0 if crouching else 9.0, [&"step"])
```

A noise is worth more the closer it is. A far one makes an enemy look; several in a row give the player
away. While it searches, a noise draws it and starts the search again, so a thrown stone distracts.
An enemy without a `targeting_agent` is blind and lives by its ears.

Set `wall_mask` in the profile so that walls muffle. Then keep the origin of the noise off the floor.
`ignored_noise_tags` stops enemies from being startled by each other.

## Numbers

`NucleusPerceptionProfile` is a resource that several enemies share. By default it takes 0.7 s to be
sure, 2.2 s to lose track, 4 s to drop a suspicion and 15 s to end a search. With `sight_distance`, it
takes longer to notice what is far.

## Good to know

- The alert belongs to the enemy, not to each player: once alert, it notices a second one at once.
- The seconds of a suspicion or a search start again while the enemy gets closer to the place, so it
  does not forget on the way. A detour that takes it away does count: give more seconds in a maze.
- Call `give_up()` if it has already looked there.
- It sees one point of the target, `target_point`. An arm around a corner is not seen.
- `alert_to_2d()` and `alert_to_3d()` make it sure of a place: for a companion that shouts.
- It forgets on leaving the tree and when `enabled` is off. Call `reset()` when a pool reuses it.
- It is not saved with the game.
- With utility AI, `NucleusAIPerceptionContextProvider` gives the state to the brain.

Rules: `tests/headless/perception_test.gd`. Real physics: `tests/smoke/perception_smoke.tscn`. They do
not prove that an enemy is fair or frightening: that needs players.
