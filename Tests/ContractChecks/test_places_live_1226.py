"""Places and routes with live data (ui-1 allin-04, 12-26). Source checks: Swift cannot be built here."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class PoiChallenge(unittest.TestCase):
    PAGE = "CheinUI/Sources/L20Play/Poi.swift"
    LIVE = "CheinUI/Sources/L20Play/L20PoiLive.swift"

    def test_retry_is_not_cancelled_by_its_own_skeleton(self):
        box = part(read(self.PAGE), "private func failure(system:", "private func retryFailed()")
        self.assertIn("if data == nil { cancelRetry() }", box)
        self.assertNotIn(".onDisappear { cancelRetry() }", box)


if __name__ == "__main__":
    unittest.main()
