"""Plays many seeded games without a window and sums them up."""
import json
import os

from kit import engine
from kit.report import Report

FOLDER = 'tests/sim'


def register(parser):
    parser.add_argument('simulation', help=f'a script, or its name in {FOLDER}')
    parser.add_argument('--games', type=int, default=20, help='for each strategy')
    parser.add_argument('--seed', type=int, default=1, help='of the first game')
    parser.add_argument('--seconds', type=int, default=300, help='limit')


def table(rows):
    """Mean and range of each number; share of each flag; tally of each word."""
    lines = []
    for key in dict.fromkeys(key for row in rows for key in row):
        values = [row[key] for row in rows if key in row]
        if all(isinstance(v, bool) for v in values):
            text = f'{100 * sum(values) / len(values):.0f} %'
        elif all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in values):
            text = f'{sum(values) / len(values):.2f}  [{min(values):g} to {max(values):g}]'
        else:
            words = [str(v) for v in values]
            common = sorted(set(words), key=lambda w: (-words.count(w), w))[:5]
            text = ', '.join(f'{w} x{words.count(w)}' for w in common)
        lines.append(f'  {key}: {text}')
    return lines


def run(project, args):
    if args.games < 1:
        raise engine.KitError('--games starts at 1')
    path = engine.locate(project, os.environ)
    script = engine.find_script(project, args.simulation, FOLDER, '.gd')
    work = project.work()
    result = work / 'sim.json'
    result.unlink(missing_ok=True)
    done = engine.run(project, path, [
        '--fixed-fps', '60', '-s', 'res://addons/nucleus/agent/godot/simulate.gd', '--',
        f'--script=res://{script}', f'--games={args.games}', f'--seed={args.seed}',
        f'--result={result.as_posix()}'], args.seconds, work / 'user_sim')
    (work / 'sim.log').write_text(done.output, encoding='utf-8')
    lines = [p for p in engine.problems(done.output) if 'SCRIPT ERROR' in p]
    if done.timed_out:
        lines.append(f'did not finish in {args.seconds} s: try fewer --games')
    if not result.is_file():
        lines += [p for p in engine.problems(done.output) if p not in lines][:5]
        return Report('FAIL', f'{script} did not finish its games',
                      lines + ['It needs func play(game_seed: int, strategy: StringName) -> '
                               'Dictionary', 'Log: .nucleus/agent/sim.log'])
    data = json.loads(result.read_text(encoding='utf-8'))
    lines += [f'the seed {args.seed} gave another game the second time'
              f'{f" ({name})" if name else ""}: something does not come from the seed' for name in data['changed']]
    lines += [f'{name} {what}'.strip() for name, what in data['wrong']]
    failed = bool(lines) or done.broken
    for name, rows in data['games'].items():
        lines.append(f'{name}, {len(rows)} games' if name else f'{len(rows)} games')
        lines += table(rows)
    lines.append('Every game: .nucleus/agent/sim.json')
    return Report('FAIL' if failed else 'PASS',
                  f'{script}: {sum(map(len, data["games"].values()))} games from seed {args.seed}, '
                  f'{done.seconds:.1f} s', lines, data)
