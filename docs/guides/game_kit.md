# Test kit and agent instructions for a new game

A game that already has the addon can receive a working test setup and a base
`AGENTS.md` from this repository:

```bash
python tools/development/install_game_kit.py ../my-game
```

Existing files are listed and kept, never replaced. Nothing is added to the addon:
the files belong to the game from then on.

| File | Purpose |
| --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Shared contract for Codex, Claude and other agents. Complete the `TODO` lines |
| `tests/test_runner.tscn` | Runs every `tests/unit/*_test.gd`; `-- --suites=a_test.gd --timings` |
| `tests/test_case.gd` | Checks and helpers for the suites |
| `tests/unit/architecture_test.gd` | Fails on oversized scripts, bypassed Nucleus owners and, in the folders you list in `RULE_PATHS`, on global randomness or engine time |
| `tests/walkthrough/` | Plays the real game with simulated keyboard and pads, and saves a picture of each step |

## Order of work

1. Install the kit, import the project and run the suite.
2. Complete `AGENTS.md`: what the game is, its design document, its commands.
3. Write `tests/unit/<feature>_test.gd` beside each feature. Suites are found by name.
4. When the first rules exist, add their folder to `RULE_PATHS`.
5. Add each new screen to `main_walkthrough.gd` and look at the pictures it saves.

```gdscript
extends "res://tests/walkthrough/walkthrough.gd"


func play() -> void:
	var menu: Node = preload("res://game/menu/menu.tscn").instantiate()
	add_child(menu)
	await wait(0.3)
	await go_to("Options")
	await press(JOY_BUTTON_A)
	check(focused() != null, "options has focus")
	await capture("options")
```

## What it proves

The suite proves rules and wiring. The walkthrough sends events through the engine's
input path, so it also catches prompts that show the wrong device, unreachable buttons
and screens without focus. Neither replaces real hardware, players or a performance
measurement.

`scripts/ci/check_game_kit.py <godot>` installs the kit in an independent project and
checks that it passes, and that it fails when a rule is broken.
