"""A failed block, unblock, report, mute, follow or leave must reach the page: `try?` would show it as a success."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SWALLOWED = re.compile(
    r"try\?\s*await\s+[\w.?!()]*\b(?:un)?(?:block|mute|follow|report|submitReport|leave|quit)(?:User|Member|Club|Team)?\s*\(")


class SafetyWritesNotSwallowedTests(unittest.TestCase):
    def test_pattern_catches_the_old_code(self):
        self.assertRegex("try? await safety?.unblockUser(memberID: 1)", SWALLOWED)
        self.assertRegex("try? await safety.blockUser(\n memberID: 1)", SWALLOWED)
        self.assertNotRegex("try await safety.blockUser(memberID: 1)", SWALLOWED)

    def test_no_safety_write_is_swallowed(self):
        found = []
        for folder in ("App", "CheinUI/Sources"):
            for path in sorted((ROOT / folder).rglob("*.swift")):
                source = path.read_text(encoding="utf-8")
                found += [f"{path.relative_to(ROOT)}:{source.count(chr(10), 0, m.start()) + 1}" for m in SWALLOWED.finditer(source)]
        self.assertEqual(found, [])


if __name__ == "__main__":
    unittest.main()
