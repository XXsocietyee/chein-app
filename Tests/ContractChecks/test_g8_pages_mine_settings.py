"""G8-pages mine-settings: MP-verbatim copy and row order for 我的 / 设置 / 关于 / 营销消息与优惠券. Source checks only."""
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
            'settingsNative.about.privacyGuide': '隐私保护指引',
            'g8.marketing.loading': '正在加载…',
            'g8.marketing.loadFailed': '营销同意状态加载失败',
            'g8.marketing.notUpdated': '营销同意状态未更新',
            'g8.marketing.retry': '重试',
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

    def test_mine_header_follows_profile_rules(self):
        src = read('App/MemberHomeHeader.swift')
        self.assertIn('Text("member.card.streak", tableName: "MemberProfile")', src)
        self.assertIn('if showsStats {', src)
        self.assertIn('if let knownLevel, knownLevel > 0 {', src)
        self.assertIn('if let cityName {', src)
        self.assertIn('snapshot.rows.filter { $0.kind != .publishCoupons }', src)
        self.assertNotIn('"checkmark.circle.fill" : "lock.fill"', src)
        self.assertIn('.cyDomainPageBackground()', read('App/WelcomeView.swift').split('private var signedOutMine')[1].split('/// Launch welcome')[0])

    def test_settings_rows_follow_shezhi_order(self):
        src = read('App/SettingsView.swift')
        form = src[src.index('accountHeader\n'):src.index('SettingsSignOutEntry(session: session)')]
        order = [
            'SettingsIdentityApplicationEntries(', '"social.guide.title"', 'ProfileSettingsFavoritesEntry(',
            'SettingsInvitePromoEntry()', 'SettingsPrivacyLocationEntry(', 'NPCChatDataReadSettingsEntry(',
            '.only(.marketing)', 'SettingsPostGovernanceEntry(', 'ProfileComplaintPreparationLink(',
            'MemberScoreAppealSettingsEntry(', 'SettingsInvoiceEntry(', '.only(.mpTail)',
            'AccountRoleSections(', 'NativeNotificationPermissionEntry()', '"settings.language"',
            'SettingsSupportSafetyEntry()', '.only(.appExtras)',
        ]
        positions = [form.index(token) for token in order]
        self.assertEqual(positions, sorted(positions))
        support = read('App/SettingsSupportSections.swift')
        self.assertIn('case .mpTail: return type == .userAgreement', support)
        self.assertIn('if part == .mpTail { compliance }', support)
        self.assertIn('Label { Text("g8.settings.invoice") }', read('App/SettingsInvoiceEntry.swift'))

    def test_about_and_marketing(self):
        self.assertIn('LocalizedStringKey("settingsNative.about.privacyGuide")', read('App/SettingsAboutView.swift'))
        self.assertIn('Lucide 图标 · ISC License', read('Core/SettingsAboutContracts.swift'))
        self.assertIn('ForEach(SettingsSourceAttribution.licenses)', read('App/SettingsSupportSections.swift'))
        views = read('App/AccountComplianceViews.swift')
        for token in ['Text("g8.marketing.loading")', '"g8.marketing.notUpdated" : "g8.marketing.loadFailed"',
                      '"g8.marketing.retry" : "compliance.refresh"', 'var showsMarketingEntry = true',
                      'var showsCancellationEntry = true']:
            self.assertIn(token, views)


if __name__ == '__main__':
    unittest.main()
