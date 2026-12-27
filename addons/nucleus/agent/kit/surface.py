"""Reads the public classes of the addon from their source. Lexical, not a GDScript parser."""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
import re

# Global name of each service and the script with its contract.
SERVICES = {
    'NucleusApp': 'core/application/application.gd',
    'NucleusSettings': 'core/settings/settings_service.gd',
    'NucleusInput': 'core/input/input_service.gd',
    'NucleusAudio': 'core/audio/audio_service.gd',
    'NucleusSave': 'core/save/save_service.gd',
    'NucleusSceneFlow': 'core/scene_flow/scene_flow_service.gd',
}
STRINGS = r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\''


@dataclass
class ClassInfo:
    name: str
    base: str = ""
    doc: str = ""
    path: str = ""
    service: str = ""  # Global name, when one instance is always loaded.
    members: dict[str, str] = field(default_factory=dict)


def declaration(lines: list[str], start: int) -> str:
    """One declaration, joined when it spans lines. Punctuation in strings does not count."""
    parts = []
    depth = 0
    for line in lines[start:]:
        tokens = re.findall(STRINGS + r'|#[^\n]*|[^"\'#]+', line)
        parts.append(''.join(t for t in tokens if not t.startswith('#')).strip())
        structural = ''.join(t for t in tokens if not t.startswith(('"', "'", '#')))
        depth += sum(structural.count(c) for c in '([') - sum(structural.count(c) for c in ')]')
        if depth <= 0:
            break
    tokens = re.findall(STRINGS + r'|[^"\']+', ' '.join(parts))
    return ''.join(t if t.startswith(('"', "'")) else re.sub(r'\s+', ' ', t)
                   for t in tokens).rstrip(':').strip()


def _members(lines: list[str]) -> dict[str, str]:
    members = {}
    export_start = None
    for i, line in enumerate(lines):
        if re.match(r'@export(?:\b|_)', line) and not line.startswith(
                ('@export_group', '@export_subgroup', '@export_category')):
            export_start = i
        if line.startswith((' ', '\t')):
            continue  # Inner classes and method bodies do not declare the outer API.
        match = re.match(r'(?:static\s+)?func\s+(\w+)', line)
        kind = 'method'
        if not match:
            match = re.match(r'signal\s+(\w+)', line)
            kind = 'signal'
        if not match:
            # @export decorators may be on this line or immediately above it.
            match = re.search(r'\bvar\s+(\w+)', line) if (
                line.startswith('@export')
                or (line.startswith('var ') and export_start is not None)) else None
            kind = 'export'
        if match and not match[1].startswith('_'):
            signature = declaration(lines, i)
            if kind == 'export' and export_start is not None and export_start != i:
                signature = declaration(lines, export_start) + ' ' + signature
            export_start = None
            name = match[1]
            if kind == 'export':
                # An inline decorator may contain a quoted var name: use the actual var token.
                actual = re.search(r'\bvar\s+(\w+)', signature)
                if not actual:
                    continue
                name = actual[1]
            members[f'{kind}:{name}'] = signature
    return members


def _class_doc(lines: list[str]) -> str:
    """The first block of `##` comments before any member."""
    found: list[str] = []
    for line in lines:
        if line.startswith('##'):
            found.append(line[2:].strip())
        elif found or re.match(r'(static |@export|var |const |func |signal |enum )', line):
            break
    return ' '.join(part for part in found if part)


def parse(text: str, service: str = '') -> ClassInfo | None:
    """The public Nucleus class that a script declares. A service may only have its global name."""
    declared = re.search(r'(?m)^class_name\s+(Nucleus\w+)', text)
    name = declared[1] if declared else service
    if not name:
        return None
    lines = text.splitlines()
    base = re.search(r'(?m)^(?:class_name\s+\w+\s+)?extends\s+([\w."/:]+)', text)
    return ClassInfo(name, base[1] if base else 'RefCounted', _class_doc(lines),
                     members=_members(lines), service=service)


def installed(addon: Path) -> dict[str, ClassInfo]:
    """Classes present in this copy, which may be a 2D or 3D profile. Paths start at the addon."""
    result = {}
    services = {path: name for name, path in SERVICES.items()}
    for path in sorted(addon.rglob('*.gd')):
        found = parse(path.read_text(encoding='utf-8'),
                      services.get(path.relative_to(addon).as_posix(), ''))
        if found:
            if found.name in result:
                raise ValueError('Duplicate public class: ' + found.name)
            found.path = path.relative_to(addon).as_posix()
            result[found.name] = found
    return result
