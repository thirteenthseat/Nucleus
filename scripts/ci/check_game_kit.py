#!/usr/bin/env python3
"""Install the game kit in an independent project and prove that it passes, and that it fails."""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/development"))
import install_game_kit  # noqa: E402

AUTOLOADS = {
    "NucleusApp": "core/application/application.gd",
    "NucleusSettings": "core/settings/settings.tscn",
    "NucleusInput": "core/input/input_service.gd",
    "NucleusAudio": "core/audio/audio.tscn",
    "NucleusSave": "core/save/save.tscn",
    "NucleusSceneFlow": "core/scene_flow/scene_flow_service.gd",
}
MENU = '''extends NucleusUIScreenStack
## Smallest real consumer of the menu pieces.


func _ready() -> void:
	var screen := NucleusUIScreen.new()
	var rows := VBoxContainer.new()
	screen.add_child(rows)
	for text: String in ["Play", "Leave"]:
		var button := Button.new()
		button.text = text
		rows.add_child(button)
	var keys := NucleusUIInputPromptLine.new()
	keys.name = "Keys"
	keys.say("%s Accept", [&"ui_accept"])
	rows.add_child(keys)
	push(screen)
'''


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("engine")
    engine = str(Path(parser.parse_args().engine).resolve())
    with tempfile.TemporaryDirectory(prefix="nucleus-kit-", ignore_cleanup_errors=True) as folder:
        game = Path(folder)
        shutil.copytree(ROOT / "addons/nucleus", game / "addons/nucleus",
                        ignore=shutil.ignore_patterns("__pycache__"))
        lines = "\n".join(f'{name}="*res://addons/nucleus/{path}"'
                          for name, path in AUTOLOADS.items())
        (game / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Kit Probe"\n'
            f'run/main_scene="res://game/menu.tscn"\n[autoload]\n{lines}\n', encoding="utf-8")
        (game / "game").mkdir()
        (game / "game/menu.gd").write_text(MENU, encoding="utf-8")
        (game / "game/menu.tscn").write_text(
            '[gd_scene format=3]\n[ext_resource type="Script" path="res://game/menu.gd" id="1"]\n'
            '[node name="Menu" type="Control"]\nscript = ExtResource("1")\n', encoding="utf-8")
        (game / "CLAUDE.md").write_text("mine\n", encoding="utf-8")

        created, kept = install_game_kit.install(game)
        assert kept == ["CLAUDE.md"], f"Existing files were not respected: {kept}"
        assert (game / "CLAUDE.md").read_text(encoding="utf-8") == "mine\n"
        agents = (game / "AGENTS.md").read_text(encoding="utf-8")
        assert agents.startswith("# Kit Probe") and "{{" not in agents, "Marks left in AGENTS.md"
        again, _ = install_game_kit.install(game)
        assert created and not again, "A second install must change nothing"

        def run(*flags: str) -> subprocess.CompletedProcess[str]:
            return subprocess.run(
                [engine, "--headless", "--path", str(game), *flags], timeout=150,
                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                text=True, encoding="utf-8", errors="replace")

        def expect(result: subprocess.CompletedProcess[str], code: int, *texts: str) -> None:
            good = result.returncode == code and all(text in result.stdout for text in texts)
            if not good or "Parse Error" in result.stdout or "SCRIPT ERROR" in result.stdout:
                raise SystemExit(f"Expected exit {code} with {texts}:\n{result.stdout[-6000:]}")

        run("--import")
        suite = "res://tests/test_runner.tscn"
        with ThreadPoolExecutor() as pool:
            passed = pool.submit(run, suite)
            walked = pool.submit(run, "res://tests/walkthrough/main_walkthrough.tscn")
            unknown = pool.submit(run, suite, "--", "--suites=missing_test.gd")
        expect(passed.result(), 0, "Kit Probe tests: PASS")
        expect(walked.result(), 0, "gamepad seen", "Walkthrough: PASS")
        expect(unknown.result(), 1, "unknown suite")
        (game / "game/bad.gd").write_text(
            "extends Node\n\n\nfunc _ready() -> void:\n\tEngine.max_fps = 30\n", encoding="utf-8")
        expect(run(suite), 1, "res://game/bad.gd:5 belongs to NucleusSettings")
    print("Nucleus game kit: PASS")


if __name__ == "__main__":
    main()
