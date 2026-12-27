#!/usr/bin/env python3
"""Create a game with `new`, prove that it works, and that shot, sim and bench can fail.

    python3 scripts/ci/check_new_game.py <godot>
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
LUCK = '''extends RefCounted


func play(_game_seed: int, _strategy: StringName) -> Dictionary:
	return {"luck": randf()}
'''
DARK = '''extends "res://tests/walkthrough/walkthrough.gd"


func play() -> void:
	check(true, "runs")
	await capture("nothing")
'''


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("engine")
    engine = str(Path(parser.parse_args().engine).resolve())
    environ = os.environ | {"GODOT": engine}

    def kit(home: Path, *flags: str) -> tuple[int, dict]:
        done = subprocess.run(
            [sys.executable, str(home / "addons/nucleus/agent/nucleus.py"), *flags, "--json"],
            env=environ, capture_output=True, text=True, timeout=900)
        assert done.stdout, done.stderr
        return done.returncode, json.loads(done.stdout)

    with tempfile.TemporaryDirectory(prefix="nucleus-new-", ignore_cleanup_errors=True) as folder:
        game = Path(folder) / "star-keeper"
        code, report = kit(ROOT, "new", str(game))
        assert code == 0, json.dumps(report, indent=1)
        assert [c["status"] for c in report["data"]["checks"]] == ["PASS"] * 4, report
        assert kit(ROOT, "new", str(game))[0] == 2, "A folder with files must be refused"
        assert kit(game, "new", str(Path(folder) / "other"))[0] == 2, "A game has no templates"
        for path in game.rglob("*"):
            if path.suffix in {".gd", ".tscn", ".godot", ".md", ".cfg"} \
                    and "addons" not in path.parts:
                assert "{{" not in path.read_text(encoding="utf-8"), f"Marks left in {path}"
        games = report["data"]["checks"][2]["data"]["games"]
        assert all(row["won"] for row in games["careful"]), "The game must be possible"
        assert not any(row["won"] for row in games["still"]), "And not win itself"

        (game / "tests/sim/luck.gd").write_text(LUCK, encoding="utf-8")
        code, report = kit(game, "sim", "luck", "--games", "2")
        assert code == 1 and "does not come from the seed" in report["lines"][0], report
        (game / "tests/walkthrough/dark.gd").write_text(DARK, encoding="utf-8")
        (game / "tests/walkthrough/dark.tscn").write_text(
            '[gd_scene format=3]\n[ext_resource type="Script" '
            'path="res://tests/walkthrough/dark.gd" id="1"]\n'
            '[node name="Dark" type="Node"]\nscript = ExtResource("1")\n', encoding="utf-8")
        code, report = kit(game, "shot", "dark")
        assert code == 1 and report["data"]["blank"] == ["nothing.png"], report

        code, report = kit(game, "bench", "--seconds", "1", "--save")
        assert code == 0 and report["data"]["now"]["frames"] > 5, report
        kept = game / ".nucleus/agent/bench.json"
        # As if it had been twice as light before.
        data = json.loads(kept.read_text(encoding="utf-8"))
        for row in data.values():
            row["draw_calls"] /= 2
        kept.write_text(json.dumps(data), encoding="utf-8")
        code, report = kit(game, "bench", "--seconds", "1", "--tolerance", "90")
        assert code == 1 and report["data"]["worse"] == ["draw calls"], report

        for preset in ("Linux", "Web"):
            package = Path(folder) / f"{preset}.zip"
            done = subprocess.run([engine, "--headless", "--path", str(game), "--export-pack",
                                   preset, str(package)], stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, errors="replace", timeout=300)
            wrong = [line for line in done.stdout.splitlines() if "Storing File" not in line]
            assert done.returncode == 0, f"{preset}, code {done.returncode}:\n" + "\n".join(wrong[-40:])
            with zipfile.ZipFile(package) as exported:
                names = exported.namelist()
            assert any(n.startswith("game/") for n in names), "Empty export"
            assert not [n for n in names if n.startswith(("tests/", "addons/nucleus/agent"))]
        assert not list((game / "addons").rglob("__pycache__"))
    print("Nucleus new game, shot, sim and bench: PASS")


if __name__ == "__main__":
    main()
