"""Batch 29, one look for off, missing and empty in discover, messages, posts and channel (look-social 1224).

Each test pins one repair; it fails when the old drawing comes back.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "CheinUI/Sources"


def read(rel):
    return (SRC / rel).read_text(encoding="utf-8")


def body(text, start, length=2400):
    i = text.index(start)
    return text[i:i + length]


class OffButtonOneFade(unittest.TestCase):
    """A switched-off main button fades once, as one picture, after `.compositingGroup()`."""

    def test_post_publish_pill(self):
        part = body(read("L06Messages/U3PostEditor.swift"), "private var publishButton: some View")
        self.assertNotRegex(part, r"Capsule\(style: \.continuous\)\)\s*\n\s*\.opacity\(", "no fade on the label inside the button")
        self.assertRegex(part, r"\.disabled\(!canPublish\)\s*\n(\s*//[^\n]*\n)*\s*\.compositingGroup\(\)\s*\n\s*\.opacity\(canPublish \|\| busy \? 1 : 0\.35\)")

    def test_report_pill(self):
        part = body(read("L06Messages/PeopleKit.swift"), "struct L06PeoplePill: View")
        self.assertNotIn(".opacity(enabled ? 1 : 0.45)", part)
        self.assertRegex(part, r"\.buttonStyle\(L06ChannelViewsPressStyle\(\)\)\s*\n(\s*//[^\n]*\n)*\s*\.compositingGroup\(\)\s*\n\s*\.opacity\(enabled \? 1 : 0\.4\)")

    def test_channel_primary_bar(self):
        part = body(read("L07Discord/Chrome.swift"), "struct DiscordPrimaryBar: View")
        self.assertRegex(part, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(saving \|\| isComplete \|\| !dimsIncomplete \? 1 : 0\.4\)")

    def test_merchant_pill_label(self):
        part = body(read("L02Discover/L02MIParts.swift"), "struct L02MIPillLabel: View", 900)
        self.assertRegex(part, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(dim \? 0\.45 : 1\)")


class MissingCoverDarkCard(unittest.TestCase):
    """A missing, loading or failed picture is the dark card colour with the symbol in ink2, never a light grey."""

    FILES = [
        "L02Discover/L02DiscoverData.swift", "L02Discover/L02InviteCard.swift", "L06Messages/U3PostEditor.swift",
        "L06Messages/ChatLive.swift", "L06Messages/L06TeamInvite.swift", "L06Messages/PostKit.swift",
        "L06Messages/U3ChannelInfoCluster.swift", "L06Messages/ChannelAdmin.swift",
    ]

    def test_placeholders_use_the_card(self):
        bad = []
        for rel in self.FILES:
            for n, line in enumerate(read(rel).splitlines(), 1):
                if "CheinPicturePlaceholder(" in line and "fill: CheinPaper.card, ink: CheinPaper.ink2" not in line:
                    bad.append(f"{rel}:{n}")
        self.assertEqual(bad, [])

    def test_no_light_fill_behind_a_picture(self):
        bad = []
        for rel in self.FILES:
            lines = read(rel).splitlines()
            for n, line in enumerate(lines):
                if "CheinPicture(" not in line and "CheinRemotePicture(" not in line:
                    continue
                window = "\n".join(lines[n:n + 4])
                if re.search(r"secondaryFill|CheinColor\.raised|CheinPaper\.raised", window):
                    bad.append(f"{rel}:{n + 1}")
        self.assertEqual(bad, [])

    def test_invite_cover_has_a_symbol(self):
        text = read("L06Messages/L06TeamInvite.swift")
        self.assertNotRegex(text, r"\} else \{\s*\n\s*CheinPaper\.raised\s*\n")
        self.assertEqual(text.count("CheinPicturePlaceholder(.noAddress, fill: CheinPaper.card, ink: CheinPaper.ink2)"), 2)


if __name__ == "__main__":
    unittest.main()
