#!/usr/bin/env python3
"""Run the test runner that games use: it must pass what is right and fail what is wrong."""

from __future__ import annotations

import argparse
import subprocess
import tempfile
from pathlib import Path

RUNNER = "res://addons/nucleus/modules/testing/test_runner.tscn"
HEAD = "extends NucleusTestCase\n\n\n"
BROKEN = {
    "compile_test.gd": "extends NucleusTestCase\nfunc test_it() -> void:\n\tthis is not code\n",
    "wrong_test.gd": HEAD + "func test_it() -> void:\n\tequal(1, 2, \"Sum\")\n",
    "empty_test.gd": HEAD + "func test_it() -> void:\n\tpass\n",
    "stops_test.gd": HEAD + "func test_it() -> void:\n\tcheck(true, \"Before\")\n\tawait frames(1)\n"
                            "\tvar nothing: Variant = null\n\tnothing.jump()\n",
    "endless_test.gd": HEAD + "func test_it() -> void:\n\tcheck(true, \"Before\")\n"
                              "\tawait tree.create_timer(1e6).timeout\n",
    "litter_test.gd": HEAD + "func test_it() -> void:\n\tcheck(true, \"Before\")\n"
                             "\tvar node := Node.new()\n\tnode.name = \"Litter\"\n"
                             "\ttree.root.add_child(node)\n",
    # What the others leave does not reach the next one.
    "zz_right_test.gd": HEAD + "func test_it() -> void:\n\tcheck(not tree.root.has_node(\"Litter\"),"
                               " \"Clean\")\n",
}
WANTED = [
    "compile_test: it does not compile",
    "wrong_test.test_it: Sum: expected 2, found 1",
    "empty_test.test_it: it checked nothing",
    "stops_test.test_it: script error:",
    "endless_test.test_it: it did not finish",
    "litter_test.test_it: it left Litter in the tree",
]


def run(godot: str, root: Path, *options: str) -> tuple[int, str]:
    command = [godot, "--headless", "--path", str(root), RUNNER, "--", *options]
    done = subprocess.run(command, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", stdin=subprocess.DEVNULL, timeout=100)
    return done.returncode, done.stdout + done.stderr


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot")
    parser.add_argument("--root", type=Path, default=Path.cwd())
    args = parser.parse_args()
    problems: list[str] = []
    code, output = run(args.godot, args.root, "--folder=res://tests/game_tools", "--timings")
    if code != 0 or "Tests: PASS" not in output or "SCRIPT ERROR" in output:
        problems.append("the tests of the game tools fail\n" + output)
    with tempfile.TemporaryDirectory() as folder:
        for name, text in BROKEN.items():
            Path(folder, name).write_text(text, encoding="utf-8", newline="\n")
        code, output = run(args.godot, args.root, "--folder=" + Path(folder).as_posix(),
                           "--seconds=3")
        problems += [f"it does not tell: {line}" for line in WANTED if line not in output]
        if code != 1 or "zz_right_test.test_it:" in output:
            problems.append(f"wrong verdict, exit code {code}\n{output}")
    code, output = run(args.godot, args.root, "--folder=res://tests/game_tools", "--suites=nobody")
    if code != 1 or "there is no suite called nobody" not in output:
        problems.append("an unknown suite must fail")
    for problem in problems:
        print("  -", problem)
    failed = [line.strip() for problem in problems for line in problem.splitlines()
              if line.startswith("  - ")]
    print("Game test runner:", "FAIL " + " | ".join(failed) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
