"""Thirteenth group, area channel (12-26): the live channel page in English and for VoiceOver."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L01 = ROOT / "CheinUI" / "Sources" / "L01Frame"


def read(name: str) -> str:
    return (L01 / name).read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    start = source.index(signature)
    depth = 0
    for index in range(source.index("{", start), len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return source[start:index + 1]
    raise AssertionError(signature)


class MessagesListMuteWords(unittest.TestCase):
    """The 消息 list holds direct, team and group chats: its unmute word names no channel."""

    def test_list_unmute_is_not_channel(self):
        page = read("U3ChannelLivePage.swift")
        title = body(page, "private func muteTitle(")
        self.assertNotIn("Unmute channel", title)
        self.assertIn("Self.unmute", title)
        self.assertIn('static let unmute = CheinCopy(zh: "恢复提醒", en: "Unmute")', page)

    def test_club_room_menu_keeps_channel_words(self):
        menu = body(read("U3ChannelLivePage.swift"), "private func roomMenu(")
        self.assertIn('en: "Unmute channel"', menu)
        self.assertIn('en: "Mute channel"', menu)

    def test_mute_toasts_are_one_pair(self):
        page = read("U3ChannelLivePage.swift")
        self.assertIn('en: "Do Not Disturb on"', page)
        self.assertIn('en: "Do Not Disturb off"', page)
        self.assertNotIn("Do Not Disturb turned off", page)


class DecorationHiddenFromVoiceOver(unittest.TestCase):
    """Tiles, pills, the lift menu and swipe actions read their words, not the symbol's name too."""

    def test_symbols_beside_words_are_hidden(self):
        channel = read("L01Channel.swift")
        for signature in ("struct L01ChanTile: View", "struct L01ChanPill: View"):
            part = body(channel, signature)
            self.assertIn(".accessibilityHidden(true)", part, signature)
        lift = body(channel, "private var menu: some View")
        self.assertIn(".accessibilityHidden(true)", lift)
        action = body(channel, "private func actionButton(")
        self.assertIn(".accessibilityHidden(true)", action)


if __name__ == "__main__":
    unittest.main()
