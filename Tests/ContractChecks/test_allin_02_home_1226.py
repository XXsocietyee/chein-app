"""allin-02 (12-26): faults a real player met on 首页, 我的, 俱乐部, 帖文 and 模板, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


class AllinHome(unittest.TestCase):
    def test_home_offers_a_club_only_where_hosting_is_open(self):
        home = frame("L01HomeA1.swift")
        self.assertEqual(home.count('session.open("club-apply")'), 1)
        gate = home.index("if L01Live.clubHostingOpen {")
        self.assertLess(gate, home.index('session.open("club-apply")'))

    def test_me_starts_over_for_another_account(self):
        me = frame("L01Me.swift")
        self.assertRegex(me, r"L01MeLive\(account: account, reload: reload\)\s+\.id\(account\.id\)")

    def test_me_keeps_the_shown_profile_when_a_later_read_fails(self):
        live = frame("L01MeLive.swift")
        load = live[live.index("private func load() async {"):live.index("private func refresh() async -> Bool {")]
        self.assertIn("if profile != nil && !L01MeReload.replaces(result) { return }", load)
        self.assertLess(load.index("L01MeReload.replaces(result)"), load.index("live = result"))

    def test_own_posts_say_when_the_next_page_failed(self):
        live = frame("L01MeLive.swift")
        self.assertIn("LazyVStack(alignment: .leading, spacing: 0) {\n                CheinPaperHead(t(\"已发布\"", live)
        more = live[live.index("private func loadMorePosts() async {"):live.index("private func number(")]
        self.assertIn("morePostsFailed = true", more)
        self.assertIn("} else if morePostsFailed {\n                    Button { Task { await loadMorePosts() } }", live)

    def test_own_posts_never_call_a_cut_off_read_empty(self):
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        own = app[app.index("func l01OwnPosts(more: Bool)"):app.index("// MARK: 模板")]
        self.assertIn("controller.pagination.hasLoadedPage, session.account?.id == owner else {", own)
        # The list on screen keeps its controller until a first page came back.
        self.assertLess(own.index("await controller.refresh("), own.index("ownPostsFeed = controller"))

    def test_the_post_feed_goes_past_its_first_page(self):
        feed = frame("L01PostFeed.swift")
        self.assertIn(".task(id: cursor) { await loadOlder(from: cursor) }", feed)
        self.assertIn("olderFailed = true", feed)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("func l01PostsPage(after cursor: L01PostsCursor?) async -> CheinLoad<L01LivePostsPage> {", app)

    def test_the_post_feed_belongs_to_one_person(self):
        feed = frame("L01PostFeed.swift")
        self.assertIn('.task(id: "\\(reloads) \\(source.account?.id ?? 0)") { await load() }', feed)
        load = feed[feed.index("private func load(restart"):feed.index("private func loadOlder(")]
        self.assertLess(load.index("if person != shownFor {"), load.index("await provider.l01PostsPage(after: nil)"))
        self.assertIn("person == shownFor else { return true }", load)

    def test_a_closed_composer_reads_the_posts_again(self):
        closes = ".onChange(of: session.composePresented) { _, open in if !open"
        self.assertIn(closes + " && live != nil { reloads += 1 } }", frame("L01PostFeed.swift"))
        me = frame("L01MeLive.swift")
        self.assertIn(closes + " { composes += 1 } }", me)
        self.assertIn('session.posts.removed.count)-\\(composes)"', me)

    def test_clubs_belong_to_one_person_and_say_when_they_were_not_read(self):
        clubs = frame("L01Clubs.swift")
        self.assertIn('.task(id: "\\(reloads) \\(account.account?.id ?? 0)") { await load() }', clubs)
        self.assertIn("if person != shownFor || live == nil || L01PullKeep.isFailed(live) { live = .loading }", clubs)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("let recommendedRead = directoryAnswer != nil || !home.nearby.isEmpty", app)
        self.assertIn("if value.isEmpty { return recommendedRead ? .empty : .failed(message: \"\") }", app)
        self.assertIn('} else if shown == "error" || recommendedUnread {', clubs)

    def test_templates_say_when_the_games_were_not_read(self):
        page = frame("L01Template.swift")
        self.assertIn("if games.isEmpty && loaded?.gamesRead == false {\n                liveFailed", page)
        app = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("gamesRead: playsAnswer != nil", app)

    def test_voiceover_hears_loading_and_the_outcome_line(self):
        for name in ("L01ClubsKit.swift", "L01Template.swift"):
            self.assertNotIn('Text("Loading")', frame(name))
        self.assertIn("AccessibilityNotification.Announcement(outcome.text(lang)).post()", frame("Shell.swift"))


if __name__ == "__main__":
    unittest.main()
