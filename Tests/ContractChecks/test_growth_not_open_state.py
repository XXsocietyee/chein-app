import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / "App/CheinDataL16GrowthLive.swift"
PAGES = [
    ROOT / "CheinUI/Sources/L16Growth/AppealPage.swift",
    ROOT / "CheinUI/Sources/L16Growth/ReportPages.swift",
]


class GrowthNotOpenStateChecks(unittest.TestCase):
    """QA-104: a missing appeal/report reader is "not open", never a load failure with a retry."""

    def test_missing_readers_report_not_open(self):
        text = LIVE.read_text(encoding="utf-8")
        self.assertEqual(text.count('reader.allows(.history) else { return .failed(message: "not-open") }'), 2)
        self.assertIn('client.allows(.list) else { return .failed(message: "not-open") }', text)
        self.assertNotIn('allows(.history) else { return .failed(message: "") }', text)

    def test_pages_render_unavailable_for_not_open(self):
        for page in PAGES:
            text = page.read_text(encoding="utf-8")
            self.assertGreaterEqual(text.count('case "not-open":\n                    CheinUnavailable()'), 1, page.name)
        reports = PAGES[1].read_text(encoding="utf-8")
        self.assertEqual(reports.count('case "not-open":\n                    CheinUnavailable()'), 2)


if __name__ == "__main__":
    unittest.main()
