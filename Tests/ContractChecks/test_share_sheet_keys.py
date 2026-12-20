import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class ShareSheetKeyChecks(unittest.TestCase):
    def test_share_card_sheet_keys_resolve_in_the_default_table(self):
        """QA-106: PlayerShareCardSheet reads its keys from Localizable, so a table-scoped key shows raw."""
        strings = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
        pattern = re.compile(r"(titleKey|saveKey|backKey|generatingKey): \"([^\"]+)\"")
        found = []
        for path in (ROOT / "App").rglob("*.swift"):
            text = path.read_text(encoding="utf-8")
            start = 0
            while (start := text.find("PlayerShareCardSheet(", start)) != -1:
                for _, key in pattern.findall(text[start:start + 600]):
                    found.append((path.name, key))
                start += 1
        self.assertTrue(found)
        missing = [(name, key) for name, key in found if key not in strings]
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
