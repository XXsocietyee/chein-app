"""ui-3 standard (12-23, column E): participation-detail shows nothing in Release that it cannot back.

- the role card (夜行侦探) and the id-less 定向成绩 rows are preview-only (`feed == nil`);
- 开始游戏 sends the vetted `activityId` / `topicId`, never the registration id;
- live 取消报名 opens the order directly, without a 取消并退款 confirm that cancels nothing here.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DETAIL = ROOT / 'CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift'


class ParticipationLiveHonestTests(unittest.TestCase):
    def setUp(self):
        self.src = DETAIL.read_text(encoding='utf-8')

    def test_role_rows_are_preview_only(self):
        gate = self.src.index('if feed == nil {\n                        L12PaperSection(title: L12Copy.roleScore')
        role = self.src.index('L12Copy.nightDetective')
        self.assertLess(gate, role)
        self.assertEqual(self.src.count('L12Copy.nightDetective'), 1)

    def test_play_uses_vetted_scope(self):
        self.assertNotIn('"play-session"), params: ["id": record.id]', self.src)
        self.assertIn('session.open(CheinLink.to("play-session"), params: params)', self.src)
        self.assertRegex(self.src, r'record\.isTopic \? "topicId" : "activityId"')
        self.assertIn('record.tab == 1 || record.tab == 2', self.src)

    def test_live_cancel_opens_the_order(self):
        body = re.search(r'title: L12Copy\.cancelSignup\.text\(lang\).*?\}\)', self.src, re.S).group(0)
        self.assertIn('if feed != nil {\n                                            session.open(CheinLink.to("order-detail")', body)


if __name__ == '__main__':
    unittest.main()
