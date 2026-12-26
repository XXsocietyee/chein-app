"""games-1226 J: a refresh keeps the play open, and links that lead nowhere are connected. Source checks only."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = (ROOT / "Core/PlayExperienceCoordinator.swift").read_text(encoding="utf-8")
VIEW = (ROOT / "App/PlayExperienceView.swift").read_text(encoding="utf-8")


def between(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class RefreshKeepsTheRun(unittest.TestCase):
    def test_only_the_same_session_keeps_its_read(self):
        load = between(CORE, "public func load() async {", "public func claimVisibleThoughts")
        self.assertIn("let keepsRun = loadedSession != nil && loadedSession == currentSession() && storedSnapshot != nil\n"
                      "        if !keepsRun { clearRead() }", load)
        self.assertIn("generation &+= 1; let request = generation", load)
        self.assertIn("!Self.closesRun(error)", load)
        self.assertNotIn("snapshot = nil; castPayload = .null; extras = [:]; cachedCompletion", load)

    def test_a_kept_read_is_never_a_current_one(self):
        gate = between(CORE, "public var hasCurrentMediaSnapshot: Bool {", "    }\n")
        self.assertIn("&& !showsLastGoodRead", gate)

    def test_the_page_and_the_stop_sheet_say_that_the_read_failed(self):
        self.assertEqual(VIEW.count("PlayKeptReadNotice(model: model)"), 2)

    def test_another_run_closes_what_was_open(self):
        close = between(VIEW, "private func closeRunPages() {", "    }\n")
        for page in ("cityPunchNode = nil", "selectedNode = nil", "showRouteMap = false", "nr2ReaderChapter = nil", "finishScreen = false"):
            self.assertIn(page, close)


if __name__ == "__main__":
    unittest.main()
