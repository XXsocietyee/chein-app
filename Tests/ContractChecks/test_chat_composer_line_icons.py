"""The chat composer draws line icons, as the HTML (ui-3, batch 25: ☺ showed as a filled face).

A filled symbol variant set further up reaches the composer. `.symbolVariant(.none)` has no effect (Apple's
documentation of `SymbolVariants.none`); only resetting the environment value removes a variant set above.
"""
import re
import unittest
from pathlib import Path

CHAT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L06Messages/ChatView.swift"


class ChatComposerLineIconTests(unittest.TestCase):
    def composer(self):
        source = CHAT.read_text(encoding="utf-8")
        start = source.index("var activeComposer: some View {")
        return source[start:source.index("func replyBar(", start)]

    def test_the_composer_resets_the_symbol_variant(self):
        self.assertIn(".environment(\\.symbolVariants, .none)", self.composer())

    def test_no_symbol_variant_none_that_does_nothing(self):
        code = [line.split("//")[0] for line in CHAT.read_text(encoding="utf-8").splitlines()]
        self.assertFalse(any(re.search(r"\.symbolVariant\(\.none\)", line) for line in code))


if __name__ == "__main__":
    unittest.main()
