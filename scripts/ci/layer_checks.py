#!/usr/bin/env python3
"""Keep the layers of the addon: what may know what. Run by static_checks.py.

core         knows only core. Its logic (no Node) does not touch the SceneTree or the Autoloads.
components   know core and other components, never a module.
modules      know core and components, never another module.
modules/integrations is the only place that joins modules.
"""

from __future__ import annotations

import re
from pathlib import Path

ADDON = "addons/nucleus/"
JOINS = "modules/integrations"
# Folders of core that adapt the engine: services and the nodes that connect them.
ADAPTERS = frozenset({
    "application", "audio", "diagnostics", "input", "loading", "save", "scene_flow", "settings",
})
SERVICES = frozenset({
    "NucleusApp", "NucleusSettings", "NucleusInput", "NucleusAudio", "NucleusSave",
    "NucleusSceneFlow",
})
# "file > what it breaks": why it is right. One that is no longer needed also fails.
STATELESS = "a rule without state that components ask from anywhere; its only data is this service"
EXCEPTIONS: dict[str, str] = {
    "core/accessibility/motion_policy.gd > NucleusSettings": STATELESS,
    "core/accessibility/ui_accessibility_policy.gd > NucleusSettings": STATELESS,
    "core/input/input_accessibility_policy.gd > NucleusSettings": STATELESS,
    "core/input/haptics.gd > NucleusSettings": STATELESS,
    "core/input/haptics.gd > NucleusInput": STATELESS,
    "core/input/local/local_player_input.gd > NucleusInput": "the device view of one player",
}

CLASS = re.compile(r"(?m)^class_name\s+(\w+)")
PARENT = re.compile(r'(?m)^(?:class_name\s+\w+\s+)?extends\s+"?([\w/:.]+)')
NAME = re.compile(r"\bNucleus\w+")
PATH = re.compile(r'(?:load\(\s*|\bpath=|^extends\s+)"res://([^"]+)"', re.M)
STRING = re.compile(r'"(?:\\.|[^"\\\n])*"')
COMMENT = re.compile(r"#.*")
TREE = re.compile(r"\b(SceneTree|get_tree|get_main_loop)\b")
ENGINE_DATA = frozenset({"Object", "RefCounted", "Resource"})
SOURCES = ("core/", "components/", "modules/")


def layer(path: str) -> str:
    return path.split("/", 1)[0]


def module(path: str) -> str:
    return "/".join(path.split("/")[:2])


def may_know(path: str, other: str) -> bool:
    if other.startswith(("core/", path.split("/", 1)[0] + "/")) and layer(path) != "modules":
        return True
    if layer(path) != "modules":
        return False
    return not other.startswith("modules/") or module(path) in (module(other), JOINS)


def check_layers(root: Path) -> list[str]:
    base = root / ADDON
    texts = {
        path.relative_to(base).as_posix(): path.read_text(encoding="utf-8")
        for path in sorted(base.rglob("*")) if path.suffix in {".gd", ".tscn", ".tres"}
    }
    owners = {m[1]: path for path, text in texts.items()
              if path.endswith(".gd") and (m := CLASS.search(text))}
    parents = {path: m[1] for path, text in texts.items()
               if path.endswith(".gd") and (m := PARENT.search(text))}

    def ancestors(path: str) -> tuple[int, str]:
        """How many parents of the addon a script has, and the engine class under them."""
        count, parent = 0, parents.get(path, "RefCounted")
        while (owner := owners.get(parent, parent.removeprefix("res://" + ADDON))) in texts:
            count += 1
            parent = parents.get(owner, "RefCounted")
        return count, parent

    found: dict[str, str] = {}
    for path, text in texts.items():
        if not path.startswith(SOURCES):
            continue
        for target in PATH.findall(text):
            inside = target.removeprefix(ADDON)
            if not target.startswith(ADDON):
                found[f"{path} > {target}"] = "the addon cannot load files of a game"
            elif inside.startswith(SOURCES) and not may_know(path, inside):
                found[f"{path} > {inside}"] = f"{module(path)} cannot know {module(inside)}"
        if not path.endswith(".gd"):
            continue
        code = COMMENT.sub("", STRING.sub('""', text))
        names = set(NAME.findall(code))
        for name in sorted(names & owners.keys()):
            if not may_know(path, owners[name]):
                found[f"{path} > {name}"] = f"{module(path)} cannot know {module(owners[name])}"
        count, engine = ancestors(path)
        if count > 1:
            found[f"{path} > {parents[path]}"] = "more than two levels of inheritance"
        if layer(path) != "core":
            continue
        if engine not in ENGINE_DATA:
            if path.split("/")[1] not in ADAPTERS:
                found[f"{path} > {engine}"] = "this folder of core is logic and cannot hold nodes"
            continue
        for name in sorted(names & SERVICES):
            found[f"{path} > {name}"] = "logic of core cannot call an Autoload"
        if match := TREE.search(code):
            found[f"{path} > {match[1]}"] = "logic of core cannot touch the SceneTree"

    errors = [f"{ADDON}{key}: {why}" for key, why in found.items() if key not in EXCEPTIONS]
    errors += [f"layer_checks.py: the exception {key} is no longer needed"
               for key in EXCEPTIONS if key not in found]
    return errors


if __name__ == "__main__":
    problems = check_layers(Path.cwd())
    print("\n".join(problems) or "Layers: PASS")
    raise SystemExit(1 if problems else 0)
