"""Creates a playable game with Nucleus and checks it. Only from the Nucleus repository."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

from kit import engine
from kit.errors import KitError
from kit.project import SETTINGS
from kit.report import Report

FILE = 'starter.json'
WHERE = 'WHERE.md'
MARKED = {'.gd', '.tscn', '.godot', '.md', '.cfg', '.json', '.po', '.tres'}


def register(parser):
    parser.add_argument('folder', help='where the game goes: new or empty')
    parser.add_argument('--template', default='action_2d')
    parser.add_argument('--name', default='', help='of the game; the folder by default')
    parser.add_argument('--skip-checks', action='store_true', help='only copy')


def fill(text, marks):
    for mark, value in marks.items():
        text = text.replace('{{' + mark + '}}', value)
    return text


def array(names):
    return 'Array[String] = [' + ''.join(f'\n\t"{n}",' for n in names) + ('\n]' if names else ']')


def copy(source, target, marks, skip=()):
    for path in sorted(p for p in source.rglob('*') if p.is_file()):
        name = path.relative_to(source).as_posix()
        if name in skip:
            continue
        place = target / name
        place.parent.mkdir(parents=True, exist_ok=True)
        if path.suffix in MARKED:
            place.write_text(fill(path.read_text(encoding='utf-8'), marks), encoding='utf-8',
                             newline='\n')
        else:
            shutil.copyfile(path, place)


def run(project, args):
    templates = project.root / 'templates'
    kit = templates / 'game_kit'
    starters = {p.parent.name: p.parent for p in sorted((templates / 'starters').glob('*/' + FILE))}
    if not starters or not kit.is_dir():
        raise KitError('new needs the Nucleus repository, which has the templates. In a game that '
                       'already exists, nothing is missing')
    if args.template not in starters:
        raise KitError(f'no template "{args.template}". There is: {", ".join(starters)}')
    target = Path(args.folder).expanduser().resolve()
    if target.exists() and (not target.is_dir() or any(target.iterdir())):
        raise KitError(f'{target} is not empty, and nothing is ever overwritten')
    if target.is_relative_to(project.root):
        raise KitError('the game cannot live inside the Nucleus repository')
    name = args.name or target.name.replace('_', ' ').replace('-', ' ').strip().title()
    if not re.fullmatch(r'[^"\\\n{}\[\]]{1,60}', name):
        raise KitError('the name has up to 60 characters, without quotes, brackets or backslashes')
    # Before copying: without an engine nothing could be proved.
    path = None if args.skip_checks else engine.locate(project, os.environ)

    source = starters[args.template]
    starter = json.loads((source / FILE).read_text(encoding='utf-8'))
    manifest = json.loads((project.addon / 'addon_manifest.json').read_text(encoding='utf-8'))
    try:
        nucleus = Path(os.path.relpath(project.root, target)).as_posix()
    except ValueError:  # Another drive on Windows.
        nucleus = project.root.as_posix()
    marks = {'GAME': name, 'GODOT': manifest['godot'], 'NUCLEUS': nucleus}
    for file in [*manifest['files'], 'addon_manifest.json']:
        place = target / 'addons/nucleus' / file
        place.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project.addon / file, place)
    copy(kit, target, marks)
    copy(source, target, marks, skip={FILE, WHERE, *starter.get('renamed', {})})
    for old, new in starter.get('renamed', {}).items():
        shutil.copyfile(source / old, target / new)

    guard = target / 'tests/unit/architecture_test.gd'
    text = guard.read_text(encoding='utf-8')
    for constant, key in (('RULE_PATHS', 'rule_paths'), ('VIEW_FILES', 'view_files')):
        empty = f'const {constant}: Array[String] = []'
        assert empty in text, constant
        text = text.replace(empty, f'const {constant}: ' + array(starter.get(key, [])))
    guard.write_text(text, encoding='utf-8', newline='\n')
    agents = target / 'AGENTS.md'
    text = agents.read_text(encoding='utf-8')
    text = re.sub(r'TODO: one sentence.*?fun\.', lambda _: starter['summary'], text, flags=re.S)
    where = fill((source / WHERE).read_text(encoding='utf-8'), marks)
    assert '## Conventions' in text
    agents.write_text(text.replace('## Conventions', where + '\n## Conventions', 1),
                      encoding='utf-8', newline='\n')

    lines, results, failed = [], [], False
    environ = os.environ if path is None else dict(os.environ, GODOT=str(path.resolve()))
    for flags in [] if path is None else starter['checks']:
        done = subprocess.run([sys.executable, str(target / 'addons/nucleus/agent/nucleus.py'),
                               *flags, '--json'], env=environ, capture_output=True, text=True,
                              encoding='utf-8', stdin=subprocess.DEVNULL)
        try:
            result = json.loads(done.stdout)
        except ValueError:
            result = {'status': 'ERROR', 'summary': done.stderr[-300:], 'lines': []}
        results.append({'command': flags, **result})
        lines.append(f'{result["status"]}  {" ".join(flags)}: {result["summary"]}')
        if result['status'] != 'PASS':
            failed = True
            lines += ['  ' + line for line in result['lines'][:6]]
        elif result.get('data', {}).get('sheet'):
            lines.append(f'  Look at: {(target / result["data"]["sheet"]).as_posix()}')
    if path is not None:
        found = os.environ.get('GODOT', '') or project.setting('engine')
        if found and not (target / SETTINGS).exists():
            lines.append(f'To avoid GODOT every time, write engine = "..." in {SETTINGS}')
    lines.append(f'Next: read {(target / "AGENTS.md").as_posix()} and complete its TODO')
    return Report('FAIL' if failed else 'PASS', f'{name}, from {args.template}, in {target}'
                  + (' (not checked)' if path is None else ''), lines,
                  {'folder': str(target), 'template': args.template, 'checks': results})
