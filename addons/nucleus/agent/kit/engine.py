"""Adapter of the Godot executable: nothing else in the kit starts it."""
from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

from kit.errors import KitError
from kit.project import SETTINGS, Project

NAMES = ('godot', 'godot4', 'godot-4')
HOW = f'Set GODOT to the executable, or engine = "path" in {SETTINGS}'


def locate(project: Project, environ: Mapping[str, str]) -> Path:
    """GODOT first, then agent.toml, then the PATH. A wrong choice never falls through."""
    for origin, value in (('GODOT', environ.get('GODOT', '')),
                          (SETTINGS, project.setting('engine'))):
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


# The engine reports these and may still leave with code 0.
BROKEN = ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:', 'SHADER ERROR:')


@dataclass
class Outcome:
    code: int
    output: str
    seconds: float
    timed_out: bool = False

    @property
    def broken(self) -> bool:
        return self.timed_out or any(mark in self.output for mark in BROKEN)


def _stop(process: subprocess.Popen) -> None:
    """Ends what this call started, children too: the Windows console build starts another."""
    if os.name == 'nt':
        subprocess.run(['taskkill', '/F', '/T', '/PID', str(process.pid)], capture_output=True)
    else:
        os.killpg(process.pid, signal.SIGKILL)
    process.kill()


def run(project: Project, path: Path, flags: list[str], seconds: int,
        user_data: Path | None = None) -> Outcome:
    """Runs the project without a window. `user_data` keeps saves apart from the player's."""
    environ = dict(os.environ)
    if user_data is not None:
        user_data.mkdir(parents=True, exist_ok=True)
        # Where each system keeps user://
        for name in ('XDG_DATA_HOME', 'APPDATA') + (('HOME',) if sys.platform == 'darwin' else ()):
            environ[name] = str(user_data)
    started = time.monotonic()
    command = [str(path), '--headless', '--path', str(project.root), *flags]
    try:
        # A file and not a pipe: a grandchild that keeps a pipe open would outlive the limit.
        with tempfile.TemporaryFile() as output:
            timed_out = False
            with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=output,
                                  stderr=subprocess.STDOUT, env=environ,
                                  start_new_session=os.name != 'nt') as process:
                try:
                    process.wait(timeout=seconds)
                except subprocess.TimeoutExpired:
                    timed_out = True
                    _stop(process)
            output.seek(0)
            text = output.read().decode('utf-8', errors='replace')
    except OSError as problem:
        raise KitError(f'{path} does not run: {type(problem).__name__}. {HOW}.') from problem
    # Colours are for people at a terminal.
    text = re.sub(r'\x1b\[[0-9;]*m', '', text).replace('\r\n', '\n')
    return Outcome(process.returncode, text, time.monotonic() - started, timed_out)


def problems(output: str) -> list[str]:
    """Errors and warnings of the engine, each once, with the place in the project."""
    found: dict[str, None] = {}
    lines = output.splitlines()
    for number, line in enumerate(lines):
        match = re.match(r'\s*((?:SCRIPT |SHADER |USER )?(?:ERROR|WARNING)): (.*)', line)
        if not match:
            continue
        place = ''
        for following in lines[number + 1:number + 4]:
            if re.match(r'\s*(?:\w+ )?(?:ERROR|WARNING): ', following):
                break
            where = re.search(r'\((res://[^)]+)\)', following)
            if where:
                place = where[1].removeprefix('res://') + '  '
                break
        found[f'{place}{match[1]}: {match[2]}'] = None
    return list(found)
