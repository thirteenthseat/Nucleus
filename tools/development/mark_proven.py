#!/usr/bin/env python3
"""Mark in the use-case registry which needs a real game already uses. It only reads the games.

python tools/development/mark_proven.py ../Games/one ../Games/two
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "docs/use_case_registry.json"
NAME = re.compile(r"\bNucleus\w+")
PATH = re.compile(r"res://(addons/nucleus/[\w/]+\.gd)")
SKIP = {"addons", ".godot", ".git", "tests"}


def used_classes(game: Path, by_path: dict[str, str], moved: dict[str, str]) -> set[str]:
    found: set[str] = set()
    for suffix in ("*.gd", "*.tscn", "*.tres"):
        for path in game.rglob(suffix):
            if SKIP & set(path.relative_to(game).parts):
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            found |= set(NAME.findall(text))
            for script in PATH.findall(text):
                # A game may have an older Nucleus, with the script in another folder.
                found.add(by_path.get(script) or moved.get(script.rsplit("/", 1)[1], ""))
    return found


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("games", nargs="+", type=Path)
    games = parser.parse_args().games
    if missing := [str(game) for game in games if not (game / "project.godot").is_file()]:
        raise SystemExit("Not a Godot project: " + ", ".join(missing))
    api = json.loads((ROOT / "docs/api_surface.json").read_text(encoding="utf-8"))["classes"]
    by_path = {data["path"]: name for name, data in api.items()}
    moved = {path.rsplit("/", 1)[1]: name for path, name in by_path.items()}
    used: set[str] = set()
    for game in games:
        used |= used_classes(game, by_path, moved)
    registry = json.loads(REGISTRY.read_text(encoding="utf-8"))
    for case in registry["cases"]:
        case["proven"] = bool(used & set(case["classes"]))
    REGISTRY.write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")
    print(f"{sum(c['proven'] for c in registry['cases'])} of {len(registry['cases'])} needs "
          f"are used by {len(games)} games.")


if __name__ == "__main__":
    main()
