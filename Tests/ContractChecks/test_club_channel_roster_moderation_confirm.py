"""mp-club r3 pass 117: channel roster remove / ban / unban ask first, as MP pages/club/governance does."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
VIEW = ROOT / "App/ClubChannelMessagingView.swift"


class ClubChannelRosterModerationConfirmTests(unittest.TestCase):
    def setUp(self):
        source = VIEW.read_text(encoding="utf-8")
        start = source.index("public struct ClubChannelMemberRosterSheet")
        end = source.index("// MARK: - Club Detail Host Entry")
        self.roster = source[start:end]

    def test_swipe_actions_only_open_a_prompt(self):
        body = self.roster[: self.roster.index("private struct ChannelRosterModerationPrompts")]
        for call in ["coordinator.removeMember(", "coordinator.banMember(", "coordinator.unbanMember("]:
            self.assertNotIn(call, body)
        self.assertIn("pendingRemoval = member", body)
        self.assertIn("pendingBan = member", body)
        self.assertIn("pendingUnban = ban", body)

    def test_ban_needs_a_typed_reason(self):
        self.assertNotIn("defaultSentence", self.roster)
        self.assertIn(".disabled(trimmedBanReason.isEmpty)", self.roster)
        self.assertIn("reasonText: reason,", self.roster)
        self.assertIn("封禁后对方立即失去成员身份与群聊入口", self.roster)

    def test_unban_sends_the_note_not_a_canned_english_reason(self):
        self.assertNotIn("Unbanned by club admin", self.roster)
        self.assertRegex(self.roster, re.compile(r"unbanMember\(banRow: ban, reason: note,"))

    def test_prompts_are_attached(self):
        self.assertIn(".modifier(\n                ChannelRosterModerationPrompts(", self.roster)


if __name__ == "__main__":
    unittest.main()
