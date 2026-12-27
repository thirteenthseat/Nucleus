"""Tests of the agent kit that ships with the addon. No engine needed."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / 'addons/nucleus'
BANK = Path(__file__).with_name('agent_find_bank.json')
sys.dont_write_bytecode = True
sys.path.insert(0, str(ADDON / 'agent'))
from kit import affected, engine, index, report, surface  # noqa: E402
from kit.errors import KitError  # noqa: E402
from kit.project import AUTOLOADS, Project  # noqa: E402

PROJECT = 'config_version=5\n[application]\nconfig/name="Probe"\n[autoload]\n' + ''.join(
    f'{name}="*res://addons/nucleus/{path}"\n' for name, path in AUTOLOADS.items())


class Game:
    """A temporary game with a real copy of the addon."""

    def __init__(self, profile='full', project=PROJECT):
        self.folder = tempfile.TemporaryDirectory(prefix='nucleus agente ñ ')
        self.root = Path(self.folder.name)
        self.addon = self.root / 'addons/nucleus'
        manifest = json.loads((ADDON / 'addon_manifest.json').read_text(encoding='utf-8'))
        for name in manifest['profiles'][profile]:
            target = self.addon / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ADDON / name, target)
        shutil.copyfile(ADDON / 'addon_manifest.json', self.addon / 'addon_manifest.json')
        if profile != 'full':
            (self.addon / 'installation_profile.json').write_text(json.dumps({'profile': profile}))
        (self.root / 'project.godot').write_text(project, encoding='utf-8')

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.folder.cleanup()

    def run(self, *args, **environ):
        env = {k: v for k, v in os.environ.items() if k != 'GODOT'} | environ
        return subprocess.run([sys.executable, str(self.addon / 'agent/nucleus.py'), *args],
                              cwd=tempfile.gettempdir(), env=env, capture_output=True, timeout=60)


class Report(unittest.TestCase):
    def test_long_output_is_cut_and_says_so(self):
        text = report.Report('PASS', 'many', [str(i) for i in range(100)]).render()
        self.assertLessEqual(len(text.splitlines()), 40)
        self.assertTrue(text.startswith('PASS  many\n'))
        self.assertIn('62 more', text)

    def test_exit_codes(self):
        self.assertEqual([report.Report(s, '').code for s in ('PASS', 'FAIL', 'ERROR')], [0, 1, 2])

    def test_json_keeps_everything(self):
        data = json.loads(report.Report('FAIL', 'x', ['a'] * 99, {'k': 'ñ'}).render(as_json=True))
        self.assertEqual((data['schema'], data['status'], len(data['lines']), data['data']['k']),
                         (1, 'FAIL', 99, 'ñ'))


class Surface(unittest.TestCase):
    def test_reads_base_doc_and_members(self):
        found = surface.parse('@tool\nclass_name NucleusX\nextends Node\n## What it\n## is for.\n\n'
                              'signal done(ok: bool)\n## Not the class.\n@export var a: int = 1\n'
                              'func go() -> void:\n\tpass\nfunc _hidden() -> void:\n\tpass\n')
        self.assertEqual((found.base, found.doc), ('Node', 'What it is for.'))
        self.assertEqual(list(found.members), ['signal:done', 'export:a', 'method:go'])

    def test_member_comment_is_not_the_class_doc(self):
        self.assertEqual(surface.parse('class_name NucleusX\nsignal a\n## Of b.\nvar b := 1\n').doc, '')


class Find(unittest.TestCase):
    def setUp(self):
        self.index = index.Index(ADDON)

    def found(self, part):
        """Share of questions with an accepted class, and of absent needs that say so."""
        cases = json.loads(BANK.read_text(encoding='utf-8'))[part]
        hits = {case['query']: {name for hit in self.index.search(case['query'])
                                for name in (hit.info.name, hit.twin)} for case in cases}
        present = [bool(hits[c['query']] & set(c['accept'])) for c in cases if c['accept']]
        absent = [not hits[c['query']] for c in cases if not c['accept']]
        return sum(present) / len(present), sum(absent) / max(len(absent), 1)

    def test_known_questions(self):
        self.assertGreaterEqual(self.found('tuning')[0], 0.94)

    def test_reserved_questions(self):
        """Words of agents at work, never used to tune. At first sight: 5 of 7 and then
        8 of 9, and 6 of 10 absent. The aim is 0.9: raise the floor when it improves."""
        present, absent = self.found('reserved')
        self.assertGreaterEqual(present, 0.8)
        self.assertGreaterEqual(absent, 0.6)

    def test_every_expected_class_exists(self):
        bank = json.loads(BANK.read_text(encoding='utf-8'))
        for case in bank['tuning'] + bank['reserved']:
            self.assertTrue(set(case['accept']) <= set(self.index.classes), case)

    def test_services_are_offered_by_their_global_name(self):
        for service, script in surface.SERVICES.items():
            hit = self.index.search(service)[0].info
            self.assertEqual((hit.service, hit.path), (service, script))
        with Game() as game:
            text = game.run('api', 'NucleusSave').stdout.decode()
            self.assertIn('call it as NucleusSave', text)

    def test_missing_capability_is_not_filled_with_doubtful_pieces(self):
        for query in ('card deck', 'quest log', 'xyzzy', '', '???'):
            self.assertEqual(self.index.search(query), [], query)

    def test_exact_class_comes_first(self):
        for query in ('NucleusCooldown', 'nucleuscooldown', 'Cooldown'):
            self.assertEqual(self.index.search(query)[0].info.name, 'NucleusCooldown')

    def test_two_dimensional_install_never_offers_absent_classes(self):
        with Game('2d') as game:
            done = game.run('find', 'first person camera look', '--json')
            for hit in json.loads(done.stdout)['data']['hits']:
                self.assertTrue((game.addon / hit['path']).is_file())
            self.assertNotIn(b'NucleusLookRig3D', done.stdout)

    def test_answer_is_small(self):
        with Game() as game:
            done = game.run('find', 'enemy waves')
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
            self.assertLess(len(done.stdout), 4096)
            self.assertIn(b'NucleusEncounter', done.stdout)
            self.assertEqual(game.run('find', 'card deck').returncode, 1)

    def test_old_windows_console(self):
        with Game() as game:
            done = game.run('find', 'vibración de cámara', PYTHONIOENCODING='cp437', PYTHONUTF8='0')
            self.assertEqual(done.returncode, 0, done.stderr)


class Api(unittest.TestCase):
    def test_shows_the_contract_and_a_real_use(self):
        with Game() as game:
            (game.root / 'game').mkdir()
            (game.root / 'game/hero.gd').write_text(
                'extends Node\n# NucleusCooldown in a comment\nvar dash := NucleusCooldown.new()\n')
            text = game.run('api', 'NucleusCooldown').stdout.decode()
            for expected in ('extends Node', 'manual_clock', 'func advance', 'game/hero.gd:3'):
                self.assertIn(expected, text)

    def test_unknown_class_suggests_real_ones(self):
        with Game() as game:
            done = game.run('api', 'NucleusCooldwn')
            self.assertEqual(done.returncode, 1)
            self.assertIn(b'NucleusCooldown', done.stdout)


class Engine(unittest.TestCase):
    def test_order_environment_file_path(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name in ('a', 'b'):
                (root / name).write_text('')
            project = Project(root, ADDON, {'engine': 'b'})
            self.assertEqual(engine.locate(project, {'GODOT': str(root / 'a')}), root / 'a')
            self.assertEqual(engine.locate(project, {}), root / 'b')
            with self.assertRaises(KitError):
                engine.locate(project, {'GODOT': str(root / 'gone')})
            with self.assertRaises(KitError):
                engine.locate(Project(root, ADDON, {}), {'PATH': ''})


class EngineOutput(unittest.TestCase):
    def test_problems_carry_their_place_once(self):
        text = ('WARNING: Integer division.\n     at: f (res://game/a.gd:4)\n' * 2
                + 'ERROR: Failed loading resource: res://b.tres.\n   at: x (core/io.cpp:3)\n')
        self.assertEqual(engine.problems(text), [
            'game/a.gd:4  WARNING: Integer division.',
            'ERROR: Failed loading resource: res://b.tres.'])

    def test_a_script_error_is_a_failure_with_code_zero(self):
        self.assertTrue(engine.Outcome(0, 'SCRIPT ERROR: Invalid call.', 1.0).broken)
        self.assertTrue(engine.Outcome(0, '', 1.0, timed_out=True).broken)
        self.assertFalse(engine.Outcome(0, 'ERROR: expected by a test', 1.0).broken)


    @unittest.skipIf(os.name == 'nt', 'The fake engine is a POSIX script')
    def test_the_limit_ends_children_too(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            fake = root / 'fake'
            fake.write_text('#!/bin/sh\nsleep 30 & echo $! > "$0.pid"\nwait\n')
            fake.chmod(0o755)
            done = engine.run(Project(root, ADDON, {}), fake, [], 1)
            self.assertTrue(done.timed_out)
            self.assertLess(done.seconds, 10)
            child = Path(f'/proc/{(root / "fake.pid").read_text().strip()}/stat')
            if child.exists():  # A container may leave it as a zombie.
                self.assertEqual(child.read_text().rsplit(')', 1)[1].split()[0], 'Z')


    def test_paths_never_leave_the_project(self):
        with Game() as game:
            (game.root / 'game').mkdir()
            (game.root / 'game/main.tscn').write_text('')
            (game.root.parent / 'nucleus_outside.tscn').write_text('')
            self.addCleanup((game.root.parent / 'nucleus_outside.tscn').unlink)
            project = Project(game.root, game.addon, {})
            for wanted in ('main', 'game/main.tscn', 'res://game/main.tscn'):
                self.assertEqual(engine.find_script(project, wanted, 'game', '.tscn'),
                                 'game/main.tscn')
            for wanted in ('../nucleus_outside.tscn', 'game/none.tscn', '/etc/passwd'):
                with self.assertRaises(KitError):
                    engine.find_script(project, wanted, 'game', '.tscn')


class NewGame(unittest.TestCase):
    def new(self, *args):
        return subprocess.run([sys.executable, str(ADDON / 'agent/nucleus.py'), 'new', *args],
                              capture_output=True, text=True, timeout=60)

    def test_copies_a_whole_game_and_never_overwrites(self):
        with tempfile.TemporaryDirectory(prefix='nucleus ñ ') as folder:
            target = Path(folder) / 'moon_garden'
            done = self.new(str(target), '--skip-checks')
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
            self.assertIn('(not checked)', done.stdout)
            self.assertIn('config/name="Moon Garden"',
                          (target / 'project.godot').read_text(encoding='utf-8'))
            guard = (target / 'tests/unit/architecture_test.gd').read_text(encoding='utf-8')
            self.assertIn('"res://game/arena/"', guard)
            self.assertTrue((target / '.gitignore').is_file())
            self.assertFalse((target / 'starter.json').exists())
            self.assertEqual(self.new(str(target), '--skip-checks').returncode, 2)

    def test_refuses_what_would_break_a_file(self):
        with tempfile.TemporaryDirectory() as folder:
            for extra in (['--name', 'a"b'], ['--name', 'a\\nb'], ['--template', 'none']):
                target = Path(folder) / 'x'
                self.assertEqual(self.new(str(target), '--skip-checks', *extra).returncode, 2)
                self.assertFalse(target.exists())
        self.assertEqual(self.new(str(ROOT / 'inside'), '--skip-checks').returncode, 2)


class Table(unittest.TestCase):
    def test_sums_up_numbers_flags_and_words(self):
        from commands.sim import table
        self.assertEqual(table([{'n': 1, 'ok': True, 'end': 'a'}, {'n': 3, 'ok': False, 'end': 'a'}]),
                         ['  n: 2.00  [1 to 3]', '  ok: 50 %', '  end: a x2'])


class Affected(unittest.TestCase):
    FILES = {
        'project.godot': '', 'addons/x/x.gd': 'class_name X\n',
        'tests/test_case.gd': 'extends RefCounted\nvar a: Loner\n',
        'tests/helper.gd': 'const C := preload("res://game/catalog.gd")\n',
        'tests/unit/card_test.gd': 'extends "res://tests/test_case.gd"\n'
                                   'const H := preload("res://tests/helper.gd")\n',
        'tests/unit/move_test.gd': 'extends "res://tests/test_case.gd"\nvar m := Motor.new()\n',
        'tests/unit/menu_test.gd': 'extends "res://tests/test_case.gd"\n'
                                   '# Motor in a comment\nvar s := load("uid://menu1")\n',
        'game/catalog.gd': 'const FOLDER := "res://game/cards/"\n',
        'game/cards/shield.tres': '[ext_resource path="res://game/effect.gd"]\n',
        'game/effect.gd': 'extends Resource\n', 'game/motor.gd': 'class_name Motor\n',
        'game/loner.gd': 'class_name Loner\n',
        'game/menu.tscn': '[gd_scene format=3 uid="uid://menu1"]\n',
        'game/words.csv': 'a,b\n', 'art/.gdignore': '', 'art/raw.gd': '', 'notes.md': '',
    }

    def graph(self, folder):
        root = Path(folder)
        for name, text in self.FILES.items():
            (root / name).parent.mkdir(parents=True, exist_ok=True)
            (root / name).write_text(text, encoding='utf-8')
        project = Project(root, root / 'addons/nucleus', {})
        self.names = sorted(affected.snapshot(project))
        suites = sorted(p.name for p in (root / 'tests/unit').iterdir())
        return affected.Graph(project, self.names, suites)

    def test_follows_classes_folders_data_helpers_and_identifiers(self):
        with tempfile.TemporaryDirectory() as folder:
            graph = self.graph(folder)
            self.assertEqual(graph.suites_for({'game/motor.gd'}), (['move_test.gd'], []))
            self.assertEqual(graph.suites_for({'game/menu.tscn'}), (['menu_test.gd'], []))
            self.assertEqual(graph.suites_for({'game/effect.gd'}), ([], ['card_test.gd']))
            self.assertNotIn('art/raw.gd', self.names)
            self.assertNotIn('notes.md', self.names)

    def test_what_it_cannot_place_runs_everything(self):
        with tempfile.TemporaryDirectory() as folder:
            graph = self.graph(folder)
            for name in ('game/words.csv', 'game/loner.gd', 'project.godot', 'addons/x/x.gd',
                         'tests/test_case.gd', 'game/deleted.gd'):
                self.assertEqual(graph.suites_for({name}), ([], graph.suites), name)


class Doctor(unittest.TestCase):
    def fake_engine(self, game, text):
        path = game.root / 'fake_godot.py'
        path.write_text(f'#!{sys.executable}\nprint("{text}")\n')
        path.chmod(0o755)
        return str(path)

    def checks(self, done):
        self.assertNotIn(b'Traceback', done.stderr)
        return {row['name']: row['status'] for row in json.loads(done.stdout)['data']['checks']}

    @unittest.skipIf(os.name == 'nt', 'The fake engine is a POSIX script')
    def test_healthy_game_and_wrong_engine(self):
        with Game() as game:
            good = self.fake_engine(game, '4.8.stable.official.6b1d9928d')
            done = game.run('doctor', '--json', GODOT=good)
            checks = self.checks(done)
            self.assertEqual((checks['engine'], checks['addon'], checks['autoloads']),
                             ('ok', 'ok', 'ok'))
            self.assertEqual(done.returncode, 0, done.stdout)
            old = self.fake_engine(game, '4.7.stable.official.0')
            done = game.run('doctor', '--json', GODOT=old)
            self.assertEqual((done.returncode, self.checks(done)['engine']), (1, 'fail'))

    def test_problems_are_named(self):
        with Game(project='config_version=5\n') as game:
            (game.addon / 'plugin.gd').write_text('changed')
            (game.addon / 'mine.gd').write_text('extends Node')
            (game.addon / 'agent/.gdignore').unlink()
            (game.root / 'tests').mkdir()
            (game.root / 'export_presets.cfg').write_text(
                '[preset.0]\nname="Web"\nexport_filter="all_resources"\nexclude_filter=""\n'
                '[preset.0.options]\n')
            done = game.run('doctor', '--json', GODOT='/nowhere/godot')
            checks = self.checks(done)
            self.assertEqual(done.returncode, 1)
            self.assertEqual({k: checks[k] for k in ('engine', 'addon', 'isolation', 'autoloads')},
                             dict.fromkeys(('engine', 'addon', 'isolation', 'autoloads'), 'fail'))
            self.assertEqual(checks['export'], 'warn')
            text = game.run('doctor', GODOT='/nowhere/godot').stdout.decode()
            self.assertIn('mine.gd', text)
            self.assertIn('Web', text)


class Entry(unittest.TestCase):
    def test_leaves_no_bytecode_in_the_addon(self):
        with Game() as game:
            game.run('find', 'inventory')
            self.assertEqual(list(game.addon.rglob('__pycache__')), [])

    def test_broken_settings_are_an_error_without_traceback(self):
        with Game() as game:
            for text in ('engine = ', 'engine = 3', 'motor = "x"'):
                (game.root / 'agent.toml').write_text(text)
                done = game.run('doctor')
                self.assertEqual(done.returncode, 2, text)
                self.assertTrue(done.stdout.startswith(b'ERROR  agent.toml'), done.stdout)
                self.assertEqual(done.stderr, b'')

    def test_usage_errors_exit_with_two(self):
        with Game() as game:
            self.assertEqual(game.run('nope').returncode, 2)
            self.assertEqual(game.run().returncode, 2)


if __name__ == '__main__':
    unittest.main()
