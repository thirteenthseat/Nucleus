# Detailed contract for changing Nucleus

[`AGENTS.md`](../../AGENTS.md) has the rules; this has the detail. Read the section you need.

## 1. Reuse before writing

Before any new behavior, also in a prototype, write who owns each part:

| Need | Godot | Nucleus | The game |
| --- | --- | --- | --- |
| Example: camera that orbits | `Camera3D`, `SpringArm3D` | `NucleusThirdPersonCameraRig3D`, `NucleusLookRig3D` | Angles, limits, buttons |
| Example: a character that walks | `CharacterBody3D` | `NucleusCharacterMotor3D`, `NucleusMotionInput` | When it may run, balance |

1. Godot already does it: use it and do not wrap it.
2. Nucleus already has the piece or the adapter: compose it. "Godot first" is not a reason to write
   again what Nucleus adapts.
3. It belongs to one game: it stays in that game.
4. It is really missing: say why the two above cannot do it, and prefer a small adapter.
5. It enters Nucleus with two different uses, tests and a contract.

Stop if a script is about to repeat camera, movement, input, saving, scene changes, settings or
network authority. "Temporary" is not an exception. A game may replace a piece that falls short, and
then owns the replacement: two writers of the same state never run together.

Nucleus has no starters, game shells, player controllers of a genre or fixed HUDs. An example only
proves a contract.

The Nucleus of a game can be older than this one: check its `addons/nucleus/VERSION`. What is in a
branch without merging does not exist yet.

## 2. Godot and life cycle

### Code

- Tabs, LF, final newline, 100 columns, explicit types where Godot returns `Variant` or `Error`. Do
  not silence warnings or shadow native properties such as `name`, `position` or `scale`.
- `_init()` has no tree, physics or Autoloads. Children are ready before their parent. `_ready()` does
  not run again when a node comes back to the tree: undo in `_exit_tree` and bind again on purpose.
- Check references that may have been freed, and protect what emits signals from reentry.
- Validate before changing anything. Do not call an operation atomic without a test of its failure.
- Never use a shared `Resource` as the state of one actor: duplicate it.
- Work in threads or in several frames needs an owner, a limit, a way to cancel and protection against
  late results. `call_deferred()` does not make heavy work cheap.
- Editor tools keep what the author made, set `owner`, use UndoRedo and never invent UIDs.
- Mutable data goes to `user://`, with stable IDs; never Nodes, RIDs or Callables.

### Image screens

For `NucleusImageScreen`, `NucleusScreenHotspot`, `NucleusAdventurePage` and
`NucleusAdventureSession`; the contract is [image screens](../components/image_screen_interaction.md).

- One transform for art, items and hotspots. `_gui_input` gives local coordinates; use
  `normalized_viewport_point` for those of the viewport, and never undo the transform twice.
- `back_page`, `left_page` and `right_page` are explicit. Do not guess the way back from history.
- Rebuild the list of hotspots when content changes: mouse, keyboard and pad must agree.
- With `auto_activate_hotspots = false` listen to `hotspot_requested`, without a second handler.
- A modal stops the world, blocks input and takes the focus. A second finger or an emulated mouse
  must not act twice.
- Test with `Viewport.push_input`, several shapes of window and mouse, touch and pad.

### The addon and its host

- Keep the main scene, InputMap, renderer, physics, buses and other plugins of the host. The plugin
  only removes the Autoloads it added.
- Full, 2D and 3D profiles are closed by dependencies and always carry UI, core and editor. Do not
  link one profile to another without checking, and do not go around the verification of updates:
  [addon management](addon_management.md).

## 3. Security, trust and Nucleus-owned APIs

- The server checks sender, identity, order, rate, ranges, cost and permission before changing
  anything. A connected peer or a valid RPC is not permission.
- Replicate small stable state. Test disorder, reconnection and late messages.
- Content of others is not trusted: only through Content Packs. No keys or personal data in logs.
- `NucleusSave` owns storage, integrity, formats and migrations; the game, what it saves.

`static_checks.py` rejects these outside their owner:

| Do not write | Use |
| --- | --- |
| `Input.mouse_mode =` | `NucleusCursor` |
| `DisplayServer.window_set_mode`, `window_set_vsync_mode`, `Engine.max_fps =` | `NucleusSettings` |
| `Input.vibrate_handheld` | `NucleusHaptics` |
| `DisplayServer.screen_set_orientation` | `NucleusMobileOrientationPolicy` |
| `OS.request_permission(s)` | `NucleusMobilePermissions` |
| `ProjectSettings.load_resource_pack` | `NucleusContentPackLoader` |

Classes inside the addon begin with `Nucleus`; those of a game do not.

## 4. Required change procedure and proof

1. Scope, branch, revision and what the user has allowed.
2. Owners, as in section 1. Read source, callers, scenes and tests. For something public, also
   [API and versions](../policies/api_stability.md).
3. One coherent change that keeps serialized properties and defaults. A new method can collide with
   one of a game's subclass.
4. Tests of the behavior and of its failures: missing references, reentry, leaving the tree, invalid
   data, cancelling, authority.
5. Contract, registry and `documentation_coverage.json` if something public changed.
6. Regenerate and check as in [validation](validation_ci_quickstart.md).

| Change | Proof |
| --- | --- |
| Documents | Audits; no runtime tests |
| Runtime, Resources, public API | Audits, headless suite and the smoke scene of what changed |
| Editor, installation, updates | Also installation and management of the packaged addon |
| Release or new engine | The whole CI and exports |

Exit code 0 does not prove that scripts compiled: use `run_godot_checked.py`. When a fix comes from a
game, try it in a copy, never in the addon inside that game.

Report: owner, files, what was run and its result, what was not tried, next step.
