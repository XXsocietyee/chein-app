"""roam-nearby@fail: the sheet opens only when the session's ticket is missing, so it never says "try again later"."""
import unittest
from pathlib import Path

DIR = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L03RoamLive"


class NearbyTicketSheet(unittest.TestCase):
    def test_no_retry_line(self):
        sheets = (DIR / "L03NearbySheets.swift").read_text(encoding="utf-8")
        sheet = sheets[sheets.index("struct L03NearbyFailSheet"):sheets.index("struct L03NearbyPlaceCard")]
        self.assertNotIn("failSub", sheet)
        self.assertIn("L03NearbyStateCopy.failTitle", sheet)
        self.assertIn("L03NearbyStateCopy.buyTicket", sheet)


if __name__ == "__main__":
    unittest.main()
