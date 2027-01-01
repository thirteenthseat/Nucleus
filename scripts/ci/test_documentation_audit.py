#!/usr/bin/env python3
"""What the documentation audit has to catch."""

import tempfile
import unittest
from pathlib import Path

from documentation_audit import check_documents


class DocumentsTest(unittest.TestCase):
    def check(self, page: str) -> list[str]:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            (root / "docs").mkdir()
            (root / "docs/README.md").write_text(page, encoding="utf-8")
            (root / "docs/area.md").write_text("# Area\n", encoding="utf-8")
            (root / "docs/api_surface.json").write_text(
                '{"classes": {"NucleusReal": {}}}', encoding="utf-8")
            return check_documents(root, {})[0]

    def test_a_good_page(self):
        self.assertEqual(self.check("[Area](area.md#x) `NucleusReal` `NucleusSave` docs/area.md"), [])

    def test_what_leads_nowhere(self):
        found = "\n".join(self.check("[Gone](gone.md) `NucleusGhost` tests/none/a.gd"))
        for text in ("broken link gone.md", "there is no NucleusGhost",
                     "tests/none/a.gd does not exist", "docs/area.md: no document links it"):
            self.assertIn(text, found)

    def test_code_is_not_a_link(self):
        self.assertEqual(self.check("[Area](area.md)\n```\na[i](gone.md)\n```\n"), [])


if __name__ == "__main__":
    unittest.main()
