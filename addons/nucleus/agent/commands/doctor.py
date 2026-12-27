"""Is this game ready to work with? Each problem comes with its fix."""
import configparser
import hashlib
import json
import os
import re
import shutil
import sys

from kit import engine
from kit.errors import KitError
from kit.project import AUTOLOADS
from kit.report import Report

GENERATED = {'addon_manifest.json', 'RELEASE_MANIFEST.json', 'installation_profile.json'}


def register(parser):
    pass


def check_addon(project):
    try:
        manifest = json.loads((project.addon / 'addon_manifest.json').read_text(encoding='utf-8'))
        marker = project.addon / 'installation_profile.json'
        profile = (json.loads(marker.read_text(encoding='utf-8')).get('profile', 'full')
                   if marker.is_file() else 'full')
        expected = manifest['profiles'][profile]
        files = manifest['files']
    except (OSError, ValueError, KeyError, AttributeError) as problem:
        return 'fail', f'unreadable inventory: {type(problem).__name__}', 'Install the addon again'
    missing, changed = [], []
    for name in expected:
        path = project.addon / name
        if not path.is_file():
            missing.append(name)
        elif hashlib.sha256(path.read_bytes()).hexdigest() != files[name]['sha256']:
            changed.append(name)
    known = set(expected) | GENERATED
    extra = [name for path in sorted(project.addon.rglob('*')) if path.is_file()
             and (name := path.relative_to(project.addon).as_posix()) not in known
             and path.suffix != '.import']
    problems = [f'{len(names)} {what} ({", ".join(names[:3])}{"..." if len(names) > 3 else ""})'
                for what, names in (('missing', missing), ('changed', changed), ('unknown', extra))
                if names]
    detail = f'{manifest.get("version")}, profile {profile}'
    if problems:
        return ('fail', f'{detail}: ' + '; '.join(problems),
                'Updates stay blocked until the folder matches its release: move your changes out')
    return 'ok', detail, ''


def check_isolation(project):
    if (project.addon / 'agent/.gdignore').is_file():
        return 'ok', 'the kit stays out of the editor and of exports', ''
    return ('fail', 'addons/nucleus/agent/.gdignore is missing',
            'Create that empty file, or the kit would be exported with the game')


def check_engine(project):
    line = re.search(r'"godot"\s*:\s*"([\d.]+)"',
                     (project.addon / 'addon_manifest.json').read_text(encoding='utf-8'))
    wanted = line[1] if line else ''
    try:
        path = engine.locate(project, os.environ)
        found = engine.version(path)
    except KitError as problem:
        return 'fail', str(problem), 'Without Godot nothing can be checked'
    if wanted and not re.match(re.escape(wanted) + r'\b', found):
        return 'fail', f'{found} at {path}', f'This Nucleus needs Godot {wanted}'
    return 'ok', f'{found} at {path}', ''


def check_autoloads(project):
    text = project.configuration()
    wrong = [name for name, path in AUTOLOADS.items() if not re.search(
        rf'(?m)^{name}="\*(?:uid://\w+|res://addons/nucleus/{re.escape(path)})"', text)]
    if wrong:
        return ('fail', 'missing or replaced: ' + ', '.join(wrong),
                'Enable Nucleus in Project Settings > Plugins')
    return 'ok', 'the six services', ''


def check_plugin(project):
    if 'res://addons/nucleus/plugin.cfg' in project.configuration():
        return 'ok', 'enabled', ''
    return 'warn', 'not enabled', 'Without it the Nucleus dock cannot manage updates or profiles'


def check_display(_project):
    if sys.platform in ('win32', 'darwin') or os.environ.get('DISPLAY') \
            or os.environ.get('WAYLAND_DISPLAY'):
        return 'ok', 'windows can open', ''
    if shutil.which('xvfb-run'):
        return 'ok', 'virtual, through xvfb-run', ''
    return 'warn', 'none', 'Pictures need a display: install xvfb'


def check_export(project):
    path = project.root / 'export_presets.cfg'
    if not path.is_file() or not (project.root / 'tests').is_dir():
        return 'ok', 'nothing to review', ''
    presets = configparser.RawConfigParser(strict=False)
    try:
        presets.read_string(path.read_text(encoding='utf-8'))
    except (configparser.Error, UnicodeDecodeError) as problem:
        return 'warn', f'export_presets.cfg could not be read: {type(problem).__name__}', ''
    leaking = [presets[s].get('name', s).strip('"') for s in presets.sections()
               if re.fullmatch(r'preset\.\d+', s)
               and presets[s].get('export_filter', '').strip('"') in ('all_resources', 'exclude')
               and 'tests/' not in presets[s].get('exclude_filter', '')]
    if leaking:
        return ('warn', 'tests/ travels in: ' + ', '.join(leaking),
                'Add tests/* to "Filters to exclude files" of those presets')
    return 'ok', 'tests/ stays out', ''


CHECKS = {'engine': check_engine, 'addon': check_addon, 'isolation': check_isolation,
          'autoloads': check_autoloads, 'plugin': check_plugin, 'display': check_display,
          'export': check_export}


def run(project, args):
    rows = []
    lines = []
    for name, check in CHECKS.items():
        status, detail, fix = check(project)
        rows.append({'name': name, 'status': status, 'detail': detail, 'fix': fix})
        lines.append(f'{status:<5} {name:<10} {detail}')
        if fix:
            lines.append(f'      fix: {fix}')
    failed = sum(row['status'] == 'fail' for row in rows)
    warned = sum(row['status'] == 'warn' for row in rows)
    return Report('FAIL' if failed else 'PASS',
                  f'{failed} problems, {warned} warnings, {len(rows)} checks', lines,
                  {'checks': rows})
