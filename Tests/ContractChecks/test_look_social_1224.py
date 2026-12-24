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


if __name__ == "__main__":
    unittest.main()
