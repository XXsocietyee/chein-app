"""G8-pages mine-settings: MP-verbatim copy for 我的 / 设置 / 关于 / 营销消息与优惠券. Source checks only."""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def zh(table, key):
    strings = json.loads(read('Resources/%s.xcstrings' % table))['strings']
    return strings[key]['localizations']['zh-Hans']['stringUnit']['value']


class G8PagesMineSettings(unittest.TestCase):
    def test_strings_are_mp_verbatim(self):
        expected = {
            'g8.mine.collection.medals': '勋章',
            'g8.settings.invoice': '发票',
            'g8.marketing.loading': '正在加载…',
            'account.mine.tab.projects': '我的',
            'settingsNative.about.privacyGuide': '隐私保护指引',
            'fixr9.ap.mine.signedOutTitle': '登录后查看我的主页',
            'compliance.marketing': '营销消息与优惠券',
            'settings.deregister.row': '账号注销',
            'settings.signOut': '退出账号',
        }
        for key, value in expected.items():
            self.assertEqual(zh('Localizable', key), value, key)
        self.assertEqual(zh('MemberProfile', 'member.card.streak'), '连续探索：')
        self.assertEqual(zh('MemberProfile', 'member.card.days'), '天')
        self.assertEqual(json.loads(read('tools/g8_pages_strings/mine-settings.json'))['g8.settings.invoice'], ['Invoices', '发票'])

    def test_mine_rules(self):
        src = read('App/MemberHomeHeader.swift')
        self.assertIn('if let knownLevel, knownLevel > 0 {', src)
        # de13d8e3 paints 连续探索 once, on the identity header, not again under 成就.
        self.assertEqual(src.count('Label { Text("member.card.streak", tableName: "MemberProfile") }'), 1)
        self.assertNotIn('member.achievements.streak', src)
        self.assertNotIn('member.about.joinDate', src)
        self.assertNotIn('Text("profile.selfGrowth.streak")', src)
        self.assertNotIn('"checkmark.circle.fill" : "lock.fill"', src)
        self.assertIn('static func symbol(_ kind: MemberBenefit.Kind) -> String', src)
        self.assertIn('"g8.mine.collection.medals"', read('App/ProfileAccountLinks.swift'))
        welcome = read('App/WelcomeView.swift')
        self.assertIn('.cyDomainPageBackground()', welcome.split('private var signedOutMine')[1].split('/// Launch welcome')[0])

    def test_settings_and_marketing(self):
        self.assertIn('Label { Text("g8.settings.invoice") }', read('App/SettingsInvoiceEntry.swift'))
        views = read('App/AccountComplianceViews.swift')
        self.assertIn('destination == .marketing ? "g8.marketing.loading"', views)
        marketing = views.split('private var marketing: some View')[1].split('private func sendMarketing')[0]
        self.assertIn('if !model.state.marketingUnresolved.isEmpty {\n                Button("compliance.refresh")', marketing)


if __name__ == '__main__':
    unittest.main()
