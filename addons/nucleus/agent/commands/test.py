"""Runs the suites that lean on what changed since they last passed, the closest first."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
import re
import time

from kit import engine
from kit.affected import Graph, snapshot
from kit.errors import KitError
from kit.report import Report

LIMIT = 170
UNKNOWN_MS = 500


def register(parser):
    parser.add_argument('suites', nargs='*', help='only these, by file name')
    parser.add_argument('--all', action='store_true', help='every suite: before a merge')
    parser.add_argument('--jobs', type=int, default=max(1, min(6, (os.cpu_count() or 2) // 2)))


def read(path):
    try:
        found = json.loads(path.read_text(encoding='utf-8'))
        return found if isinstance(found, dict) else {}
    except (OSError, ValueError):
        return {}


def deal(suites, hands, known):
    """Longest first, each to the hand with the least work."""
    parts = [[] for _ in range(max(1, min(hands, len(suites))))]
    load = [0] * len(parts)
    for suite in sorted(suites, key=lambda name: (-known.get(name, UNKNOWN_MS), name)):
        lightest = load.index(min(load))
        parts[lightest].append(suite)
        load[lightest] += known.get(suite, UNKNOWN_MS)
    return parts


def needs_import(project, now, imported):
    """Scripts are read as they are; the rest, and new classes, go through the import."""
    if not (project.root / '.godot/global_script_class_cache.cfg').is_file():
        return True
    return now.keys() != imported.keys() or any(
        now[name] != imported[name] for name in now if not name.endswith('.gd'))


def failures_of(part, done):
    """The lines to show and the suites that failed in one process."""
    lines = re.findall(r'(?m)^\s+- (.+)$', done.output)
    named = {suite for suite in part if any(line.startswith(suite + ':') for line in lines)}
    if done.timed_out:
        return lines + [f'no answer in {LIMIT} s: ' + ', '.join(part)], set(part)
    if done.broken:
        lines += [p for p in engine.problems(done.output) if not re.search(r'WARNING: ', p)
                  and any(mark in p for mark in ('SCRIPT ERROR', 'SHADER ERROR', 'Parse Error'))]
        return lines, named or set(part)
    if done.code or 'tests: PASS' not in done.output:
        return lines or ['the runner did not say PASS: ' + ', '.join(part)], named or set(part)
    return [], set()


def run(project, args):
    path = engine.locate(project, os.environ)
    folder = project.root / project.setting('suites')
    runner = project.setting('runner')
    everything = sorted(p.name for p in folder.glob('*_test.gd'))
    if not everything or not (project.root / runner).is_file():
        raise KitError(f'no suites in {project.setting("suites")} or no {runner}. Install the game '
                       'kit, or set "suites" and "runner" in agent.toml')
    unknown = [name for name in args.suites if name not in everything]
    if unknown:
        raise KitError('unknown suite: ' + ', '.join(unknown))
    work = project.work()
    ledger = read(work / 'tested.json')
    timings = read(work / 'timings.json')
    # Taken before running: what is edited meanwhile stays to be tested.
    now = snapshot(project)
    before = ledger.get('files', {})
    pending = [suite for suite in ledger.get('failed', []) if suite in everything]
    later = []
    if args.suites:
        suites, why = list(dict.fromkeys(args.suites)), 'chosen by name'
    elif args.all or not before:
        suites, why = everything, 'all'
    else:
        changed = {n for n in now.keys() | before.keys() if now.get(n) != before.get(n)}
        close, around = (Graph(project, sorted(now), everything).suites_for(changed)
                         if changed else ([], []))
        suites = [suite for suite in everything if suite in close or suite in pending]
        later = [suite for suite in around if suite not in suites]
        if not suites:
            suites, later = later, []
        why = f'{len(changed)} changed files'
        if pending:
            why += f', {len(pending)} failed before'
        if not suites:
            return Report('PASS', f'nothing to run: no change since the last pass, {len(everything)} suites',
                          [], {'suites': [], 'total': len(everything)})
    started = time.monotonic()
    log = []
    if needs_import(project, now, ledger.get('imported', {})):
        done = engine.run(project, path, ['--import'], 300, work / 'user')
        log.append(done.output)
        if done.timed_out:
            raise KitError('the import did not finish in 300 s')
        ledger['imported'] = now

    lines, failed, checks, ran = [], set(), 0, []
    for wave in (suites, later):
        # The closest suites answer first: when they fail, the others can wait.
        if not wave or failed:
            continue
        parts = deal(wave, args.jobs, timings)

        def play(index, parts=parts):
            return engine.run(project, path, ['res://' + runner, '--', '--timings', '--suites='
                              + ','.join(parts[index])], LIMIT, work / f'user_{index}')

        with ThreadPoolExecutor(len(parts)) as pool:
            results = list(pool.map(play, range(len(parts))))
        ran += wave
        for part, done in zip(parts, results):
            log.append(done.output)
            shown, broken = failures_of(part, done)
            lines += shown
            failed |= broken
            checks += sum(int(n) for n in re.findall(r'(\d+) checks[,)]', done.output))
            for spent, suite in re.findall(r'(?m)^\s*(\d+) ms  (\S+)$', done.output):
                timings[suite] = int(spent)
    waiting = len(suites) + len(later) - len(ran)
    (work / 'test.log').write_text('\n'.join(log), encoding='utf-8')
    (work / 'timings.json').write_text(json.dumps(timings), encoding='utf-8')
    if args.suites:
        # Suites chosen by hand say nothing about the rest of a change.
        ledger['failed'] = sorted(set(pending) - set(suites) | failed)
    else:
        ledger['failed'] = sorted(failed)
        if not waiting:
            ledger['files'] = now
    (work / 'tested.json').write_text(json.dumps(ledger), encoding='utf-8')
    if failed:
        lines.append('Log: .nucleus/agent/test.log')
    if waiting:
        lines.append(f'{waiting} more suites lean on this change and wait for these')
    if len(ran) < len(everything):
        lines.append('Not the whole suite: run test --all before a merge')
    return Report('FAIL' if failed else 'PASS',
                  f'{len(ran)} of {len(everything)} suites ({why}), {checks} checks, '
                  f'{len(failed)} suites failed, {time.monotonic() - started:.1f} s', lines,
                  {'suites': ran, 'failed': sorted(failed), 'total': len(everything),
                   'checks': checks, 'waiting': waiting})
