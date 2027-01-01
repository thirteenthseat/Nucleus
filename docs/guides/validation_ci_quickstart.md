# Validation and CI

`.github/workflows/nucleus-ci.yml` is the full list. `godot` is the pinned version,
[4.8-stable](../policies/godot_compatibility.md). On Windows set `PYTHONUTF8=1`.

## Order

```bash
# 1. Without the engine
python3 scripts/ci/static_checks.py
python3 scripts/ci/documentation_audit.py
python3 scripts/ci/use_case_audit.py
python3 scripts/ci/productization_audit.py
# 2. Import, always after adding or moving files
godot --headless --path . --import
# 3. Headless suites; `-- --nucleus-suites=a_test.gd,b_test.gd` for some
python3 scripts/ci/run_godot_checked.py godot --headless --path . \
  res://tests/headless/test_runner.tscn
# 4. The smoke scenes of what changed, tests/smoke/*.tscn
python3 scripts/ci/run_godot_checked.py godot --headless --path . \
  res://tests/smoke/smoke_main.tscn
# 5. The test runner for games and the two consumer games
python3 scripts/ci/check_game_test_runner.py godot
python3 scripts/ci/check_consumers.py godot
```

`run_godot_checked.py` also fails on script errors that Godot prints before exiting with 0.
`nucleus_dev.py plan --base HEAD --run --engine godot` picks the suites of a change.

After changing the addon, regenerate what comes from it, in this order:

```bash
python3 scripts/ci/build_use_case_catalog.py
python3 tools/development/nucleus_dev.py api
python3 scripts/ci/build_agent_index.py
python3 scripts/ci/build_addon_manifest.py
```

## Headless suites

- `tests/headless/<name>_test.gd` extends `test_case.gd`, has `run() -> Dictionary`, ends with
  `return finish()` and is listed in `test_manifest.gd`.
- `expect_true`, `expect_false`, `expect_equal`, `expect_float`; for wiring
  `expect_composition_binding`, `expect_composition_signal`, `expect_single_binding`.
- What needs the tree, transforms or physics goes through `attach_test_node()` and
  `free_test_node()`.
- The runner is a scene, not `--script`: the Autoloads must exist.

Names found in a file do not prove a composition. Instantiate the real scene, send real input and
check that connections disappear when it is freed.

## Packaged addon

```bash
python3 scripts/package_release.py          # --allow-dirty only for a local try
python3 scripts/ci/check_addon_installation.py godot dist/releases/Nucleus-<version>.zip
python3 scripts/ci/check_consumers.py godot dist/releases/Nucleus-<version>.zip
python3 scripts/ci/check_addon_management.py godot dist/releases/Nucleus-<version>.zip
GODOT_BIN=/path/to/godot bash scripts/ci/smoke_exports.sh "$PWD"   # with export templates
```

The installation fixture provokes an Autoload conflict on purpose and prints it.

Nothing here proves feel, look, real devices, screen readers, a bad network or frame rate. Say what
was not tried.
