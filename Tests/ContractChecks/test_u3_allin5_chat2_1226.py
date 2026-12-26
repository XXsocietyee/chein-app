"""chat2-1226 (all-in 5): late answers, notice clicks and report states of the live chats."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


CHAT = "CheinUI/Sources/L06Messages/ChatLive.swift"
CHANNEL = "CheinUI/Sources/L01Frame/U3ChannelLivePage.swift"


class LateAnswerTests(unittest.TestCase):
    """LATE L06-1 and L01-2: an answer that comes after the player moved on changes nothing on the new page."""

    def test_hide_closes_only_the_chat_still_on_screen(self):
        src = body(read(CHAT), "func hideLive()")
        self.assertIn("if outcome == .done && live.onScreen { session.back() }", src)
        self.assertNotIn("if outcome == .done { session.back() }", src)

    def test_club_chat_opens_only_where_it_was_asked(self):
        src = body(read(CHANNEL), "private func open(_ room: Room, club: U3ChannelLiveClub)")
        before = src.index("let root: String = session.rootID")
        ask = src.index("await store.clubChat(club.id)")
        check = src.index("guard session.rootID == root, session.stack == depth else")
        opens = src.index('place.open("channel-chat"')
        self.assertLess(before, ask)
        self.assertLess(ask, check)
        self.assertLess(check, opens)
        self.assertIn("let depth: [String] = session.stack", src)


class NoticeClickTests(unittest.TestCase):
    """FN F-im row 49: opening an official notice's card counts its click (`bcId`), best effort and signed in."""

    def test_adapter_counts_through_the_reader(self):
        src = body(read("App/CheinDataL06MessagesLive.swift"), "func noticeOpened(broadcastID id: Int) async")
        self.assertIn("session.account != nil", src)
        self.assertIn("await session.messagingReader.reportBroadcastClick(id: id)", src)
        cards = read("App/CheinDataL06MessagesLive.swift")
        self.assertEqual(cards.count("broadcastID: card.broadcastID"), 2)

    def test_page_counts_only_when_the_card_opens(self):
        src = read(CHAT)
        self.assertEqual(src.count("if let notice = bubble.noticeID { live.noticeOpened(notice) }"), 2)
        live = read("CheinUI/Sources/L06Messages/U3ChatLive.swift")
        self.assertIn("bubble.noticeID = card.broadcastID", live)
        self.assertIn("func noticeOpened(broadcastID: Int) async {}", live)


class ReportEntryTests(unittest.TestCase):
    """FN F-im row 22: the system chat's 我的举报 shows the real count of new report updates."""

    def test_adapter_reads_the_existing_unread_reader(self):
        src = body(read("App/CheinDataL06MessagesLive.swift"), "func reportUnread() async -> Int?")
        # requests-1226: decided by ui-3, the count is the newest row per report (as the mini-program), so the adapter reads
        # the same notifications with the same read grant itself instead of the bridge's every-row count.
        self.assertIn("service.readsEnabled", src)
        self.assertIn("service.notifications(token: token)", src)
        self.assertIn("Self.newestReportUnread(rows)", src)
        self.assertIn("session.account?.id == owner", src)

    def test_page_draws_no_made_up_figure_live(self):
        src = read("CheinUI/Sources/L06Messages/ChatView.swift")
        badge = body(src, "var reportBadge: Int? {")
        self.assertIn("guard live.isOn else { return 1 }", badge)
        self.assertIn("guard let count = live.reportUnread, count > 0 else { return nil }", badge)
        self.assertNotIn('if !live.isOn {\n                    Text("1")', src)
        self.assertIn("await live.readReportUnread()", read(CHAT))


if __name__ == "__main__":
    unittest.main()
