"""The public contract of a class, read from the installed source."""
import difflib

from kit.report import Report
from kit.surface import installed

ORDER = ('export', 'signal', 'method')


def register(parser):
    parser.add_argument('name', help='class name, with or without the Nucleus prefix')


def run(project, args):
    classes = installed(project.addon)
    folded = {name.lower(): name for name in classes}
    wanted = args.name.lower()
    folded |= {info.service.lower(): info.name for info in classes.values() if info.service}
    name = folded.get(wanted) or folded.get('nucleus' + wanted)
    if name is None:
        close = difflib.get_close_matches(wanted, folded, 5) or difflib.get_close_matches(
            'nucleus' + wanted, folded, 5)
        return Report('FAIL', f'{args.name} is not in this copy of Nucleus',
                      ['Did you mean: ' + ', '.join(folded[c] for c in close)] if close else
                      ['Look for the need with: find "<need>"'], {'close': [folded[c] for c in close]})
    info = classes[name]
    lines = [info.doc] if info.doc else []
    if info.service:
        lines.append(f'Always loaded: call it as {info.service}')
    uses = project.uses(info.service or name)
    lines.append('Used in: ' + (', '.join(uses) if uses else 'nowhere in this game yet'))
    if info.base in classes:
        lines.append(f'Inherits the contract of {info.base}: api {info.base}')
    for kind in ORDER:
        lines += [text for key, text in info.members.items() if key.startswith(kind + ':')]
    return Report('PASS', f'{name} extends {info.base}  addons/nucleus/{info.path}', lines,
                  {'class': name, 'base': info.base, 'path': info.path, 'doc': info.doc,
                   'members': info.members, 'uses': uses})
