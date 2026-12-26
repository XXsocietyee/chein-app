"""Shared kit (CheinDesign, CheinAssets, CheinRoute): faults repaired in the 12-26 pass over the shared components."""
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"


def part(name, start, end="\n}\n"):
    text = (SOURCES / name).read_text(encoding="utf-8")
    text = text[text.index(start):]
    return text[:text.index(end)]


class PictureRetry(unittest.TestCase):
    """The rule itself is tested in CheinUI/Tests/L01FrameTests/PictureRetryTests.swift."""

    def test_the_view_loads_through_the_retry_rule_only(self):
        view = part("CheinAssets/CheinImagePipeline.swift", "public struct CheinAsyncImage<")
        task = view[view.index(".task(id:"):]
        self.assertEqual(task.count("CheinImagePipeline.shared.image("), 1)
        self.assertLess(task.index("CheinImageRetry.load("), task.index("CheinImagePipeline.shared.image("))
        self.assertIn("mayRetry: isNew && retried != url", task)
        # The retry is used up before the wait, so a load restarted by a new size does not add another.
        self.assertIn("retried = url", task)

    def test_the_rule_asks_at_most_twice(self):
        rule = part("CheinAssets/CheinImagePipeline.swift", "enum CheinImageRetry")
        self.assertEqual(rule.count("await load()"), 2)
        self.assertNotIn("while", rule)
        self.assertIn("Duration.seconds(2)", rule)
        self.assertIn('== "https"', rule)


class CapsuleTitles(unittest.TestCase):
    def test_a_grown_title_stays_inside_the_capsule(self):
        self.assertIn("typeSize.isAccessibilitySize ? max(base, CheinFormMetrics.fieldInset) : base",
                      part("CheinDesign/CheinLargeText.swift", "struct CheinCapsuleInset"))
        for name, start in (("CheinComponents.swift", "public struct CheinButton: View"),
                            ("CheinComponents.swift", "public static func share("),
                            ("CheinFormKit.swift", "public struct CheinCapsuleButton"),
                            ("CheinSealKit.swift", "public struct CheinSealPrimaryButton")):
            button = part("CheinDesign/" + name, start)
            self.assertLess(button.index(".modifier(CheinCapsuleInset("), button.index("maxWidth: "), start)


if __name__ == "__main__":
    unittest.main()
