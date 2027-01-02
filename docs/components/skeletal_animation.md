# Skeletal animation: shared clips, feet, hands and head

Target engine: Godot 4.8.x. Folder: `addons/nucleus/components/gameplay/animation`.

For bipeds with a `Skeleton3D`. States, blending and events are in
[animation integration](animation_integration.md).

| Need | Use |
| --- | --- |
| Play clips made for another humanoid | `NucleusAnimationLibrarySetup3D` |
| The same from code, or to ask why two bodies do not fit | `NucleusAnimationRetargeter3D` |
| A `BoneMap` without filling it by hand | `NucleusHumanoidBoneMap3D.suggest(skeleton)` |
| Feet on slopes, steps and lifts, without sliding | `NucleusFootPlacement3D` |
| A hand on a handle, a ledge or the front of a weapon | `NucleusHandReach3D` |
| Head that follows someone or something | `NucleusHeadLook3D` |
| One bone that points: a turret, an eye, a tail | Godot: `LookAtModifier3D` |
| Forearm that shares the turn of the wrist | `NucleusForearmTwist3D` |
| Hair, tails and cloth that lag behind | `NucleusSpringBones3D` |
| Jumps between clips that do not match | `NucleusPoseSmoother3D` |
| Carry a thing in a hand | Godot: `BoneAttachment3D` |

The legs and arms are solved by the native `TwoBoneIK3D`. Nucleus decides where they go and when.

## Shared clips

```text
Character
├── Model/…/Skeleton3D
├── AnimationPlayer            of the game, not the one inside the imported scene
└── AnimationLibrarySetup3D    source_scene, skeleton, animation_player, library_name, output_path
```

1. Press **Check**, or call `check()`: what does not fit, and then what is lost. It changes nothing.
2. Press **Bake**. With `output_path` it saves a library that every character with that skeleton can
   load. `bake()` does the same while loading; the cost is about 20 ms for each clip.
3. Play `"shared/Walk_Loop"`, or use those names in the `AnimationTree`.

- Names, number of bones, units, axes, size and T or A pose may differ. Hands follow fingers when both
  have them; a bone without a pair stays at rest and is listed in `get_notes()`.
- If a name is not recognized, fill only that bone in `source_map` or `skeleton_map`.
- Only bones are copied. Method, audio and value tracks belong to the scene they were made in.
- It never replaces a library that it did not bake.
- It does not repair a bad clip or bad skin weights, and a body with other proportions may cross its
  hands: fix contacts with `NucleusHandReach3D`.
- If both models can be imported with the same `BoneMap` and rest fixer, the native import does it
  too. This is for models that are already imported, or that are loaded while playing.

### Speed of the stride

Most sliding comes from a clip that plays at another speed than the body. Each baked clip says its own:

```gdscript
var walk := player.get_animation(&"shared/Walk_Loop")
var stride: float = walk.get_meta(NucleusAnimationRetargeter3D.GROUND_SPEED)  # m/s, 0 standing
```

Use it as the point of the clip in the blend space, as `reference_speed` of a directional profile, or
divide the real speed by it to get the speed of the clip. For a clip of its own, call
`setup(skeleton, skeleton)` and `measure_ground_speed(animation)`.

## Feet

`NucleusFootPlacement3D` goes directly below the `Skeleton3D`, before other IK. Assign `body`; without a
`CharacterBody3D`, set `grounded` from the game.

- The floor of the model is the origin of its skeleton, and that of the body is where it stands.
- Feet up to `step_height` above or below the body look for ground in `ground_mask`. Steeper than
  `maximum_slope` is not ground. The hips go down only what the lower leg needs.
- **Stairs**: the body climbs a hidden ramp in one layer and the feet see the real steps in another.
- A foot that touches the floor holds it until the clip lifts it, and goes with a moving platform. If
  the body is more than `maximum_hold` away it lets go: then match the speed of the stride.
- `foot_planted(side, at)` is for steps, dust and prints, not for rules of the game.
- Call `reset()` after a teleport; a jump of more than 2 m does it alone.
- It is off in the air, and `active = false` switches off its IK too, so it can go in
  `full_only_modifiers` of `NucleusAnimationQualityController3D`. It costs four rays and about
  0.12 ms for each body in a debug build: nothing for a few, too much for a hundred. Let
  `NucleusAnimationAutoQuality3D` switch it off for the far ones.
- Only the look changes. Never move the collision or decide a hit with a solved foot.

## Hands

`NucleusHandReach3D` goes directly below the `Skeleton3D`, one for each hand, after the feet.

```gdscript
left_hand.reach(rifle.get_node(^"ForeGrip"))   # a Marker3D
left_hand.release()
```

The marker is the palm, the same for every rig: origin in the middle of the palm, **-Z along the
fingers, +Y out of the back of the hand**.

- **Two-handed weapon**: hang it from a `BoneAttachment3D` of the right hand, with a marker inside for
  the left one. The hand reads the bone, so it does not go one frame behind the weapon.
- **Equip**: the game decides what is equipped and when it changes of parent, usually in an event of
  the clip; `reach()` and `release()` only move the arm. From one target to another it goes straight.
- `get_missing_reach()` says how many metres the arm is short, to lean, step or refuse.
- `reached` and `released` are for the look. If the target is freed, the hand comes back.
- It does not close the fingers: play a clip of the hand, filtered to its bones.

## Head

`NucleusHeadLook3D` goes directly below the `Skeleton3D`, before the hands.

```gdscript
head_look.watch(player, Vector3.UP * 1.6)   # a body whose origin is at its feet
head_look.stop()
```

- The turn is added to the clip, and shared by head, neck and a bit of the chest. With a weapon or
  something in the hands, set `chest_share` to 0.
- To the side, up and down it stops at the limits of the neck. Past `give_up_angle` the head goes
  back to the clip, and comes out on the other side if the target goes round.
- It speeds up and slows down little by little, also when the target jumps, changes or is freed.
- `get_missing_turn()` says how much the body has to turn to see the target, positive to the left.
  Turning it is up to the game.
- What deserves a look is up to the game too: the target of `NucleusPerception`, whoever speaks, a
  noise. `maximum_distance` drops what is far away.
- It does not move the eyes or the eyelids.
- It can go in `full_only_modifiers` of `NucleusAnimationQualityController3D`. It costs about
  0.003 ms for each body in a debug build. Call `reset()` in a cut of camera.

## Jumps between clips

`NucleusPoseSmoother3D` goes first below the `Skeleton3D`. Assign `mixer`: the `AnimationTree`, or the
`AnimationPlayer` if there is no tree.

- When a clip starts without blending, or a blend is cut short, the difference with the old pose
  fades in `fade_time`. The new clip starts on its frame and at its speed, so hits are not late.
- It does not replace the blends of the graph, and does nothing while they work.
- Without a new clip only a huge jump is hidden: a fast blow changes 40 degrees in a frame, and the
  seam of a badly looped clip is not told from it. Fix that clip.
- Call `reset()` in cuts and respawns, or the old pose fades there.
- The native `LimitAngularVelocityModifier3D` is another thing: it slows everything down, also blows.

## Forearms

`NucleusForearmTwist3D` goes after the hands, one for both arms. It uses the twist bones of the model,
in the chain or hanging from the forearm, and without them it turns half of the forearm. The hands
do not move. The native `BoneTwistDisperser3D` only knows those in the chain.

## Hair, tails and cloth

`NucleusSpringBones3D` goes last. It needs a model with bones for what hangs: it does not bend a mesh
without them, and it is not a cloth simulation.

- It looks for the bones by name (`name_parts`). Name the first ones in `roots` if it does not find
  them; `find_chains()` says what it has found.
- Use one node for each kind of thing, with its own `stiffness`, `drag` and `gravity`. Call
  `rebuild()` after changing them while playing; `wind` changes at once.
- The same values work for models in metres and in centimetres, which the native node alone mixes
  up when the skeleton is scaled.
- It makes capsules for the head, the torso and the thighs, never so thick that they push what hangs
  at rest. `avoid_body` removes them; `get_springs()` is the native node, to add others.
- A teleport of more than 2 m does not whip it. `moves_with` is for vehicles and lifts.
- The native node works frame by frame: at 30 and at 144 frames it does not swing exactly the same.

These three can go in `full_only_modifiers` of `NucleusAnimationQualityController3D`. In a debug build
each one costs about 0.005 ms for each body, and springs 0.01 ms with a chain of five bones.

## Order below the skeleton

```text
Skeleton3D
├── PoseSmoother3D
├── HeadLook3D, aim
├── FootPlacement3D    (its FootIK is created next to it)
├── HandReach3D        (its HandIKLeft is created next to it)
├── ForearmTwist3D
├── SpringBones3D      (its Springs is created next to it)
└── BoneAttachment3D
```

To read the final pose use `Skeleton3D.skeleton_updated`: outside it, Godot gives the pose of the clip.

## Not here

Faces and blend shapes, crowds in textures, four-legged bodies, motion matching, generated clips, which
weapon is equipped, and climbing rules.

## Proof

`tests/headless/skeletal_animation_test.gd`, `tests/smoke/skeletal_animation_smoke.tscn`,
`tests/smoke/head_look_smoke.tscn` and `tests/smoke/natural_finish_smoke.tscn` use made-up skeletons. Look at the real model on a slope, on stairs and turning in place: numbers do not say
whether it looks right.
