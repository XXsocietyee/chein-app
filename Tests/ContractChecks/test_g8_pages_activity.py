"""G8-pages activity group: source contracts only (no Swift compile, no UI run).

Each assertion pins one fix recorded in docs/parity-g8/pages/activity.md against the
WeChat mini-program (chengyinhub-xcx) copy, rule or theme it mirrors.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G8PagesActivityParity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']

    def zh(self, key):
        return self.catalog[key]['localizations']['zh-Hans']['stringUnit']['value']

    def test_mp_copy_in_catalog(self):
        expected = {
            # pages/activity/list (utils/activity-status.js, merchant-official-channel.js, list/index.wxml:71)
            'official.status.offline': '已下线',
            'official.informationReasonUnknown': '关键承接方缺失，待补位',
            'official.card.collectiveUnknown': '全城已点亮 --%',
            # scene-play-activity-detail (index.js:256/308/62/63/274)
            'activity.clubRequired': '来自俱乐部的活动，加入后查看',
            'activity.hero.whenTbd': '时间待定',
            'activity.ticket.priceTbd': '价格待定',
            'activity.ticket.left %lld': '剩余 %lld 张',
            'activityAssociated.meta.players %@': '%@人',
            'activityAssociated.meta.minutes %@': '%@ 分钟',
        }
        for key, value in expected.items():
            with self.subTest(key=key):
                self.assertEqual(self.zh(key), value)
        strings = json.loads(read('tools/g8_pages_strings/activity.json'))
        self.assertEqual(set(expected), set(strings))

    def test_official_list_rules(self):
        core = read('Core/OfficialEventContracts.swift')
        self.assertIn('if status == 9 { return "official.status.offline" }', core)
        card = read('App/OfficialEventComponents.swift').split('struct OfficialEventCard: View', 1)[1].split('struct OfficialFlowSurface', 1)[0]
        self.assertIn('if event.status != 0 { OfficialEventStatusLabel(', card)
        self.assertIn('if showsPaused && event.paused', card)
        self.assertEqual(card.count('.foregroundStyle(CYColor.warningText)'), 3)
        browser = read('App/OfficialEventsBrowserView.swift')
        # f20cadc18 (MP full-bleed oe-card): list rows are the browser's own OfficialEventPhotoCard. It shows the status
        # only when status != 0 and never shows 已暂停 (the list's old showsPaused: false).
        self.assertIn('OfficialEventPhotoCard(event: event, offline: reader.isOfflineExample)', browser)
        self.assertNotIn('OfficialEventCard(event:', browser)
        photo = browser.split('private struct OfficialEventPhotoCard: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('if event.status != 0 {\n                OfficialEventStatusLabel(status: event.status, key: event.statusKey)', photo)
        self.assertNotIn('paused', photo.lower())
        self.assertEqual(photo.count('.foregroundStyle(CYColor.warningText)'), 2)
        self.assertIn('retriesForbidden: privateList', browser)
        issue = read('App/OfficialEventComponents.swift').split('struct OfficialIssueView', 1)[1].split('private var symbol', 1)[0]
        self.assertIn('} else if retriesForbidden, case .forbidden = issue, let retry {', issue)

    def test_activity_detail_rules(self):
        view = read('App/ActivityDetailView.swift')
        gate = view.split('private func clubGate(', 1)[1].split('@ViewBuilder private func requiredClubAction', 1)[0]
        self.assertIn('if let message = ActivityPresentation.nonempty(message) { Text(verbatim: message) }', gate)
        self.assertNotIn('activity.clubRequiredHint', gate)
        action = view.split('@ViewBuilder private func requiredClubAction', 1)[1].split('private func detailContent', 1)[0]
        self.assertIn('Text("activity.cancelled.backToList")', action)
        self.assertIn('private func canReview(_ detail: ActivityDetail) -> Bool { true }', view)
        self.assertIn('isMerchantViewer ? .merchant : .player', view)
        self.assertIn(".cyPushedChrome(domain: session.account?.userType == 2 ? .merchant : .player)", view)
        self.assertIn('Text("activity.hero.whenTbd")', read('App/E1ActivityDetailParts.swift'))
        self.assertIn('Text("activity.pinned.going \\(people.registrationCount ?? 0)")', read('App/ActivityPeopleSection.swift'))
        plays = read('App/ActivityAssociatedPlaysSection.swift')
        self.assertIn('activityAssociated.meta.players', plays)
        self.assertNotIn('LabeledContent("activityAssociated.durationMinutes")', plays)
        self.assertIn('appLocalized("activity.ticket.priceTbd", locale: locale)', read('App/ActivityPresentationComponents.swift'))

    def test_registration_sheet_rules(self):
        sheet = read('App/RegistrationSheetView.swift')
        self.assertNotIn('已选择参与人', sheet)
        self.assertNotIn('Text("registration.form.inventoryUnknown")', sheet)
        # official-detail: merchant viewers get theme-merchant (MP official-detail/index.wxml:1).
        official = read('App/OfficialEventDetailView.swift')
        self.assertIn('.cyPushedChrome(domain: viewerDomain)', official)
        self.assertIn("viewerDomain: session.account?.userType == 2 ? .merchant : .player", read('App/MPReviewedPageScreen.swift'))


if __name__ == '__main__':
    unittest.main()
