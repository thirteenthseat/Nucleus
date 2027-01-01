#!/usr/bin/env python3
"""Generate the human-readable catalog from the single JSON routing registry."""

from __future__ import annotations

import argparse
import json
from collections import defaultdict
from pathlib import Path

from console_report import ConsoleReport, add_console_arguments


def render(registry: dict) -> str:
    grouped: dict[str, list[dict]] = defaultdict(list)
    for item in registry["cases"]:
        grouped[item["domain"]].append(item)
    total = len(registry["cases"])
    lines = [
        "# Game Development Use Cases", "",
        "Generated from [`use_case_registry.json`](../use_case_registry.json). Find the need, read its",
        "contract and write only what the last column leaves to the game.", "",
    ]
    for domain, cases in grouped.items():
        lines.extend([
            f"## {domain}", "",
            "| What you want to build | Reuse this contract | The game still decides |",
            "| --- | --- | --- |",
        ])
        for item in cases:
            mechanism = item["nucleus_role"].replace("|", "/")
            route = "../" + item["guide"].removeprefix("docs/")
            lines.append(
                f"| {item['need']} | [{mechanism}]({route}) | {item['game_owns']} |"
            )
        lines.append("")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--check", action="store_true")
    add_console_arguments(parser)
    args = parser.parse_args()
    root = args.root.resolve()
    report = ConsoleReport("Use-case catalog", args)
    registry_path = root / "docs/use_case_registry.json"
    try:
        registry = json.loads(registry_path.read_text(encoding="utf-8"))
        expected = render(registry)
    except (OSError, UnicodeError, ValueError, KeyError, TypeError) as exc:
        return report.finish([f"cannot build catalog: {exc}"])

    output = root / "docs/guides/use_case_catalog.md"
    report.metric("Registry", str(registry_path.relative_to(root)))
    report.metric("Routes", f"{len(registry['cases'])} catalog entries")
    report.metric("Output", str(output.relative_to(root)))
    report.metric("Mode", "Read-only comparison" if args.check else "Generate file")
    if args.check:
        if not output.is_file() or output.read_text(encoding="utf-8") != expected:
            return report.finish([
                "Use-case catalog: OUT OF DATE; run build_use_case_catalog.py"
            ])
        report.hint("Catalog matches the current routing registry.")
        return report.finish([])
    output.write_text(expected, encoding="utf-8", newline="\n")
    report.metric("Written", f"{len(expected.encode('utf-8'))} bytes")
    return report.finish([])


if __name__ == "__main__":
    raise SystemExit(main())
