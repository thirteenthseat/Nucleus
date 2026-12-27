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
from kit import engine, index, report, surface  # noqa: E402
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
        """Words of agents at work, never used to tune. First result: 5 of 7, and 2 of 3 absent.
        The aim is 0.9: raise the floor when it improves, never lower it."""
        present, absent = self.found('reserved')
        self.assertGreaterEqual(present, 0.7)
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
