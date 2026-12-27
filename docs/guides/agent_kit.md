# Agent kit

Tools for coding agents and people, inside the addon: `addons/nucleus/agent/`. They answer from the
copy of Nucleus that the game has installed, so they always describe the classes it really has.

The kit is optional. It needs Python 3.11 or later and nothing else: no packages, no network. Without
Python the addon installs, updates and runs exactly the same, and exported games never contain it.

```bash
python addons/nucleus/agent/nucleus.py find "enemy waves"
python addons/nucleus/agent/nucleus.py api NucleusEncounterDirector
python addons/nucleus/agent/nucleus.py doctor
python addons/nucleus/agent/nucleus.py check
python addons/nucleus/agent/nucleus.py test
python addons/nucleus/agent/nucleus.py shot
python addons/nucleus/agent/nucleus.py sim arena --games 50
python addons/nucleus/agent/nucleus.py bench --save
```

A new game starts from the Nucleus repository, and is playable and checked in about a minute:

```bash
python addons/nucleus/agent/nucleus.py new ../my-game --template action_2d
```

| Command | Answers |
| --- | --- |
| `find "<need>"` | Up to five classes that already own a need, what the game still decides, and the guide. English or Spanish |
| `api <Class>` | Base class, exports, signals and public methods, and where the game already uses it |
| `doctor` | Whether Python, Godot, the addon folder, the services, the display and the export presets are ready, with the fix of each problem |
| `check` | Errors and warnings of every script, scene, resource and shader of the game, and the rules of its `architecture_test.gd`. `--allow-warnings` fails only on errors |
| `test` | The suites that lean on what changed since they last passed, plus those that failed. `--all` runs everything; a name runs that suite |
| `shot [walkthrough]` | Plays a walkthrough in a window and joins its pictures in one sheet to look at. Fails when a check fails or a picture has a single colour |
| `sim <script>` | Many seeded games without a window: means, ranges and shares. Fails when the same seed gives another game |
| `bench [scene]` | Frame times, memory and draw calls. `--save` keeps them; later runs fail when they get worse than `--tolerance` |
| `new <folder>` | A game from a template, with Nucleus, the [game kit](game_kit.md) and its checks already passed |

## Reading the answer

- The first line starts with `PASS`, `FAIL` or `ERROR`. The exit code is 0, 1 or 2.
- `FAIL` in `find` means that no class covers enough of the question. It does not guess: look in Godot
  next, and then write it in the game.
- `ERROR` means that the check could not run. It is never a pass.
- Text answers have 40 lines at most. `--json` gives everything, with a `schema` number.

`find` matches words, not meaning. Ask for the mechanism ("weighted random") rather than the theme
("treasure chest"), and read the class before using it: a match is a lead, not proof.

## Which suites `test` runs

It follows classes, paths, `uid://`, folders and data from each suite. The closest suites run first,
and when one fails the others wait: the answer comes sooner. A suite that failed comes back until
it passes. A change that it cannot place, such as a table of texts, runs everything.

It reads names, not behaviour, so it can miss a far effect. Run `test --all` before a merge. Suites
run in several processes, each with its own user data, never with the saves of the player. Logs
and records live in `.nucleus/agent/`, which ignores itself in Git.

The [game kit](game_kit.md) brings a runner that fits. Another one works if it accepts
`--suites=a_test.gd,b_test.gd` after `--`, prints `tests: PASS (N checks` when all is well and one
`  - a_test.gd: reason` for each failure. Its place goes in `agent.toml`.

## Writing a simulation

A script in `tests/sim/`. It needs no base class. `play` may await; `strategies` is optional:

```gdscript
extends RefCounted


func strategies() -> Array[StringName]:
	return [&"careful", &"bold"]


func play(game_seed: int, strategy: StringName) -> Dictionary:
	# Play one whole game with that seed and say how it ended.
	return {"won": true, "score": 120, "seconds": 41.5}
```

Simulated players aim and react better than people. They find what is impossible, what wins itself
and what changed, not whether it is fun.

## Pictures and measurements

`shot` and `bench` open a window. Without a display they use `xvfb-run`, which draws with the
processor and only with the Compatibility renderer: good to look at, useless as a frame rate.
`bench` says so, and only compares runs of the same scene, window and graphics card.

## Adding a template

A folder in `templates/starters/<name>/` with a `starter.json`. `new` copies the addon and the game
kit, and the template on top. `WHERE.md` becomes part of the `AGENTS.md` of the game. `rule_paths` and
`view_files` go to its architecture guard, and `checks` are the commands that must pass.

## Which Godot it uses

In this order: the `GODOT` environment variable, `engine` in `agent.toml`, and the `PATH`. `agent.toml` is
optional and belongs to the game, next to `project.godot`. Relative paths start there:

```toml
engine = "../../Godot_v4.8-stable_win64_console.exe"
suites = "tests/unit"
runner = "tests/test_runner.tscn"
```

## Adding a command

Create `addons/nucleus/agent/commands/<name>.py` with `register(parser)` and
`run(project, args) -> Report`. The entry point finds it by itself. A command returns a report and
never prints; only `kit/engine.py` starts Godot.

`data/routes.json` is generated by `scripts/ci/build_agent_routes.py`. `data/synonyms.json` is written by
hand: add a word when a real question fails, and never add one from the `reserved` part of
`scripts/ci/agent_find_bank.json`, which exists to measure the search honestly.
