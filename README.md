# Nucleus

Addon for **Godot 4.8** with the systems that games keep writing again: settings, input, audio,
saving, scene changes, menus, movement, AI, dialogue, inventory and more. Reusable pieces, not
templates: the game keeps its rules, content and look. Pre-1.0, [MIT](LICENSE).

## Use it in a game

Copy `addons/nucleus/` into the project, or the ZIP of `python scripts/package_release.py`, and
enable **Nucleus** in Project Settings > Plugins. Details: [installation](docs/guides/installation.md).

It adds six Autoloads: `NucleusApp`, `NucleusSettings`, `NucleusInput`, `NucleusAudio`,
`NucleusSave` and `NucleusSceneFlow`. Everything else is a Node or a Resource that you put where you
need it, and optional modules do nothing until then.

**Agents:** read [`addons/nucleus/AGENTS.md`](addons/nucleus/AGENTS.md) before writing a system. The
**AI agents** tab of the dock tells the agents of a game to do it.

## Work on Nucleus

Start with [`AGENTS.md`](AGENTS.md). The map of the documentation is [`docs/README.md`](docs/README.md).

| Folder | What |
| --- | --- |
| `addons/nucleus` | The product, the only thing a game gets: `core`, `components`, `modules`, `editor` |
| `docs` | Contracts and guides |
| `examples` | Scenes to look at one contract |
| `tests` | Headless suites, smoke scenes and two small consumer games |
| `scripts/ci`, `tools` | Checks, generators and packaging |

Policies: [API and versions](docs/policies/api_stability.md),
[Godot compatibility](docs/policies/godot_compatibility.md), [releases](docs/guides/releasing.md).
