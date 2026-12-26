"""Pictures of themes, events and places without a shop (ui-1 allin10-01, 12-26). Source checks: Swift cannot be built here."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = "CheinUI/Sources/L03RoamLive/"
ADAPTER = "App/CheinDataL03RoamLiveLive.swift"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class EventCover(unittest.TestCase):
    def test_the_cover_is_read_without_risk_to_the_row(self):
        event = part(read("Core/RoamContracts.swift"), "public struct RoamEvent:", "public struct RoamEvents:")
        self.assertIn("public let coverImage: String?", event)
        self.assertIn("coverImage = (try? c.roamText(.picUrl)) ?? nil", event)

    def test_the_cover_reaches_the_card_and_the_row(self):
        row = part(read(ADAPTER), "private static func event(", "private static func tags(")
        # The mini-program's `getImgUrl`: a storage key gets the asset base, an http link goes out as https.
        self.assertIn("event.coverImage.flatMap { StampAlbumPicURL.resolve($0) }", row)
        page = read(LANE + "RoamNearbyView.swift")
        self.assertEqual(page.count("L03Picture(place.photo)"), 2)


if __name__ == "__main__":
    unittest.main()
