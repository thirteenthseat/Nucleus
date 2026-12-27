"""The game that this copy of the addon belongs to."""
from __future__ import annotations

from dataclasses import dataclass, field
import os
from pathlib import Path
import re
import tomllib

from kit.errors import KitError

SETTINGS = 'agent.toml'
# What a game may set, and what it means when it does not.
KNOWN_SETTINGS = {'engine': '', 'suites': 'tests/unit', 'runner': 'tests/test_runner.tscn'}
AUTOLOADS = {
    'NucleusApp': 'core/application/application.gd',
    'NucleusSettings': 'core/settings/settings.tscn',
    'NucleusInput': 'core/input/input_service.gd',
    'NucleusAudio': 'core/audio/audio.tscn',
    'NucleusSave': 'core/save/save.tscn',
    'NucleusSceneFlow': 'core/scene_flow/scene_flow_service.gd',
}
# Folders that hold no source of the game.
OUTSIDE = {'addons', '.godot', '.git', '.nucleus', '.ci', 'build', 'dist'}


@dataclass
class Project:
    root: Path
    addon: Path
    settings: dict = field(default_factory=dict)

    @classmethod
    def locate(cls) -> Project:
        """From where this file is installed, never from the current folder."""
        addon = Path(__file__).resolve().parents[2]
        root = addon.parents[1]
        if not (root / 'project.godot').is_file():
            raise KitError(f'no project.godot in {root}. Install the addon in addons/nucleus.')
        return cls(root, addon, cls._read_settings(root / SETTINGS))

    @staticmethod
    def _read_settings(path: Path) -> dict:
        if not path.is_file():
            return {}
        try:
            settings = tomllib.loads(path.read_text(encoding='utf-8'))
        except (tomllib.TOMLDecodeError, UnicodeDecodeError) as problem:
            raise KitError(f'{SETTINGS} is not valid TOML: {problem}') from problem
        for key, value in settings.items():
            if key not in KNOWN_SETTINGS:
                raise KitError(f'{SETTINGS} has an unknown setting "{key}". '
                               f'Known: {", ".join(KNOWN_SETTINGS)}')
            if not isinstance(value, str):
                raise KitError(f'{SETTINGS}: "{key}" must be text')
        return settings

    def setting(self, name: str) -> str:
        return self.settings.get(name, KNOWN_SETTINGS[name])

    def work(self) -> Path:
        """Folder for logs and records, shared with the addon manager and ignored by Godot."""
        folder = self.root / '.nucleus'
        (folder / 'agent').mkdir(parents=True, exist_ok=True)
        (folder / '.gdignore').touch()
        ignored = folder / 'agent/.gitignore'
        if not ignored.exists():
            ignored.write_text('*\n', encoding='utf-8')
        return folder / 'agent'

    def files(self) -> list[str]:
        """Every source file that Godot can see, from the root of the project."""
        found = []
        for folder, folders, names in os.walk(self.root):
            here = Path(folder)
            # Not even its subfolders exist for the engine.
            if '.gdignore' in names:
                folders.clear()
                continue
            folders[:] = sorted(name for name in folders if not name.startswith('.'))
            if here == self.root:
                folders[:] = [name for name in folders if name not in OUTSIDE - {'addons'}]
            found += [(here / name).relative_to(self.root).as_posix() for name in sorted(names)]
        return found

    def configuration(self) -> str:
        return (self.root / 'project.godot').read_text(encoding='utf-8', errors='replace')

    def scripts(self) -> list[Path]:
        """GDScript of the game, without addons or generated folders."""
        found = []
        for child in sorted(self.root.iterdir()):
            if child.name in OUTSIDE or child.is_symlink():
                continue
            if child.is_dir():
                found += sorted(child.rglob('*.gd'))
            elif child.suffix == '.gd':
                found.append(child)
        return found

    def uses(self, name: str, limit: int = 3) -> list[str]:
        """Places where the game names a class, comments aside."""
        places = []
        pattern = re.compile(rf'\b{re.escape(name)}\b')
        for path in self.scripts():
            text = path.read_text(encoding='utf-8', errors='replace')
            if name not in text:
                continue
            for number, line in enumerate(text.splitlines(), 1):
                if pattern.search(line.split('#', 1)[0]):
                    places.append(f'{path.relative_to(self.root).as_posix()}:{number}')
                    break
            if len(places) == limit:
                break
        return places
