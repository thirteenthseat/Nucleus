"""Adapter of the Godot executable: nothing else in the kit starts it."""
from __future__ import annotations

from collections.abc import Mapping
from pathlib import Path
import shutil
import subprocess

from kit.errors import KitError
from kit.project import SETTINGS, Project

NAMES = ('godot', 'godot4', 'godot-4')
HOW = f'Set GODOT to the executable, or engine = "path" in {SETTINGS}'


def locate(project: Project, environ: Mapping[str, str]) -> Path:
    """GODOT first, then agent.toml, then the PATH. A wrong choice never falls through."""
    for origin, value in (('GODOT', environ.get('GODOT', '')),
                          (SETTINGS, project.settings.get('engine', ''))):
        if value:
            # Relative paths start at the project: the caller may be anywhere.
            path = project.root / Path(value).expanduser()
            if path.is_file():
                return path
            raise KitError(f'{origin} points to a missing file: {value}. {HOW}.')
    for name in NAMES:
        found = shutil.which(name, path=environ.get('PATH', ''))
        if found:
            return Path(found)
    raise KitError(f'Godot not found. {HOW}.')


def version(path: Path) -> str:
    try:
        done = subprocess.run([str(path), '--version'], capture_output=True, text=True,
                              encoding='utf-8', errors='replace', timeout=20,
                              stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired) as problem:
        raise KitError(f'{path} does not run: {type(problem).__name__}. {HOW}.') from problem
    lines = done.stdout.strip().splitlines()
    if done.returncode != 0 or not lines:
        raise KitError(f'{path} did not say its version. {HOW}.')
    return lines[-1]
