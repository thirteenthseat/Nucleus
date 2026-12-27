#!/usr/bin/env python3
"""Build the need-to-folder routes of the agent kit from the existing registries."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / 'addons/nucleus/agent/data/routes.json'
PREFIX = 'addons/nucleus/'


def build() -> dict:
    cases = json.loads((ROOT / 'docs/use_case_registry.json').read_text(encoding='utf-8'))['cases']
    coverage = json.loads(
        (ROOT / 'docs/documentation_coverage.json').read_text(encoding='utf-8'))['coverage']
    routes = {}
    for owner, guides in sorted(coverage.items()):
        found = [{'need': c['need'], 'game_owns': c['game_owns'], 'guide': c['guide']}
                 for c in cases if c['guide'] in guides]
        # Without a use case, the guide alone still helps.
        routes[owner.removeprefix(PREFIX)] = found or [
            {'need': '', 'game_owns': '', 'guide': guide} for guide in guides[:1]]
    return {'schema': 1, 'routes': routes}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    text = json.dumps(build(), ensure_ascii=False, indent=1) + '\n'
    if args.check:
        if not OUTPUT.exists() or OUTPUT.read_text(encoding='utf-8') != text:
            raise SystemExit('Stale agent routes: run scripts/ci/build_agent_routes.py')
    else:
        OUTPUT.write_text(text, encoding='utf-8', newline='\n')
    print('Nucleus agent routes: PASS')


if __name__ == '__main__':
    main()
