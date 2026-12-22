"""`cheinAccentTint()` must also set the kit switch style.

Since U10 the root tint is white on the player side, so a plain `Toggle` under it draws a white knob on a white
track. The root modifier sets `.toggleStyle(.chein)` (CheinToggleStyle, grey `switchOn` track) for every switch below
it; this check fails if that line is dropped.
"""
import re
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign/CheinDefaultsKit.swift"


class CheinAccentTintSetsToggleStyle(unittest.TestCase):
    def test_root_tint_also_styles_switches(self):
        src = KIT.read_text(encoding="utf-8")
        m = re.search(r"func cheinAccentTint\(\)[^{]*\{(.*?)\n    \}", src, re.S)
        self.assertIsNotNone(m, "cheinAccentTint() not found in CheinDefaultsKit.swift")
        body = m.group(1)
        self.assertIn("tint(CheinPalette.roleAccent)", body)
        self.assertIn(
            ".toggleStyle(.chein)",
            body,
            "cheinAccentTint() must also set .toggleStyle(.chein): a plain Toggle under the white tint hides its knob",
        )

    def test_chein_toggle_style_does_not_recurse(self):
        # The style's body pins `.toggleStyle(.switch)` on the inner Toggle, so the environment style set at the
        # root cannot apply to itself.
        src = KIT.read_text(encoding="utf-8")
        m = re.search(r"private struct CheinToggleBody: View \{(.*?)\n\}", src, re.S)
        self.assertIsNotNone(m, "CheinToggleBody not found")
        self.assertIn(".toggleStyle(.switch)", m.group(1))


if __name__ == "__main__":
    unittest.main()
