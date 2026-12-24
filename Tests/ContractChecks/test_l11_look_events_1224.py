"""Event and official pages like the approved HTML (ui-3 look-events 12-24, batch 29).

One check per point of the brief; each fails when its fault comes back.
Approved pages: branch proto/studio-1221, proto/pages/ticketing-a.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(name):
    return (L11 / name).read_text(encoding="utf-8")


class CheckoutSuccessTitle(unittest.TestCase):
    """`.r2ta-done .r2-moment{font-size:40px}`: 支付成功 / 报名成功 is 40 pt and grows with the text size."""

    def test_title_is_40_and_scales(self):
        source = read("CheckoutSuccessView.swift")
        start = source.index('Text(free ? t("报名成功", "You’re in") : t("支付成功", "Paid"))')
        title = source[start:start + 300]
        self.assertIn(".font(.cheinSerif(40, relativeTo: .largeTitle))", title)
        self.assertNotIn(".frame(height", title)


if __name__ == "__main__":
    unittest.main()
