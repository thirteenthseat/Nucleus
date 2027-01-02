# Animation Integration

Target engine: Godot 4.8.x.

Nucleus uses Godot's native animation stack. It does not replace:

```text
AnimationPlayer / AnimationLibrary
AnimationTree
AnimationNodeStateMachine / BlendSpace
AnimationNodeOneShot / filters
Skeleton3D
BoneMap / SkeletonProfile retargeting
SkeletonModifier3D / native IK
BoneAttachment3D
PhysicalBoneSimulator3D / PhysicalBone3D
root-motion extraction
```

The Nucleus layer removes repetitive setup, transports gameplay state into native
animation parameters, and provides optional presentation-quality budgets.

## Public components

Baseline runtime adapters:

```text
NucleusStateAnimationMapping
NucleusAnimationTreeStateBinding
NucleusAnimationVelocityBinding2D
NucleusAnimationVelocityBinding3D
NucleusAnimationTreeStateEffect
NucleusAnimationTreeOneShotEffect
NucleusAnimationEventRelay
NucleusRagdollController3D
```

3D setup helpers:

```text
NucleusAnimationStarterProfile3D
NucleusAnimationRigInspector3D
NucleusAnimationTreeBuilder3D
NucleusCharacterAnimationSetup3D
```

Advanced opt-in helpers:

```text
NucleusDirectionalAnimationProfile3D
NucleusAnimationOneShotSlot
NucleusAnimationOneShotController
NucleusAnimationEventBinding
NucleusAnimationQualityProfile3D
NucleusAnimationQualityController3D
NucleusAnimationAutoQuality3D
```

## Ownership rule

Keep gameplay collision/movement independent from imported presentation:

```text
Player : CharacterBody3D
├── CollisionShape3D
├── MotionInput
├── Motor
├── gameplay state/actions
├── VisualRoot
│   └── imported rig
├── AnimationTree
├── AnimationVelocity3D
├── optional OneShotController
├── optional AnimationQualityController3D
└── animation events / ragdoll
```

The gameplay body owns authoritative movement. Animation presentation observes it
unless the game explicitly adopts root motion.

## Import and retargeting remain native

For humanoids:

```text
import GLB/glTF/FBX
→ Advanced Import Settings
→ Skeleton3D
→ BoneMap
→ SkeletonProfileHumanoid when appropriate
→ verify mappings/rest pose
→ reimport
```

For models that are already imported, or clips of another skeleton, see
[skeletal animation](skeletal_animation.md).

Keep project-owned setup in a wrapper/inherited scene so reimport does not erase
the AnimationTree, IK, attachments, or Nucleus adapters.

## Starter pipeline

`NucleusCharacterAnimationSetup3D` can:

```text
resolve Skeleton3D / AnimationPlayer
suggest Idle/Walk/Run/Jump/Fall/Land
build a native starter state machine
create/configure AnimationVelocityBinding3D
print a non-destructive rig report
```

The generated starter graph is:

```text
StateMachine
├── Locomotion : BlendSpace1D
│   ├── Idle
│   ├── Walk
│   └── Run
├── Jump     optional
├── Fall     optional
└── Land     optional
```

The helper refuses to overwrite a populated tree unless explicitly allowed.

## Directional locomotion

`NucleusDirectionalAnimationProfile3D` describes one directional gait:

```text
Idle
Forward
Backward
Left
Right
optional four diagonals
reference_speed
```

`NucleusAnimationTreeBuilder3D.upgrade_to_directional_locomotion()` replaces only
the existing `Locomotion` node with `AnimationNodeBlendSpace2D`.

Existing state-machine states and transitions remain intact.

Axes follow the velocity binding convention:

```text
X -1 = left
X +1 = right
Y +1 = forward
Y -1 = backward
```

The associated velocity binding uses `blend_magnitude_reference` so a slow input
stays near the center and full gait speed reaches the outer points. This avoids
the common problem where a normalized direction instantly jumps from idle to a
full locomotion clip.

The 3D velocity binding projects velocity onto the plane perpendicular to
`CharacterBody3D.up_direction` before producing blend values. Speed is the length
of that planar component; vertical speed is the dot product with the up axis.
The orientation source supplies heading only: positive art scale and pitch do
not attenuate gait speed or turn a jump into a locomotion blend. With
`use_local_velocity = false`, heading comes from world axes projected onto that
same movement plane. Blend axes remain X=right, Y=forward.

Compatibility: upright, unit-scale actors keep their existing values. Projects
that compensated for scaled/tilted orientation sources should remove that
compensation and retune their authored reference speed. No serialized fields,
public names or default settings have changed; these are correctness fixes in
the current development version, not a release/version bump.

This directional scaffold represents **one gait**. Games with distinct
walk/run/sprint directional sets should compose multiple native BlendSpaces or
state-machine states instead of forcing every project through one generated
mega-graph.

## OneShot layers

Nucleus deliberately does not auto-author torso masks because filter paths depend
on the imported skeleton and animation tracks.

Author `AnimationNodeOneShot` and its native filters in the Godot editor.

Then use:

```text
NucleusAnimationOneShotSlot
NucleusAnimationOneShotController
```

to remove repeated string paths from gameplay code.

Example slot:

```text
slot_id   = attack
node_name = UpperBodyAttack
```

derives:

```text
parameters/UpperBodyAttack/request
parameters/UpperBodyAttack/active
```

Runtime code can then call:

```gdscript
one_shots.fire(&"attack")
one_shots.abort(&"attack")
one_shots.is_active(&"attack")
```

The same controller works for reload, interact, hit reaction, gesture, tool use,
or any other authored OneShot.

## Animation events

`NucleusAnimationEventRelay` remains the neutral endpoint for method tracks.

`NucleusAnimationEventBinding` removes the repeated event-ID filtering layer:

```text
animation method track
→ relay.emit_event("footstep")
→ EventBinding(event_id = footstep)
→ triggered(payload)
```

Use bindings for local scene wiring.

Do not disable gameplay-authoritative events as a quality optimization. If an
animation event decides damage or another simulation result, its timing belongs
to gameplay correctness.

## Velocity transport

`NucleusAnimationVelocityBinding3D` can write:

```text
speed
blend Vector2
grounded
vertical speed
moving
```

Directional BlendSpace2D adds:

```text
blend_magnitude_reference > 0
```

which maps local planar velocity into a bounded unit disc while preserving speed
magnitude relative to the authored reference speed.

The default value is zero, preserving the previous behavior.

## Animation quality policy

`NucleusAnimationQualityController3D` is optional.

It has three presentation tiers:

```text
FULL
    native authored AnimationTree update mode
    all optional modifiers restored

REDUCED
    optional full-only modifiers disabled
    optional pose throttling at profile rate

MINIMAL
    all registered optional modifiers disabled
    optional pose throttling at lower profile rate
```

`NucleusAnimationQualityProfile3D` defaults to:

```text
Reduced = 30 Hz
Minimal = 15 Hz
```

### Automatic quality

```text
Enemy
├── AnimationTree or AnimationPlayer
├── AnimationQualityController3D   quality_profile, allow_pose_throttling = true,
│                                  full_only_modifiers = [FootPlacement3D, ...]
└── AnimationAutoQuality3D         at the middle of the body; controller, distances, bounds
```

`NucleusAnimationAutoQuality3D` picks the tier by distance and by whether the body is on the screen.
Zoom counts as being closer. Set `keep_full` for the player and for bosses, `cameras` for split
screen, and call `refresh()` after a cut. Any other policy can call `set_quality()` instead.

### Events are not delayed

`allow_pose_throttling` is **false by default**. With it, poses are skipped but events are not:

- keys of method, audio, animation and discrete value tracks play on the frame they would have;
- a clip that does not loop (hit, jump, death) keeps the native rate until it ends;
- an `AnimationNodeOneShot` or transition request, a state machine condition and `play()` start at
  once;
- an animation with root motion, or in manual process mode, is never throttled.

What it cannot see is a state machine that the game travels by hand, or moves with an expression:
call `wake()` **before** the change, or it may start up to one interval late. The Nucleus state
binding and state effect already do. `wake(seconds)` keeps the native rate for that long.

A hit that is read from the position of a bone during a looping clip has fewer poses to read: use
`wake(seconds)` or `keep_full`. Call `apply_now()` after editing the keys of a clip.
`foot_planted` stops while the feet are off, so steps that must always sound go in a method track.

Disabling optional `SkeletonModifier3D` nodes is safer and can be used separately
from pose throttling.

Register expensive or cosmetic modifiers explicitly:

```text
full_only_modifiers
    high-cost secondary IK / look / spring effects

reduced_or_full_modifiers
    modifiers that remain useful at medium quality
```

FULL restores the authored `active` state rather than blindly enabling every
modifier.

## Low-end rendering strategy

Animation quality is one layer of low-end support, not a renderer replacement.

For weaker hardware combine:

```text
animation quality
    fewer procedural skeleton modifiers
    reduced pose evaluation on non-critical actors

render policy
    mesh LOD
    visibility ranges
    occlusion culling
    shadow budgets
    render scale

runtime policy
    ActivityGate
    UpdateScheduler
    pooling / warmup
```

Do not reduce local-player responsiveness or simulation correctness merely to
save presentation cost.

## OneShots, filters and upper-body layers

Godot OneShots support blend times and animation-track filters. Nucleus keeps
those filters native because rigs differ in hierarchy, track paths and body
segmentation.

A common graph remains:

```text
base locomotion/state machine
        ↓
UpperBodyAttack OneShot (filtered)
        ↓
Reload OneShot (filtered)
        ↓
output
```

Use semantic slots to trigger the authored nodes without leaking graph paths into
combat/input code.

## Root motion

For normal `NucleusCharacterMotor3D`, prefer in-place locomotion.

If root motion becomes authoritative, read native `AnimationTree` root-motion
deltas and apply them through game-owned collision/movement policy.

Do not allow motor translation and root motion to author the same movement
without an explicit rule.

## IK, attachments and ragdoll

Use native Godot 4.8 components directly:

```text
LookAtModifier3D
AimModifier3D
TwoBoneIK3D
CCDIK3D
FABRIK3D
JacobianIK3D
SplineIK3D
BoneAttachment3D
PhysicalBoneSimulator3D
```

Nucleus only coordinates reusable integration points and quality policy.

Feet on the ground, hands on things and clips of other skeletons are in
[skeletal animation](skeletal_animation.md).

## AI-controlled characters

AI does not require a separate animation controller.

The recommended path is:

```text
Utility / gameplay state
→ NavigationFollower3D
→ NavigationMotionSource3D
→ CharacterMotor3D
→ CharacterBody3D.velocity
→ AnimationVelocityBinding3D
→ same AnimationTree used by a player
```

This keeps locomotion animation based on the physical result rather than the
identity of the controller.

For target-facing combat, `NucleusMovementFacing3D` may face the selected target
while the directional BlendSpace2D continues to read local body velocity. The AI
therefore gets forward/back/strafe animation without issuing clip names.

GameplayActions should also remain shared where rules match. AI chooses to attempt
an action; the action owns gameplay validity/effects; OneShots present the result.

## Networking

Replicate gameplay state/intent rather than bones by default:

```text
movement state
velocity
actions/state changes
death/ragdoll transition
```

Clients normally run animation/IK presentation locally.

## What Nucleus deliberately does not own

```text
vendor-specific import pipelines
arbitrary production graph generation
automatic torso-mask guessing
motion matching
combo authoring
root-motion gameplay policy
IK solver implementations
physical-skeleton authoring
network bone replication
```

The goal is a fast, high-quality starting point that remains ordinary Godot
content once the game's animation needs become specialized.

## Directional AnimatedSprite2D presentation

For four/eight-direction SpriteFrames, use the optional
`NucleusDirectionalSpriteAnimator2D` and `NucleusDirectionalSpriteProfile2D`.
See [2D presentation](presentation_2d.md) for contracts, ownership and validation.
Existing AnimationTree and 3D contracts are unchanged.
