"""Finds the class that already owns a need. Offline and deterministic."""
from __future__ import annotations

from collections import Counter
from dataclasses import dataclass
import json
import math
from pathlib import Path
import re
import unicodedata

from kit.surface import ClassInfo, installed

WEIGHTS = {'name': 5.0, 'doc': 2.0, 'path': 1.5, 'members': 0.6, 'needs': 0.4}
STOP = set('''a an and are as at be by for from how in into is it its my of on or so that the this to
use when where who back best new good simple small whole game my your want need add make show de del el en la las lo los mi para por que se sin su un una y con al como'''.split())
# Below this share of the question, the best class is a coincidence.
ENOUGH = 0.4
# With a word that Nucleus never uses, the need is probably of the game.
ENOUGH_WITH_UNKNOWN = 0.5
WHOLE_NAME = 100.0


@dataclass
class Hit:
    info: ClassInfo
    score: float
    game_owns: str
    guide: str
    twin: str = ''


def plain(text: str) -> str:
    """Lower case, without accents."""
    return ''.join(c for c in unicodedata.normalize('NFD', text.lower())
                   if unicodedata.category(c) != 'Mn')


def stem(word: str) -> str:
    for ending in ('ing', 'es', 's', 'ed'):
        if word.endswith(ending) and len(word) - len(ending) >= 4:
            return word[:-len(ending)]
    return word


def tokens(text: str) -> list[str]:
    split = re.sub(r'([a-z0-9])([A-Z])', r'\1 \2', text)
    return [stem(w) for w in re.findall(r'[a-z0-9]+', plain(split)) if w not in STOP]


class Index:
    def __init__(self, addon: Path):
        data = Path(__file__).resolve().parents[1] / 'data'
        self.classes = installed(addon)
        self.routes = json.loads((data / 'routes.json').read_text(encoding='utf-8'))['routes']
        synonyms = json.loads((data / 'synonyms.json').read_text(encoding='utf-8'))
        # Spanish words are replaced; English ones keep their own meaning too.
        self.spanish = {plain(k): tokens(v) for k, v in synonyms['es'].items()}
        self.english = {stem(k): tokens(v) for k, v in synonyms['en'].items()}
        self.fields = {name: self._fields(info) for name, info in self.classes.items()}
        self.frequency = Counter(
            t for fields in self.fields.values() for t in set().union(*fields.values()))
        count = max(len(self.fields), 1)
        self.average = {key: max(sum(sum(f[key].values()) for f in self.fields.values()) / count, 1)
                        for key in WEIGHTS}

    def _route(self, info: ClassInfo) -> list[dict]:
        """Of the closest folder that has one."""
        folder = info.path.rpartition('/')[0]
        while folder:
            if folder in self.routes:
                return self.routes[folder]
            folder = folder.rpartition('/')[0]
        return []

    def _fields(self, info: ClassInfo) -> dict[str, Counter]:
        needs = ' '.join(route['need'] for route in self._route(info))
        members = ' '.join(key.partition(':')[2] for key in info.members)
        return {'name': Counter(tokens(info.name.removeprefix('Nucleus'))),
                'doc': Counter(tokens(info.doc)), 'path': Counter(tokens(info.path[:-3])),
                'members': Counter(tokens(members)), 'needs': Counter(tokens(needs))}

    def _rarity(self, token: str) -> float:
        seen = self.frequency[token]
        return math.log(1 + (len(self.fields) - seen + 0.5) / (seen + 0.5))

    def _question(self, query: str) -> list[dict[str, float]]:
        """One group of weighted tokens for each word of the query."""
        groups = []
        for word in re.findall(r'[a-z0-9]+', plain(re.sub(r'([a-z0-9])([A-Z])', r'\1 \2', query))):
            if word in self.spanish:
                groups.append(dict.fromkeys(self.spanish[word], 0.9))
            elif word not in STOP:
                group = dict.fromkeys(self.english.get(stem(word), []), 0.5)
                group[stem(word)] = 1.0
                groups.append(group)
        return groups

    def _strength(self, fields: dict[str, Counter], token: str) -> float:
        total = 0.0
        for key, weight in WEIGHTS.items():
            times = fields[key][token]
            if times:
                length = sum(fields[key].values()) / self.average[key]
                total += weight * times / (0.4 + 0.6 * length)
        return self._rarity(token) * total / (total + 1.5)

    def search(self, query: str, limit: int = 5, enough: float | None = None) -> list[Hit]:
        wanted = plain(query).replace(' ', '')
        for prefix in ('nucleus', ''):
            exact = [n for n, info in self.classes.items()
                     if prefix + wanted in (plain(n), plain(info.service))]
            if exact:
                break
        groups = self._question(query)
        if not groups:
            return []
        # What a word is worth if a class answers it; unknown words weigh the most.
        worth = [max(self._rarity(t) * w for t, w in group.items()) for group in groups]
        if enough is None:
            known = all(any(self.frequency[t] for t in group) for group in groups)
            enough = ENOUGH if known else ENOUGH_WITH_UNKNOWN
        scores = {}
        for name, fields in self.fields.items():
            parts = [sum(w * self._strength(fields, t) for t, w in group.items())
                     for group in groups]
            score = sum(parts)
            covered = sum(value for part, value in zip(parts, worth) if part)
            if name in exact:
                score += WHOLE_NAME
            elif not covered or covered < enough * sum(worth):
                continue
            scores[name] = score
        hits: list[Hit] = []
        by_family: dict[str, Hit] = {}
        for name in sorted(scores, key=lambda n: (-scores[n], n)):
            # The 2D and 3D versions of a piece are one answer.
            family = re.sub(r'[23]D', '', name)
            if family in by_family:
                by_family[family].twin = by_family[family].twin or name
                continue
            if len(hits) == limit:
                continue
            route = max(self._route(self.classes[name]), default={}, key=lambda r: len(
                set(tokens(r['need'])) & {t for group in groups for t in group}))
            by_family[family] = Hit(self.classes[name], round(scores[name], 2),
                                    route.get('game_owns', ''), route.get('guide', ''))
            hits.append(by_family[family])
        return hits
