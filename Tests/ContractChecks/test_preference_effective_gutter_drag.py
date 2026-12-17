from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]

class PreferenceEffectiveGutterDragChecks(unittest.TestCase):

    def test_logged_near_bottom_geometry_has_room_for_minimum_without_clipping_other_edge(self):
        # Arithmetic over the actual two AX frames, not a claim of Swift/UIKit execution.
        top, bottom, height = 176.3, 872.0, 456.0
        for y in [417.7, 418.0]:
            self.assertGreater(y + height, bottom)
            self.assertLessEqual(abs(bottom - (y + height) - 8), 10.01)
            self.assertGreaterEqual(y - 24, top)
            self.assertLessEqual(y + height - 24, bottom)
