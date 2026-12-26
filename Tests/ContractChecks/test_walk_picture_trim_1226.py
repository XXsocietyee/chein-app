"""The saved picture of a walk leaves out where it began and ended, as its shared link does."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class WalkPicture(unittest.TestCase):
    def test_the_picture_draws_the_cut_track_only(self):
        source = (ROOT / "App/RoamHistoryViews.swift").read_text(encoding="utf-8")
        start = source.index("static func card(_ record: RoamHistoryRecord, scan: URL?")
        card = source[start:source.index("scanURL: scan", start)]
        self.assertIn("RoamWalkShareTrim.trim(record.track, percent: RoamWalkShareTrim.defaultPercent)", card)
        self.assertIn("silhouette(latitudes: shown.map", card)
        self.assertNotIn("record.track.map", card)


if __name__ == "__main__":
    unittest.main()
