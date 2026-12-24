"""Disabled buttons dim as one finished layer (owner review on #900, U10 kit).

`.opacity(0.46)` on a stack of capsule and label dims each separately: black label at 46 % over a capsule at 46 %, so
the label nearly vanishes. The approved HTML dims the finished button. Every use of `CheinButton.capsuleOpacity` or
`CheinButton.disabledOpacity` inside `.opacity(...)` (CheinUI pages and the App's live pages) must sit right after
`.compositingGroup()`, and the value is 0.46
(4.6:1 for a black label on a white capsule over the black ground).
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
APP = ROOT / "App"
COMPONENTS = SOURCES / "CheinDesign/CheinComponents.swift"
USE = re.compile(r"\.opacity\([^\n]*CheinButton\.(capsuleOpacity|disabledOpacity)")


def luminance(v):
    c = v / 255
    c = c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return c


class DisabledButtonComposited(unittest.TestCase):
    def test_every_use_is_composited(self):
        missing = []
        for path in sorted(SOURCES.rglob("*.swift")) + sorted(APP.rglob("*.swift")):
            lines = path.read_text(encoding="utf-8").splitlines()
            for number, line in enumerate(lines, 1):
                match = USE.search(line)
                if not match:
                    continue
                before = line[:match.start()]
                previous = lines[number - 2].strip() if number > 1 else ""
                if before.rstrip().endswith(".compositingGroup()") or (not before.strip() and previous == ".compositingGroup()"):
                    continue
                missing.append(f"{path.relative_to(ROOT).as_posix()}:{number}")
        self.assertEqual(missing, [], "put .compositingGroup() right before the disabled opacity")

    def test_disabled_opacity_reads_on_black(self):
        match = re.search(r"static let disabledOpacity: Double = ([0-9.]+)", COMPONENTS.read_text(encoding="utf-8"))
        self.assertIsNotNone(match)
        alpha = float(match.group(1))
        self.assertEqual(alpha, 0.46)
        # White capsule at alpha over the black ground; the black label stays black.
        capsule = luminance(255 * alpha)
        self.assertGreaterEqual((capsule + 0.05) / 0.05, 4.5)


if __name__ == "__main__":
    unittest.main()
