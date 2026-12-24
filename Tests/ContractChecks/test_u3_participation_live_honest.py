"""ui-3 standard (12-23, column E): participation-detail shows nothing in Release that it cannot back.

- the role card (夜行侦探) and the id-less 定向成绩 rows are preview-only (`feed == nil`);
- 开始游戏 sends the vetted `activityId` / `topicId`, never the registration id in their place (from batch 29 the
  registration id rides only as its own `registrationId` key, digits only: test_look_wallet_1224);
- participation-list offers 我的角色卡 only in previews (live `character` maps back to the list);
- live 取消报名 opens the order directly, without a 取消并退款 confirm that cancels nothing here.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DETAIL = ROOT / 'CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift'
LIST = ROOT / 'CheinUI/Sources/L12Passes/ParticipationListScreen.swift'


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

    def test_list_character_is_preview_only(self):
        src = LIST.read_text(encoding='utf-8')
        self.assertIn('showsCharacter: feed == nil', src)
        menu = src.index('session.open(CheinLink.to("character"))')
        self.assertIn('if feed == nil {', src[menu - 200:menu])
        row = src.index('open("character", [:])')
        self.assertIn('if showsCharacter {', src[row - 250:row])

    def test_list_record_sheet_uses_kit_frame(self):
        src = LIST.read_text(encoding='utf-8')
        self.assertIn('.cheinSheet(item: $picked) { record in', src)
        self.assertNotIn('.sheet(item: $picked)', src)
        self.assertNotIn('.presentationDetents(', src)

    def test_hero_hint_names_a_topic(self):
        self.assertIn('.accessibilityHint((feed?.isTopic == true ? L12Copy.openTopicSource : L12Copy.openSource).text(lang))', self.src)

    def test_live_dates_use_the_html_form(self):
        live = (ROOT / 'App/CheinDataL12PassesLive.swift').read_text(encoding='utf-8')
        self.assertIn('return "\\(parts[1]).\\(parts[2])"', live)
        self.assertIn('return "\\(from) – \\(to)"', live)
        self.assertNotIn('return "\\(from) - \\(to)"', live)


if __name__ == '__main__':
    unittest.main()
