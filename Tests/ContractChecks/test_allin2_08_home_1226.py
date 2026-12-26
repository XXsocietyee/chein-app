"""allin2-08 (12-26): faults a real player met on 首页 and 我的, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class AllinHomeSecondPass(unittest.TestCase):
    def test_own_posts_stay_when_the_read_after_the_composer_fails(self):
        load = part(frame("L01MeLive.swift"), "private func loadPosts() async {", "private func loadMorePosts()")
        keep = load.index("if L01PullKeep.keepsShown(ownPosts, after: result) {")
        self.assertIn("session.toast(L01PullKeep.refreshFailed)\n            return", load[keep:])
        self.assertLess(keep, load.index("ownPosts = result"))
        # A failed read is not the read of this revision: the next visit of the tab asks again.
        self.assertLess(load.index("isFailed(result) else { return }"), load.index("ownPostsRevision = revision"))

    def test_a_pull_says_when_the_own_posts_failed(self):
        pull = part(frame("L01MeLive.swift"), "private func refresh() async -> Bool {", "private func loadPosts()")
        self.assertIn("case .failed: return false", pull)

    def test_a_tab_never_spins_without_a_read(self):
        feed = part(frame("L01HomeA1.swift"), "private func refreshFeed(", "func retryFeed(")
        self.assertIn("if !feedRead[tab] { feedFailed[tab] = true }\n            return", feed)
        self.assertNotIn("generation", feed)

    def test_the_recommended_themes_follow_the_city(self):
        core = (ROOT / "Core/HomeFeedService.swift").read_text(encoding="utf-8")
        pool = part(core, "private func cityTopics(", "private func activities(")
        self.assertIn("cityKeyword: city)", pool)
        self.assertIn("Self.topRated(rows)", core)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("HomeFeedService.$homeCity.withValue(city) { try await reader.section(core) }", app)
        home = frame("L01HomeA1.swift")
        self.assertIn("data.l01HomeSection(.recommended, city: keyword)", home)
        # The key goes to the model: the English name of a city finds nothing on the server.
        self.assertNotRegex(home, r"model\.(load|appear|refresh)\(city: cityName")

    def test_nearby_is_the_themes_of_the_city(self):
        core = (ROOT / "Core/HomeFeedService.swift").read_text(encoding="utf-8")
        city = part(core, "if section != .upcoming, let city = Self.homeCity", "switch section {")
        self.assertIn("let size = section == .nearby ? Self.nearbyCount : Self.cityPoolSize", city)
        self.assertIn("return (section == .nearby ? rows : Self.topRated(rows)).map(HomeFeedItem.topic)", city)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        section = part(app, "func l01HomeSection(", "var l01HomeReady")
        self.assertIn("if section == .nearby, city == nil { return .empty }", section)

    def test_the_upcoming_events_are_read_and_shown(self):
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("case .upcoming: core = .upcoming", part(app, "func l01HomeSection(", "var l01HomeReady"))
        home = frame("L01HomeA1.swift")
        self.assertIn("data.l01HomeSection(.upcoming, city: keyword)", home)
        self.assertIn("ForEach(Array(content.nearbyRows.enumerated())", home)

    def test_a_section_that_failed_says_so_in_its_place(self):
        home = frame("L01HomeA1.swift")
        self.assertIn("if unread {\n                sectionLine([.recommended])", home)
        self.assertIn("if unread { sectionLine([.nearby, .upcoming]) }", home)
        self.assertIn("Button { Task { await model.retrySections(sections) } }", home)

    def test_the_player_code_is_the_servers_or_hidden(self):
        shell = frame("Shell.swift")
        self.assertIn("if L01Live.provider != nil || !CheinData.samplesAllowed { L01MePlayerCode() } else { playerCodeSheet }", shell)
        live = frame("L01MeLive.swift")
        self.assertLess(live.index("if L01Live.provider?.l01PlayerCodeOpen == true {"), live.index("presentSheet(.playerCode)"))
        code = frame("L01MePlayerCode.swift")
        self.assertNotIn("L01Fixtures", code)
        self.assertNotIn("200", code)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("var l01PlayerCodeOpen: Bool { session?.playerGapService != nil }", app)
        grants = (ROOT / "Core/ChinaReviewedRouteCapability.swift").read_text(encoding="utf-8")
        self.assertIn('"/api/user/player-code"', part(grants, "playerGapOwnerGrant: Set<String> = [", "]"))


if __name__ == "__main__":
    unittest.main()
