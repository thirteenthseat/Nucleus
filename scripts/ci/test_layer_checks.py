#!/usr/bin/env python3
"""Every rule of the layers must fail when it is broken, and only then."""

from __future__ import annotations

import tempfile
import unittest
from pathlib import Path
from unittest import mock

import layer_checks

GOOD = {
    "core/utils/maths.gd": "class_name NucleusMaths\nextends RefCounted\n## get_tree() in a comment\n",
    "core/save/keeper.gd": "class_name NucleusKeeper\nextends Node\nfunc a():\n\tget_tree()\n",
    "components/ui/box.gd": "class_name NucleusBox\nextends Node\nvar a: NucleusMaths\n",
    "modules/war/war.gd": "class_name NucleusWar\nextends NucleusBox\nvar a := \"NucleusLoot\"\n",
    "modules/loot/loot.gd": "class_name NucleusLoot\nextends Resource\n",
    "modules/integrations/prize.gd": "class_name NucleusPrize\nvar a: NucleusWar\nvar b: NucleusLoot\n",
}
BAD = {
    "core knows a component": ("core/utils/a.gd", "var a: NucleusBox\n"),
    "logic with the tree": ("core/utils/a.gd", "extends RefCounted\nvar a := Engine.get_main_loop()\n"),
    "logic with an Autoload": ("core/utils/a.gd", "func a():\n\tNucleusSettings.save()\n"),
    "a node among the logic": ("core/utils/a.gd", "extends Node\n"),
    "a component knows a module": ("components/ui/a.gd", "var a: NucleusWar\n"),
    "a module knows another": ("modules/war/a.gd", "var a: NucleusLoot\n"),
    "a module knows a join": ("modules/war/a.gd", "var a: NucleusPrize\n"),
    "a scene knows a module": (
        "components/ui/a.tscn", '[ext_resource path="res://addons/nucleus/modules/war/war.gd"]\n'),
    "a file of a game": ("modules/war/a.gd", 'var a := preload("res://game/hero.gd")\n'),
    "three levels": ("modules/war/a.gd", "extends NucleusWar\n"),
}


class LayerChecksTest(unittest.TestCase):
    def check(self, files: dict[str, str]) -> list[str]:
        with tempfile.TemporaryDirectory() as folder:
            for name, text in files.items():
                path = Path(folder, layer_checks.ADDON, name)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text, encoding="utf-8")
            with mock.patch.object(layer_checks, "EXCEPTIONS", self.exceptions):
                return layer_checks.check_layers(Path(folder))

    def setUp(self) -> None:
        self.exceptions: dict[str, str] = {}

    def test_what_is_right_passes(self) -> None:
        self.assertEqual(self.check(GOOD), [])

    def test_each_rule_fails_alone(self) -> None:
        for name, (path, text) in BAD.items():
            with self.subTest(name):
                self.assertEqual(len(self.check(GOOD | {path: text})), 1)

    def test_exceptions_are_used_or_removed(self) -> None:
        self.exceptions = {"modules/war/a.gd > NucleusLoot": "why"}
        self.assertEqual(self.check(GOOD | {"modules/war/a.gd": "var a: NucleusLoot\n"}), [])
        self.assertIn("no longer needed", self.check(GOOD)[0])


if __name__ == "__main__":
    unittest.main()
