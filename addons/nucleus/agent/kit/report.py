"""What every command answers: a verdict first, few lines, or JSON."""
from __future__ import annotations

from dataclasses import dataclass, field
import json

MAX_LINES = 40
CODES = {'PASS': 0, 'FAIL': 1, 'ERROR': 2}


@dataclass
class Report:
    status: str
    summary: str
    lines: list[str] = field(default_factory=list)
    data: dict = field(default_factory=dict)

    @property
    def code(self) -> int:
        return CODES[self.status]

    def render(self, as_json: bool = False) -> str:
        if as_json:
            return json.dumps({'schema': 1, 'status': self.status, 'summary': self.summary,
                               'lines': self.lines, 'data': self.data})  # ASCII: any console
        shown = self.lines
        if len(shown) > MAX_LINES - 1:
            kept = MAX_LINES - 2
            shown = shown[:kept] + [f'... {len(self.lines) - kept} more; --json shows all']
        return '\n'.join([f'{self.status}  {self.summary}', *shown])
