"""MP pages/activity/baoming/baoming.wxml:243-280 waitlist card copy (mp-activity r3)."""
import json
import pathlib
import unittest
ROOT = pathlib.Path(__file__).resolve().parents[2]

class WaitlistCardMPCopy(unittest.TestCase):
    def test_zh_values_match_mp_card(self):
        entries = json.loads((ROOT / 'Resources/Localizable.xcstrings').read_text())['strings']
        expected = {
            'title': '候补状态', 'loading': '正在读取候补状态…',
            'state.OFFERED': '名额已为你保留', 'state.WAITING': '候补排队中',
            'state.CLAIMED': '已生成待支付报名单', 'state.CONVERTED': '报名已确认',
            'detail.WAITING': '有名额时系统会按加入顺序保留，请稍后回来刷新。',
            'detail.CONVERTED': '支付结果已确认，名额已转为正式报名。',
            'refresh': '刷新状态', 'cancel': '退出候补', 'releaseOffer': '放弃名额', 'rejoin': '重新加入候补',
        }
        for key, zh in expected.items():
            loc = entries['registration.waitlist.' + key]['localizations']
            self.assertEqual(loc['zh-Hans']['stringUnit']['value'], zh, key)
            self.assertTrue(loc['en']['stringUnit']['value'], key)

    def test_card_labels_follow_state(self):
        view = (ROOT / 'App/RegistrationSheetView.swift').read_text()
        section = view.split('private var waitlistSection: some View {')[1].split('private func reloadCoupons')[0]
        self.assertIn('"registration.waitlist.detail." + status.state.rawValue', section)
        self.assertIn('Button("registration.waitlist.releaseOffer", role: .destructive)', section)
        # ui-3 checkout look: the action is a row of the 候补 group (CheckoutView.waitAction), same key per state.
        self.assertIn('RegistrationPaperAction("registration.waitlist.rejoin"', section)
        self.assertEqual(section.count('.accessibilityIdentifier("registration.waitlist.cancel")'), 2)

if __name__ == '__main__': unittest.main()
