# Layers: what may know what

A new game adds code and Resources and never edits the addon. These rules keep that true, and
`scripts/ci/layer_checks.py`, part of `static_checks.py`, fails when one is broken.

| Part | What it is | May know |
| --- | --- | --- |
| `core` | Logic, and the adapters to the engine: input, saving, audio, scenes, settings | `core` |
| `components` | Nodes and Resources to compose, of no genre | `core`, `components` |
| `modules` | Optional and for a genre or a purpose: combat, turns, inventory, terrain | `core`, `components`, itself |
| `modules/integrations` | The only place that joins several modules | everything above |
| The game | Rules, content, look | everything; nothing knows it |

Also checked:

- The logic of `core` (what is not a Node) does not touch the SceneTree or the Autoloads. Nodes of
  `core` only live in the folders of its adapters.
- A class has at most one parent inside the addon.
- No script or scene of the addon loads a file outside it.

There is no `adapters` folder: the services keep their place because every game names their paths in
`project.godot`. The list of folders is in the checker.

An exception goes in `EXCEPTIONS` with its reason, and fails when it is no longer needed. Before
adding one, ask whether the piece belongs in `modules/integrations`.

## How a game changes what Nucleus does

| To change | The game writes | Where it is named |
| --- | --- | --- |
| How it saves: format, folder, encryption, migrations | A `NucleusSaveProfile` | `nucleus/save/profile` in `project.godot` |
| Which preferences exist | A `NucleusSettingsCatalog` | `nucleus/settings/game_catalog` in `project.godot` |
| What an action does, needs or costs | A script that extends `NucleusActionEffect`, `NucleusActionRequirement` or `NucleusActionCost` | A child of the action |
| Who decides where a body goes | `NucleusMotionSource2D`, `NucleusPlanarMotionSource3D` | `motion_source` of the motor |
| Which target is valid or better | `NucleusTargetFilter`, `NucleusTargetScorer` | A child of the targeting agent |
| What an AI takes into account | `NucleusAIConsideration` | Its action definition |
| The store or console it runs on | `NucleusPlatformProvider` | The platform service |
| What a world entity remembers | `NucleusWorldStateAdapter` | A child of the entity |

Those classes are `@abstract`: the editor does not offer them, and a script that forgets the method
that matters does not compile.

## Proof

`tests/consumers` has two small games, one of action and one of turns without a character. They only
add code and Resources, `scripts/ci/check_consumers.py` plays them with the packaged addon, and the
addon must end byte by byte as it came. They are not templates: nothing installs or copies them.

A piece enters Nucleus when two different uses need it. Needs marked with `*` in the index for agents
have not been used by a real game yet; `tools/development/mark_proven.py` refreshes the marks.
