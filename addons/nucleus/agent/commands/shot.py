"""Plays a walkthrough in a real window and gathers its pictures in one sheet."""
import os
import re

from kit import engine
from kit.report import Report

FOLDER = 'tests/walkthrough'


def register(parser):
    parser.add_argument('walkthrough', nargs='?', default='main_walkthrough',
                        help=f'a scene, or its name in {FOLDER}')
    parser.add_argument('--size', default='1280x720', help='of the window')
    parser.add_argument('--seconds', type=int, default=150, help='limit')


def run(project, args):
    if not re.fullmatch(r'[1-9]\d{1,4}x[1-9]\d{1,4}', args.size):
        raise engine.KitError('--size is WIDTHxHEIGHT, such as 1280x720')
    path = engine.locate(project, os.environ)
    screen = engine.screen(os.environ, args.size)
    scene = engine.find_script(project, args.walkthrough, FOLDER, '.tscn')
    work = project.work()
    folder = work / 'shots' / scene.rpartition('/')[2].removesuffix('.tscn')
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob('*.png'):
        old.unlink()
    done = engine.run(project, path, ['res://' + scene, '--', f'--out={folder.as_posix()}'],
                      args.seconds, work / 'user_shot', screen)
    log = done.output
    pictures = sorted(folder.glob('*.png'))
    lines = [f'FAIL  {what}' for what in re.findall(r'(?m)^FAIL  (.+)$', done.output)]
    lines += [p for p in engine.problems(done.output) if 'SCRIPT ERROR' in p or 'SHADER' in p]
    if done.timed_out:
        lines.append(f'did not finish in {args.seconds} s')
    sheet, blank = '', []
    if pictures:
        joined = engine.run(project, path, ['-s', 'res://addons/nucleus/agent/godot/sheet.gd', '--',
                                            f'--folder={folder.as_posix()}'], 60, work / 'user_shot')
        log += joined.output
        blank = re.findall(r'(?m)^BLANK (.+)$', joined.output)
        lines += [f'{name} has a single colour: nothing was drawn' for name in blank]
        if (folder / 'sheet.png').is_file():
            sheet = (folder / 'sheet.png').relative_to(project.root).as_posix()
    else:
        lines.append('it saved no picture: call capture() in play()')
    (work / 'shot.log').write_text(log, encoding='utf-8')
    failed = bool(lines) or done.code != 0
    if failed:
        lines.append('Log: .nucleus/agent/shot.log')
    if sheet:
        lines += [f'Look at: {sheet}', 'Pictures: ' + ', '.join(p.name for p in pictures)]
    checks = len(re.findall(r'(?m)^(?:ok    |FAIL  )', done.output))
    return Report('FAIL' if failed else 'PASS',
                  f'{scene}: {len(pictures)} pictures, {checks} checks, {done.seconds:.1f} s', lines,
                  {'sheet': sheet, 'blank': blank, 'checks': checks,
                   'pictures': [p.relative_to(project.root).as_posix() for p in pictures]})
