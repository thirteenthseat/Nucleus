#!/usr/bin/env python3
"""Generate the index that agents read inside an installed addon, from the routing registry."""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

from console_report import ConsoleReport, add_console_arguments

ADDON = "addons/nucleus/"
OUTPUT = ADDON + "AGENTS.md"
# Reading it whole must stay cheaper than writing the system again.
MAX_LINES = 200
MAX_BYTES = 30_000
AREAS = {"Core": "core", "Gameplay": "gameplay", "UI": "ui", "World": "world",
         "Optional modules": "modules"}

HEADER = """# Nucleus: what already exists

Generated from the registry of the Nucleus repository. For agents working in a game that has this addon.

Before you write a system, find it here.

1. If Godot does it alone, use Godot.
2. If it is here, open the script, read its `##` comments and compose with it. Its folder is under
   `addons/nucleus/`; find any other class with `grep -rl "class_name NucleusX" addons/nucleus`.
3. If it does not fit, write your own in the game and say why in one line. Do not force it.
4. In a game, never edit `addons/nucleus/`. Never give one value two owners: do not write a property that
   a Nucleus node already writes. (In the Nucleus repository, its root `AGENTS.md` rules instead.)
5. `*` means that no real game has used it yet: it is tested, but try it early.
6. If a file is missing, this project removed it with the 2D or 3D profile.

`NucleusApp`, `NucleusSettings`, `NucleusInput`, `NucleusAudio`, `NucleusSave` and `NucleusSceneFlow` are
Autoloads, ready while the plugin is enabled. Everything else is a Node or a Resource that you add where it is needed.

A path that is not in this project belongs to a part that was not installed, such as 3D in the 2D profile.

The addon does not add input actions or audio buses to the project. Pieces that read `move_left`, `move_right`,
`move_forward`, `move_back`, `look_*`, `interact` or `pause` need them in the InputMap, and sounds need the `Music`,
`SFX`, `Voice`, `UI` and `Ambient` buses.
"""


def autoloads(root: Path) -> dict[str, str]:
    text = (root / ADDON / "plugin.gd").read_text(encoding="utf-8")
    return dict(re.findall(r'"(Nucleus\w+)": "res://(addons/nucleus/[^"]+)"', text))


def known_paths(root: Path) -> dict[str, str]:
    api = json.loads((root / "docs/api_surface.json").read_text(encoding="utf-8"))["classes"]
    return {name: data["path"] for name, data in api.items()} | autoloads(root)


def folder(path: str) -> str:
    return path.removeprefix(ADDON).rpartition("/")[0]


def system(path: str) -> str:
    """`components/ui/text` and `modules/ai` are systems; what hangs from them belongs to them."""
    parts = folder(path).split("/")
    return "/".join(parts[:3 if parts[0] == "components" else 2])


def problems(cases: list[dict], paths: dict[str, str]) -> list[str]:
    errors: list[str] = []
    routed: set[str] = set()
    for case in cases:
        need = case.get("need", "?")
        for field in ("need_es", "words"):
            if not str(case.get(field, "")).strip():
                errors.append(f"{need}: missing {field}")
        if not case.get("classes"):
            errors.append(f"{need}: missing classes")
        for name in case.get("classes", []):
            if name not in paths:
                errors.append(f"{need}: unknown class {name}")
            else:
                routed.add(system(paths[name]))
    for missing in sorted({system(p) for p in paths.values()} - routed):
        errors.append(f"{missing}: public classes that no need mentions; add a route to the registry")
    return errors


def render(cases: list[dict], paths: dict[str, str], missing: list[str]) -> str:
    lines = [HEADER, "**Not in Nucleus**, so write it in the game: " + ", ".join(missing) + ".", ""]
    for area, file in AREAS.items():
        lines += [f"## {area}", "", f"Examples: [agents/{file}.md](agents/{file}.md)", "",
                  "| Need | Use | Folder | The game brings |", "| --- | --- | --- | --- |"]
        for case in cases:
            if case["domain"] == area:
                names = ", ".join(f"`{name}`" for name in case["classes"])
                mark = "" if case.get("proven") else " *"
                lines.append(f"| {case['need']} · {case['need_es']}{mark} | {names} | "
                             f"`{folder(paths[case['classes'][0]])}` | {case['game_owns']} |")
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--check", action="store_true")
    add_console_arguments(parser)
    args = parser.parse_args()
    report = ConsoleReport("Agent index", args)
    try:
        registry = args.root / "docs/use_case_registry.json"
        data = json.loads(registry.read_text(encoding="utf-8"))
        cases = data["cases"]
        paths = known_paths(args.root)
        errors = problems(cases, paths)
        text = "" if errors else render(cases, paths, data["missing"])
    except (OSError, UnicodeError, ValueError, KeyError, TypeError) as exc:
        return report.finish([f"cannot build the index: {exc}"])
    if errors:
        return report.finish(errors)
    size = len(text.encode("utf-8"))
    report.metric("Needs", str(len(cases)))
    report.metric("Size", f"{len(text.splitlines())} lines, {size} bytes")
    if len(text.splitlines()) > MAX_LINES or size > MAX_BYTES:
        return report.finish([f"over {MAX_LINES} lines or {MAX_BYTES} bytes; shorten the registry"])
    output = args.root / OUTPUT
    if args.check:
        if not output.is_file() or output.read_text(encoding="utf-8") != text:
            return report.finish(["OUT OF DATE; run build_agent_index.py"])
    else:
        output.write_text(text, encoding="utf-8", newline="\n")
    return report.finish([])


if __name__ == "__main__":
    raise SystemExit(main())
