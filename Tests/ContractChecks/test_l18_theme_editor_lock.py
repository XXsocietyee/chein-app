"""Theme editor (QA-481): what the server refuses to change on an approved theme is not opened for typing.

Every editing sheet goes through `openSheet`, which carries the lock, so no way in (page, preview, 剧情) goes round it.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "CheinUI/Sources/L18Publish/TopicEditorScreen.swift").read_text(encoding="utf-8")


def body(start):
    text = SOURCE[SOURCE.index(start):]
    return text[:text.index("\n    }\n")]


class ThemeEditorLock(unittest.TestCase):
    def test_every_editing_sheet_is_locked(self):
        line = re.search(r"lockedSheets: Set<Sheet> = \[(.*?)\]", SOURCE).group(1)
        locked = set(re.findall(r"\.(\w+)", line))
        self.assertLessEqual({"mode", "chapter", "node", "loc", "ticket", "date", "story"}, locked)
        self.assertNotIn("read", locked)
        self.assertNotIn("preview", locked)

    def test_the_lock_comes_before_the_sheet_opens(self):
        opened = body("private func openSheet(_ kind: Sheet)")
        self.assertIn("lockedSheets.contains(kind) || (kind == .detail && liveReadOnly), stopsLockedEdit() { return }", opened)
        self.assertLess(opened.index("stopsLockedEdit()"), opened.index("sheet = kind"))

    def test_no_editing_sheet_opens_beside_it(self):
        self.assertEqual(re.findall(r"\bsheet = \.\w+", SOURCE), [])

    def test_no_promise_of_a_previous_version(self):
        self.assertNotIn("上一版", SOURCE)


if __name__ == "__main__":
    unittest.main()
