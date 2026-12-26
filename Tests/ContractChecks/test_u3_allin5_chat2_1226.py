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


if __name__ == "__main__":
    unittest.main()
