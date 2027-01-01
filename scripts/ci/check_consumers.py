#!/usr/bin/env python3
"""Play two small games of different genres that only add code and Resources to the addon.

They use the packaged addon like any game does, and it must end as it came.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAMES = ROOT / "tests/consumers"
RUNNER = "res://addons/nucleus/modules/testing/test_runner.tscn"


def godot(engine: str, host: Path, *options: str) -> tuple[int, str]:
    done = subprocess.run([engine, "--headless", "--path", str(host), *options], timeout=240,
                          capture_output=True, text=True, encoding="utf-8", errors="replace",
                          stdin=subprocess.DEVNULL)
    return done.returncode, done.stdout + done.stderr


def play(engine: str, game: Path, archive: Path | None) -> list[str]:
    with tempfile.TemporaryDirectory(prefix="nucleus-consumer-") as folder:
        host = Path(folder) / game.name
        shutil.copytree(game, host)
        if archive:
            with zipfile.ZipFile(archive) as packed:
                packed.extractall(host)
        else:
            shutil.copytree(ROOT / "addons/nucleus", host / "addons/nucleus")
        code, output = godot(engine, host, "--import")
        if code or "SCRIPT ERROR" in output:
            return [f"{game.name}: it does not import\n{output[-3000:]}"]
        code, output = godot(engine, host, RUNNER)
        problems = []
        if code or "Tests: PASS" not in output or "SCRIPT ERROR" in output:
            problems.append(f"{game.name}: its tests fail\n{output[-6000:]}")
        addon = host / "addons/nucleus"
        files = json.loads((addon / "addon_manifest.json").read_text(encoding="utf-8"))["files"]
        changed = [name for name, entry in files.items()
                   if hashlib.sha256((addon / name).read_bytes()).hexdigest() != entry["sha256"]]
        return problems + [f"{game.name}: it changed the addon: {name}" for name in changed]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot")
    parser.add_argument("archive", nargs="?", type=Path, help="without it, the addon of the checkout")
    args = parser.parse_args()
    engine = str(Path(args.godot).resolve())
    games = sorted(path.parent for path in GAMES.glob("*/project.godot"))
    with ThreadPoolExecutor() as pool:
        results = list(pool.map(lambda game: play(engine, game, args.archive), games))
    problems = [problem for result in results for problem in result]
    print("\n".join(problems))
    print(f"Consumers ({', '.join(game.name for game in games)}):", "FAIL" if problems else "PASS")
    return 1 if problems or not games else 0


if __name__ == "__main__":
    raise SystemExit(main())
