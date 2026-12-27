"""Does everything load without errors or warnings, and are the rules of the project kept?"""
import os
import re

from kit import engine
from kit.report import Report

LOADED = ('.gd', '.tscn', '.tres', '.gdshader')
GUARD = 'architecture_test.gd'


def register(parser):
    parser.add_argument('--allow-warnings', action='store_true', help='only errors fail')


def run(project, args):
    path = engine.locate(project, os.environ)
    work = project.work()
    data = work / 'user'
    names = [n for n in project.files() if n.endswith(LOADED) and not n.startswith('addons/')]
    if not names:
        return Report('ERROR', 'the game has no scripts, scenes or resources to check')
    listing = work / 'files.txt'
    listing.write_text('\n'.join(names) + '\n', encoding='utf-8')

    steps = [('import', ['--import'], 300),
             # -d: the engine only prints the warnings of scripts with its debugger on.
             ('load', ['-d', '-s', 'res://addons/nucleus/agent/godot/compile.gd', '--',
                       f'--list={listing.as_posix()}'], 180)]
    guard = f'{project.setting("suites")}/{GUARD}'
    if (project.root / guard).is_file() and (project.root / project.setting('runner')).is_file():
        steps.append(('rules', ['res://' + project.setting('runner'), '--', f'--suites={GUARD}'],
                      120))
    if not (project.root / '.godot/imported').is_dir():
        # On a fresh copy the engine misses what this same import is about to create.
        engine.run(project, path, ['--import'], 300, data)
    found: dict[str, None] = {}
    log = []
    for name, flags, seconds in steps:
        done = engine.run(project, path, flags, seconds, data)
        log.append(f'===== {name}, code {done.code}, {done.seconds:.1f} s\n{done.output}')
        before = len(found)
        if done.timed_out:
            found[f'ERROR: {name} did not finish in {seconds} s'] = None
        if name == 'load':
            for missing in re.findall(r'(?m)^UNLOADED (.+)$', done.output):
                found[f'{missing}  ERROR: does not load'] = None
            if not done.timed_out and not re.search(r'(?m)^LOADED \d+$', done.output):
                found['ERROR: the engine stopped before loading everything'] = None
        if name == 'rules':
            for failure in re.findall(r'(?m)^\s+- (.+)$', done.output):
                found[f'ERROR: {failure}'] = None
            if done.code and len(found) == before:
                found['ERROR: the rules did not finish'] = None
        else:
            for problem in engine.problems(done.output):
                found[problem] = None
    (work / 'check.log').write_text('\n'.join(log), encoding='utf-8')

    warnings = [p for p in found if 'WARNING: ' in p]
    errors = [p for p in found if p not in warnings]
    shown = errors + warnings
    failed = errors or (warnings and not args.allow_warnings)
    checked = 'loading and rules' if len(steps) == 3 else 'loading (no architecture_test.gd)'
    if shown:
        shown = shown + ['Log: .nucleus/agent/check.log']
    return Report('FAIL' if failed else 'PASS',
                  f'{len(errors)} errors, {len(warnings)} warnings in {len(names)} files; {checked}',
                  shown, {'errors': errors, 'warnings': warnings, 'files': len(names),
                          'steps': [step[0] for step in steps]})
