#!/usr/bin/env python3
"""Nucleus agent kit: finds, checks and shows. Development only, never part of a game.

    python addons/nucleus/agent/nucleus.py find "enemy waves"
"""
import sys

if sys.version_info < (3, 11):
    print('ERROR  the agent kit needs Python 3.11 or later; the addon itself needs none')
    sys.exit(2)
# The addon manager rejects unknown files, so nothing may be written next to the source.
sys.dont_write_bytecode = True

import argparse  # noqa: E402
import importlib  # noqa: E402
from pathlib import Path  # noqa: E402

from kit.errors import KitError  # noqa: E402
from kit.project import Project  # noqa: E402
from kit.report import Report  # noqa: E402


def commands() -> dict:
    folder = Path(__file__).resolve().parent / 'commands'
    return {path.stem: importlib.import_module('commands.' + path.stem)
            for path in sorted(folder.glob('*.py')) if path.stem != '__init__'}


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        # Old Windows consoles cannot write every character: never fail for that.
        stream.reconfigure(errors='replace')
    parser = argparse.ArgumentParser(prog='nucleus.py', description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest='command', required=True)
    found = commands()
    for name, module in found.items():
        child = sub.add_parser(name, help=module.__doc__, description=module.__doc__)
        child.add_argument('--json', action='store_true', help='everything, for programs')
        module.register(child)
    args = parser.parse_args()
    try:
        report = found[args.command].run(Project.locate(), args)
    except KitError as problem:
        report = Report('ERROR', str(problem))
    print(report.render(args.json))
    return report.code


if __name__ == '__main__':
    sys.exit(main())
