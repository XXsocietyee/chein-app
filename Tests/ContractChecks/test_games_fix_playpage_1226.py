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


class LinksOpenSomething(unittest.TestCase):
    def test_a_replacement_stop_opens_on_the_normal_play_page(self):
        self.assertIn("onOpenNode: openNode ?? openReplacement)", VIEW)
        page = VIEW[VIEW.index("struct PlayLiveStationPage: View {"):]
        self.assertIn("openReplacement: { replacementID = $0 })", page)
        self.assertIn("let nodeID = replacementID ?? self.nodeID", page)

    def test_the_nearby_card_opens_an_activity_and_the_finish_loop_a_topic(self):
        host = (ROOT / "App/SessionPlayRuntimeView.swift").read_text(encoding="utf-8")
        self.assertIn('AnyView(CheinRoutedPage(id: "activity-detail", params: ["id": String(activityID)])', host)
        self.assertNotIn("ActivityDetailView(", host)
        self.assertNotIn("routeDestination: finishRouteDestination", VIEW)

    def test_play_again_loads_the_new_run(self):
        host = (ROOT / "App/SessionPlayRuntimeView.swift").read_text(encoding="utf-8")
        self.assertIn("if started { await model?.loadNewRun() }", host)
        self.assertIn("replay.binding(PlayThemeReplayBridge.binding(", host)

    def test_the_team_backpack_needs_a_team_run(self):
        self.assertIn("if let teamBackpackModel, isTeamRun {\n                        NavigationLink(", VIEW)
        self.assertNotIn("backpackModel != nil || teamBackpackModel != nil", VIEW)

    def test_a_done_stop_offers_no_recording(self):
        self.assertIn('if sensorMayStart, !nodeDone, node.sensorType == "audio_clip",', VIEW)


class ServerReasonFollowsTheLanguage(unittest.TestCase):
    def test_an_english_page_never_shows_the_raw_chinese_reason(self):
        row = between(VIEW, "struct PlayExperienceIssueView: View {", "\n}\n")
        self.assertIn("Self.reason(message, locale: locale)", row)
        self.assertEqual(row.count("PlayerSafeMessage.display("), 1)
        self.assertIn("if LocaleDisplay.isChinese(locale) { return safe }", row)


if __name__ == "__main__":
    unittest.main()
