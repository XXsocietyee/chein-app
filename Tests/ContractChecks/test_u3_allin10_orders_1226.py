"""orders (all-in 10, 12-26): the named points of the orders row in the tenth group."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class SegmentTapAreaTests(unittest.TestCase):
    """coupon-wallet and order-list tabs: the 36 pt pill keeps its look, its tap area is 44 pt."""

    def test_segment_tap_area_reaches_44(self):
        src = read("CheinUI/Sources/L13Orders/L13Rows.swift")
        bar = body(src, "struct L13SegmentBar: View {", "\n}\n")
        self.assertIn("minHeight: 36", bar)
        self.assertIn(".padding(.vertical, (CheinHit.minimum - 36) / 2)", bar)
        self.assertIn(".contentShape(Rectangle())", bar)
        # The pill is drawn before the padding, so the padding only grows the tap area.
        self.assertLess(bar.index('matchedGeometryEffect(id: "l13-segment"'), bar.index("(CheinHit.minimum - 36) / 2"))
        self.assertIn(".accessibilityAddTraits(selected == index ? .isSelected : AccessibilityTraits())", bar)
        self.assertNotIn("        .padding(3)\n", bar)


if __name__ == "__main__":
    unittest.main()
