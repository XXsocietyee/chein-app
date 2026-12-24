"""Look social 1224: what the search found on impact-month, impact-memory and widgets-gallery (CheinUI/Sources/L01Frame).

#1092 is changing L01Frame, so this batch changes nothing there. Each fault is written down as an expected failure:
it passes the suite today, and turns into an unexpected success once the fault is repaired, so the decorator can go.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L01 = ROOT / "CheinUI/Sources/L01Frame"


def read(name):
    return (L01 / name).read_text(encoding="utf-8")


class ImpactOffButton(unittest.TestCase):
    @unittest.expectedFailure
    def test_impact_pill_fades_once(self):
        # ImpactSafety.swift L01ImpactPill: `.opacity(enabled ? 1 : 0.4)` straight on the button, no group first.
        text = read("ImpactSafety.swift")
        part = text[text.index("struct L01ImpactPill: View"):text.index("struct L01ImpactGroup<")]
        self.assertRegex(part, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(enabled \? 1 : 0\.4\)")


class ImpactErrorNamesWhatFailed(unittest.TestCase):
    @unittest.expectedFailure
    def test_month_and_memory_errors(self):
        # ImpactSafety.swift sample error of impact-month and impact-memory: title 加载失败, and an English full stop.
        text = read("ImpactSafety.swift")
        self.assertNotRegex(text, r'title: CheinCopy\(zh: "加载失败"')
        self.assertNotIn('en: "Check your connection and try again."', text)


class ImpactMonthCounts(unittest.TestCase):
    @unittest.expectedFailure
    def test_live_month_counts_written(self):
        # L01ImpactMonthLive.swift: routes / places / stamps are printed with "\(…)", so 1284 would read 1284.
        text = read("L01ImpactMonthLive.swift")
        self.assertNotRegex(text, r'G1BStat\(value: "\\\(month\.(routes|places|stamps)\)"')


if __name__ == "__main__":
    unittest.main()
