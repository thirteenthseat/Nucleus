"""Which class of Nucleus already owns a need."""
from kit.index import Index
from kit.report import Report

GUIDES = 'https://github.com/thirteenthseat/Nucleus/blob/main/'


def register(parser):
    parser.add_argument('need', nargs='+', help='what the game needs, in English or Spanish')
    parser.add_argument('--limit', type=int, default=5, choices=range(1, 11), metavar='1-10')


def run(project, args):
    need = ' '.join(args.need)
    index = Index(project.addon)
    hits = index.search(need, args.limit)
    if not hits:
        leads = [hit.info.name for hit in index.search(need, 4, enough=0.0)]
        partly = [f'They only match part of it: {", ".join(leads)}'] if leads else []
        return Report('FAIL', f'no clear Nucleus piece for "{need}"', partly + [
            'Try the mechanism instead of the theme: "timer", "stack of screens", "weighted random".',
            'Then look in Godot itself. If neither has it, it belongs to the game.'],
                      {'hits': [], 'leads': leads})
    lines = []
    for hit in hits:
        # A class without a description still says something with its members.
        purpose = hit.info.doc or 'Members: ' + ', '.join(
            key.partition(':')[2] for key in hit.info.members)
        purpose = purpose if len(purpose) <= 180 else purpose[:177] + '...'
        twin = f' (also {hit.twin})' if hit.twin else ''
        if hit.info.service:
            twin += f' (global: {hit.info.service})'
        lines += [f'{hit.info.name}{twin}  extends {hit.info.base}  {hit.info.path}',
                  f'  {purpose}']
    top = hits[0]
    if top.game_owns:
        lines.append(f'The game keeps: {top.game_owns}')
    if top.guide:
        lines.append(f'Guide: {GUIDES}{top.guide}')
    lines.append(f'Next: api {top.info.name}')
    return Report('PASS', f'{len(hits)} pieces for "{need}", best first', lines, {'hits': [
        {'class': h.info.name, 'base': h.info.base, 'twin': h.twin, 'service': h.info.service, 'path': h.info.path,
         'doc': h.info.doc, 'score': h.score, 'game_owns': h.game_owns, 'guide': h.guide} for h in hits]})
