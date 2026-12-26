import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L06 = "CheinUI/Sources/L06Messages/"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class RequestsEntryGlyphCapped(unittest.TestCase):
    """消息请求 entry on the live 消息 list: the tray glyph grew past its fixed circle at the largest text."""

    def test_tray_glyph_stops_at_xxx_large(self):
        source = read(L06 + "IMRequests.swift")
        entry = between(source, "struct Entry: View {", "private var names: String {")
        glyph = between(entry, 'Image(systemName: "tray.full")', ".frame(width: L06IMListMetric.avatar, height: L06IMListMetric.avatar)")
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", glyph)


if __name__ == "__main__":
    unittest.main()
