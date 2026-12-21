#!/usr/bin/env python3
"""Copy the test kit and the agent instructions into a game that uses Nucleus.

Existing files are never replaced: they are listed so their owner can compare them.

    python tools/development/install_game_kit.py ../my-game
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
KIT = ROOT / "templates/game_kit"


def game_name(project: str, fallback: str) -> str:
    match = re.search(r'(?m)^config/name="((?:[^"\\]|\\.)*)"', project)
    return match[1] if match and match[1] else fallback


def nucleus_path(target: Path) -> str:
    try:
        return Path(os.path.relpath(ROOT, target)).as_posix()
    except ValueError:  # Another drive on Windows.
        return ROOT.as_posix()


def install(target: Path) -> tuple[list[str], list[str]]:
    """Returns the created and the kept files."""
    target = target.resolve()
    project = target / "project.godot"
    if not project.is_file():
        raise SystemExit(f"{target} has no project.godot")
    if not (target / "addons/nucleus/VERSION").is_file():
        raise SystemExit(f"{target} does not have the Nucleus addon installed")
    values = {
        "{{GAME}}": game_name(project.read_text(encoding="utf-8"), target.name),
        "{{GODOT}}": "4.8",
        "{{NUCLEUS}}": nucleus_path(target),
    }
    created: list[str] = []
    kept: list[str] = []
    for source in sorted(path for path in KIT.rglob("*") if path.is_file()):
        name = source.relative_to(KIT).as_posix()
        destination = target / name
        if destination.exists():
            kept.append(name)
            continue
        text = source.read_text(encoding="utf-8")
        for mark, value in values.items():
            text = text.replace(mark, value)
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(text, encoding="utf-8", newline="\n")
        created.append(name)
    return created, kept


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("target", type=Path, help="folder with the game's project.godot")
    created, kept = install(parser.parse_args().target)
    for name in created:
        print("created ", name)
    for name in kept:
        print("kept    ", name, "(already existed)")
    print("Next: import the project, then run res://tests/test_runner.tscn")


if __name__ == "__main__":
    sys.exit(main())
