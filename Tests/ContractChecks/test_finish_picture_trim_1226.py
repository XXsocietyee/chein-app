"""The route on the finish screen's share picture leaves out where the walk began and ended, as the shared link does."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class FinishPicture(unittest.TestCase):
    def test_the_route_is_cut_before_it_reaches_the_picture(self):
        source = (ROOT / "App/RoamSummaryCelebration.swift").read_text(encoding="utf-8")
        self.assertIn(
            "RoamWalkShareTrim.trim(controller.finishedRouteTrack ?? [], "
            "percent: RoamWalkShareTrim.defaultPercent)?.track ?? []", source)
        self.assertEqual(source.count("finishedRouteTrack"), 1)


if __name__ == "__main__":
    unittest.main()
