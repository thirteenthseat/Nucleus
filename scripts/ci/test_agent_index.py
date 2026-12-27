"""The index that agents read, and the search that shares its registry."""
import copy
import importlib.util
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/ci"))
import build_agent_index as index

spec = importlib.util.spec_from_file_location("nucleus_dev", ROOT / "tools/development/nucleus_dev.py")
dev = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dev)

REGISTRY = json.loads((ROOT / "docs/use_case_registry.json").read_text(encoding="utf-8"))
CASES = REGISTRY["cases"]
PATHS = index.known_paths(ROOT)

# What somebody would ask -> a class that must come in the first answer.
PHRASES = {
    "guardar partida": "NucleusSave",
    "save the player's progress": "NucleusSave",
    "enemy hears noises": "NucleusPerception",
    "que los enemigos me oigan": "NucleusPerception",
    "temblor de cámara": "NucleusCameraFeedback2D",
    "camera shake when hit": "NucleusCameraFeedback2D",
    "texto letra a letra": "NucleusUITypewriter",
    "typewriter text": "NucleusUITypewriter",
    "volume slider in the options menu": "NucleusSettingsCatalog",
    "menú de opciones con volumen": "NucleusSettingsCatalog",
    "object pool for bullets": "NucleusObjectPool",
    "hablar con un personaje": "NucleusDialoguePlayer",
    "door I can open with a button": "NucleusInteractable",
    "enemigo que me hace daño al tocarme": "NucleusHitbox2D",
    "inventory with stacks": "NucleusInventory",
    "cofre con botín al azar": "NucleusLootTable",
    "first person mouse look": "NucleusLookRig3D",
    "cambiar de nivel con un fundido": "NucleusSceneFlow",
    "dash cooldown": "NucleusCooldown",
    "2D platformer jump": "NucleusPlatformerMotor2D",
}


class AgentIndex(unittest.TestCase):
    def test_current_registry_has_no_problems(self):
        self.assertEqual(index.problems(CASES, PATHS), [])

    def test_index_is_current_short_and_bilingual(self):
        text = index.render(CASES, PATHS, REGISTRY["missing"])
        self.assertEqual((ROOT / index.OUTPUT).read_text(encoding="utf-8"), text)
        self.assertLessEqual(len(text.splitlines()), index.MAX_LINES)
        self.assertLessEqual(len(text.encode("utf-8")), index.MAX_BYTES)
        for case in CASES:
            self.assertIn(f"{case['need']} · {case['need_es']}", text)
        for file in index.AREAS.values():
            self.assertTrue((ROOT / index.ADDON / f"agents/{file}.md").is_file(), file)

    def test_each_problem_is_found(self):
        for change, expected in [
            (lambda c: c[0].update(classes=["NucleusNothing"]), "unknown class NucleusNothing"),
            (lambda c: c[0].update(classes=[]), "missing classes"),
            (lambda c: c[0].pop("need_es"), "missing need_es"),
            (lambda c: c[0].update(words=" "), "missing words"),
        ]:
            cases = copy.deepcopy(CASES)
            change(cases)
            self.assertTrue(any(expected in e for e in index.problems(cases, PATHS)), expected)

    def test_a_system_without_a_need_is_found(self):
        paths = PATHS | {"NucleusCrafting": "addons/nucleus/modules/crafting/crafting.gd"}
        self.assertTrue(any(e.startswith("modules/crafting:") for e in index.problems(CASES, paths)))


class Search(unittest.TestCase):
    def test_phrases_find_their_need_first(self):
        wrong = {}
        for phrase, expected in PHRASES.items():
            found = dev.rank_needs(CASES, phrase)
            if not found or expected not in found[0]["classes"]:
                wrong[phrase] = found[0]["need"] if found else None
        self.assertEqual(wrong, {})

    def test_nonsense_finds_nothing(self):
        self.assertEqual(dev.rank_needs(CASES, "zxqv wwkk"), [])

    def test_context_starts_with_the_need(self):
        output = dev.context(ROOT, "guardar partida")
        self.assertEqual(output["needs"][0]["classes"][0], "NucleusSave")
        self.assertEqual(output["capabilities"][0]["owner_path"], "addons/nucleus/core/save")


if __name__ == "__main__":
    unittest.main()
