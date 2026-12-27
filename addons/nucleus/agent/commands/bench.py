"""Frame times and memory of a scene, against the ones you kept before."""
import json
import os
import re

from kit import engine
from kit.report import Report

# What a change can make worse, and how it reads.
MEASURES = {'p50_ms': 'typical frame', 'p95_ms': 'slow frame (5 %)', 'worst_ms': 'worst frame',
            'load_ms': 'load', 'memory_mb': 'memory', 'video_mb': 'video memory',
            'draw_calls': 'draw calls', 'nodes': 'nodes'}
# One frame or one load alone is luck: these decide.
JUDGED = ('p50_ms', 'p95_ms', 'memory_mb', 'video_mb', 'draw_calls')


def register(parser):
    parser.add_argument('scene', nargs='?', default='', help='the main scene by default')
    parser.add_argument('--seconds', type=int, default=5, choices=range(1, 121), metavar='1-120')
    parser.add_argument('--size', default='1280x720', help='of the window')
    parser.add_argument('--save', action='store_true', help='keep this result to compare later')
    parser.add_argument('--tolerance', type=float, default=15.0, help='percent; 15 by default')


def main_scene(project):
    found = re.search(r'(?m)^run/main_scene="res://([^"]+)"', project.configuration())
    if not found:
        raise engine.KitError('name a scene: the project has no main scene with a path')
    return found[1]


def run(project, args):
    if not re.fullmatch(r'[1-9]\d{1,4}x[1-9]\d{1,4}', args.size):
        raise engine.KitError('--size is WIDTHxHEIGHT, such as 1280x720')
    path = engine.locate(project, os.environ)
    screen = engine.screen(os.environ, args.size)
    scene = engine.find_script(project, args.scene or main_scene(project), 'game', '.tscn')
    work = project.work()
    result = work / 'bench_last.json'
    result.unlink(missing_ok=True)
    done = engine.run(project, path, [
        '--disable-vsync', '-s', 'res://addons/nucleus/agent/godot/bench.gd', '--',
        f'--scene=res://{scene}', f'--seconds={args.seconds}', f'--result={result.as_posix()}'],
        args.seconds + 90, work / 'user_bench', screen)
    (work / 'bench.log').write_text(done.output, encoding='utf-8')
    if done.broken or not result.is_file():
        return Report('FAIL', f'{scene} could not be measured',
                      engine.problems(done.output)[:8] + ['Log: .nucleus/agent/bench.log'])
    now = json.loads(result.read_text(encoding='utf-8'))
    # Another card or window is another race.
    key = f'{scene} {args.size} {now["adapter"]}'
    kept_path = work / 'bench.json'
    try:
        kept = json.loads(kept_path.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        kept = {}
    before = kept.get(key)
    lines, worse = [], []
    for name, label in MEASURES.items():
        text = f'  {label}: {now[name]:g}{" ms" if name.endswith("_ms") else ""}' \
               f'{" MB" if name.endswith("_mb") else ""}'
        if before and before.get(name):
            change = 100 * (now[name] / before[name] - 1)
            text += f'  (before {before[name]:g}, {change:+.0f} %)'
            # Tiny numbers move a lot without meaning anything.
            if name in JUDGED and change > args.tolerance and now[name] - before[name] > 0.3:
                worse.append(label)
                text += '  WORSE'
        lines.append(text)
    if now['orphans']:
        lines.append(f'  nodes outside the tree: {now["orphans"]}')
    lines.append(f'On {now["adapter"]}, {args.size}, {now["frames"]} frames')
    if now['software']:
        lines.append('Drawn by the processor: says nothing about a real graphics card')
    if args.save:
        kept[key] = now
        kept_path.write_text(json.dumps(kept, indent=1), encoding='utf-8')
        lines.append('Kept to compare')
    elif not before:
        lines.append('Nothing to compare with yet: keep one with --save')
    what = 'worse: ' + ', '.join(worse) if worse else (
        'no worse than before' if before else 'measured, not compared')
    return Report('FAIL' if worse else 'PASS', f'{scene}: {what}', lines,
                  {'now': now, 'before': before, 'worse': worse})
