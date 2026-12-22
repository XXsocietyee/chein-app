"""The operator named in the legal texts (owner, 2026-12-22): Shanghai Chengyin Technology Co., Ltd.

Fails while a gap marker (待填 / "to be filled in") is left in a text people can read, so a build with an unfinished
legal text cannot be released, and fails when the former operator comes back.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
FOLDERS = ["App", "Core", "CheinUI/Sources", "Resources", "LiveActivityWidget"]
SUFFIXES = {".swift", ".xcstrings", ".json", ".strings", ".plist"}
FORMER = ["吾令", "Wuling Culture", "锦业路1号绿地领海", "1 Jinye Road"]
GAPS = ["待填】", "to be filled in]"]


def hits(words):
    found = []
    for folder in FOLDERS:
        for path in sorted((ROOT / folder).rglob("*")):
            if path.suffix not in SUFFIXES or not path.is_file():
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
            found += [f"{path.relative_to(ROOT)}: {word}" for word in words if word in text]
    return found


class LegalOperatorChecks(unittest.TestCase):
    def test_the_former_operator_is_not_named(self):
        self.assertEqual(hits(FORMER), [])

    def test_no_gap_is_left_in_a_legal_text(self):
        self.assertEqual(hits(GAPS), [], "Fill in the registered name and address before this is merged.")


if __name__ == "__main__":
    unittest.main()
