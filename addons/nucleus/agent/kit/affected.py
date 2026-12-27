"""Which suites a change is likely to break, read from the text of the project.

A file leans on the paths it names, the folders it lists and the classes it mentions. Two steps away
counts: further, everything leans on everything. It can miss something far, so the whole suite
decides before a merge. What it cannot place runs everything.
"""
from __future__ import annotations

from collections import Counter, deque
import hashlib
import re

from kit.project import SETTINGS, Project

READ = ('.gd', '.tscn', '.tres', '.gdshader', '.gdshaderinc')
# What no suite can notice.
UNSEEN = ('.md', '.uid', '.import', '.translation', '.txt')
STEPS = 2


def snapshot(project: Project) -> dict[str, str]:
    """A digest of every file that a suite could notice."""
    return {name: hashlib.sha1((project.root / name).read_bytes()).hexdigest()
            for name in project.files() if not name.endswith(UNSEEN) and name != SETTINGS}


class Graph:
    def __init__(self, project: Project, names: list[str], suites: list[str]):
        self.suites = suites
        self.folder = project.setting('suites').rstrip('/') + '/'
        self.known = set(names)
        self.wide = ('addons/', 'project.godot')
        texts = {name: (project.root / name).read_text(encoding='utf-8', errors='replace')
                 for name in names if name.endswith(READ) and not name.startswith('addons/')}
        classes = {}
        identifiers = {}
        for name, text in texts.items():
            declared = re.search(r'(?m)^class_name\s+(\w+)', text)
            if declared:
                classes[declared[1]] = name
            header = re.match(r'\[gd_\w+[^\]]*\buid="(uid://\w+)"', text)
            if header:
                identifiers[header[1]] = name
            side = project.root / (name + '.uid')
            if side.is_file():
                identifiers[side.read_text(encoding='utf-8').strip()] = name
        self.near = {name: self._names(name, text, classes, identifiers)
                     for name, text in texts.items()}
        # What most suites name inside the tests is the ground of all of them.
        self.tests = self.folder.split('/')[0] + '/'
        uses = Counter(n for suite in suites for n in self.near.get(self.folder + suite, ()))
        self.shared = {n for n, times in uses.items()
                       if n.startswith(self.tests) and times * 2 > len(suites)}

    def _names(self, name: str, text: str, classes: dict, identifiers: dict) -> set[str]:
        script = name.endswith('.gd')
        if script:
            text = re.sub(r'(?m)^\s*#.*$', '', text)
        near = set()
        for path in re.findall(r'res://([^"\'\s%]+)', text):
            if path in self.known:
                near.add(path)
            else:  # A folder, or the start of a path that is put together.
                near.update(other for other in self.known if other.startswith(path))
        near.update(identifiers[u] for u in re.findall(r'uid://\w+', text) if u in identifiers)
        if script:
            near.update(classes[word] for word in set(re.findall(r'\b[A-Z]\w+', text))
                        if word in classes)
        return {n for n in near if not n.startswith('addons/')} - {name}

    def _is_part(self, name: str, suite: str) -> bool:
        """Data, scenes and helpers of the tests are part of whoever uses them."""
        return name != suite and (name.endswith(('.tres', '.tscn')) or name.startswith(self.tests))

    def _distances(self, suite: str) -> dict[str, int]:
        """Steps to each file."""
        start = self.folder + suite
        seen = {start: 0}
        queue = deque([start])
        while queue:
            name = queue.popleft()
            # The shared base names what all suites use: it says nothing about one of them.
            if name in self.shared:
                continue
            step = seen[name] + (0 if self._is_part(name, start) else 1)
            for other in self.near.get(name, ()) if step <= STEPS else ():
                if step < seen.get(other, STEPS + 1):
                    seen[other] = step
                    # Nearest first, as in any 0-1 search.
                    (queue.appendleft if step == seen[name] else queue.append)(other)
        return seen

    def suites_for(self, changed: set[str]) -> tuple[list[str], list[str]]:
        """The suites next to the change, and the others that lean on it."""
        if any(n not in self.known or n in self.shared or n.startswith(self.wide) for n in changed):
            return [], self.suites
        nearest: dict[str, int] = {}
        placed: set[str] = set()
        for suite in self.suites:
            distances = self._distances(suite)
            steps = [distances[name] for name in changed if name in distances]
            if steps:
                nearest[suite] = min(steps)
            placed |= changed & distances.keys()
        if changed - placed:
            return [], self.suites
        return ([s for s, step in nearest.items() if step <= 1],
                [s for s, step in nearest.items() if step > 1])
