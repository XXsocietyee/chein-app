"""One person, one colour (ui-3, batch 25 pictures).

A member's letter circle takes its colour from the member id, with the same palette and the same rule in 消息
(`L06Lists.personColor`, L06Messages), on the channel page (`L01ChanLook.person`, L01Frame) and in the chat
(`L06ChatFace`). L01Frame and L06Messages cannot import each other, so the two copies are kept equal here.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
PEOPLE = SOURCES / "L06Messages/People.swift"
CHANNEL = SOURCES / "L01Frame/L01Channel.swift"
CHAT_PARTS = SOURCES / "L06Messages/ChatParts.swift"
IMLIST = SOURCES / "L06Messages/IMListView.swift"
LIVE_PAGE = SOURCES / "L01Frame/U3ChannelLivePage.swift"


class PersonLetterColourTests(unittest.TestCase):
    def test_the_two_palettes_are_equal(self):
        # Batch 29: both take the kit's one list, so they cannot drift apart.
        self.assertIn("static let groupColors: [Color] = CheinLetterColor.all\n", PEOPLE.read_text(encoding="utf-8"))
        self.assertIn("static let letters: [Color] = CheinLetterColor.all\n", CHANNEL.read_text(encoding="utf-8"))
        kit = (SOURCES / "CheinDesign/CheinTokens.swift").read_text(encoding="utf-8")
        self.assertIn("public static let all: [Color] = [green, blue, wine, brown, violet, pink, grey]", kit)

    def test_the_rule_is_the_member_id_modulo_the_palette(self):
        self.assertIn("Int(memberID.magnitude % UInt(groupColors.count))", PEOPLE.read_text(encoding="utf-8"))
        self.assertIn("letters[Int(memberID.magnitude % UInt(letters.count))]", CHANNEL.read_text(encoding="utf-8"))

    def test_every_place_of_a_person_uses_it(self):
        self.assertIn("L06Lists.personColor(memberID: member)", CHAT_PARTS.read_text(encoding="utf-8"))
        self.assertIn("L06Lists.personColor(memberID: conversation.peerID ?? 0)", IMLIST.read_text(encoding="utf-8"))
        self.assertIn("L01ChanLook.person(memberID: $0)", LIVE_PAGE.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
