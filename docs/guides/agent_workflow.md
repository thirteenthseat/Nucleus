# Development tools

`tools/development/nucleus_dev.py` works offline and is not part of the addon.

| Command | Gives |
| --- | --- |
| `context "<class or words>"` | Up to three owners with their signatures, guides, dependencies, tests and examples |
| `plan --base <ref>` | The checks and suites of a change; `--run --engine godot` runs them |
| `api`, `api --check` | `docs/api_surface.json`, the public declarations |
| `api-diff --base <ref>` | What was added, moved, changed or removed since then |
| `evaluate <file.json>` | Compares pairs of measured tasks, before and after |

- `context` matches words. No result means searching the source, not inventing an API, and a
  reference is not proof that something is wired.
- `plan` falls back to everything when it cannot tell. It is not the full CI. Use the commit you
  started from as the base: after a commit, `HEAD` misses it.
- `api` reads declarations, not behavior: look also at defaults, order of signals and saved formats.
  In a pull request `api-diff` fails with something changed or removed unless
  `docs/policies/api_change_decision.md` explains it under `## Compatibility`, `## Version`,
  `## Migration` and `## Consumers`.

`tools/development/mark_proven.py <games...>` marks in the registry which needs a real game uses.

## Feature contract

Write it in the work notes before editing:

```text
What changes for the player or the developer, and how it is checked:
Owner in Godot and in Nucleus:
What is missing, and what stays in the game:
Who writes each state:
Compatibility of API and saves:
Two different uses:
Test of the real composition:
What cannot be tried here:
```
