"""Source contracts for w2-04 mycanyu/mycanyuinfo parity; not Swift compiler or UI evidence."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class ParticipationParityChecks(unittest.TestCase):
    def setUp(self):
        self.core = read('Core/ParticipationParity.swift')
        self.views = read('App/ParticipationParityViews.swift')
        self.journey = read('App/PlayerJourneyViews.swift')

    def test_list_uses_fill_tabs_and_source_status_filter(self):
        history = self.journey.split('@MainActor struct ParticipationHistoryView: View {', 1)[1].split('private struct ParticipationRow: View {', 1)[0]
        self.assertIn('.cyAdaptiveSegmented().accessibilityIdentifier("playerJourney.filter")', history)
        self.assertNotIn('.pickerStyle(.menu)', history)
        self.assertIn('rows.filter { filter.matches($0) }', history)
        self.assertIn('LocalizedStringKey(filter.emptyTitleKey)', history)
        # mp-states r3: MP mycanyu.wxml cy-empty is title only; the invented sub line was removed on purpose.
        self.assertNotIn('LocalizedStringKey(filter.emptyDetailKey)', history)

    def test_refresh_snapshot_is_silent_but_unauthorized_still_clears(self):
        history = self.journey.split('@MainActor struct ParticipationHistoryView: View {', 1)[1].split('private struct ParticipationRow: View {', 1)[0]
        self.assertIn('if error as? APIError == .unauthorized { rows = nil; resetPresentation() }', history)
        self.assertIn('issue = rows == nil ? ParticipationLoadIssue(error, detail: false) : nil', history)
        self.assertIn('Text("playerJourney.parity.refreshing")', history)
        self.assertNotIn('playerJourney.refreshFailed', history)

    def test_status_projection_keeps_shared_summary_unchanged(self):
        shared = read('Core/OrderLifecycleContracts.swift')
        # firstSuccessfulScanAt joined the shared order contract on purpose for the live first-scan timeline step
        # (2bfc96bfc). The shared summary state still never reads it, and the participation projection keeps reading
        # its own parity field, not the shared one.
        summary = shared.split('func summary(now: Date = Date()) -> OrderLifecycleSummary {', 1)[1].split('func timeline(', 1)[0]
        self.assertNotIn('firstSuccessfulScanAt', summary)
        self.assertNotIn('order.firstSuccessfulScanAt', self.core)
        self.assertNotIn('cancelTime', shared)
        for text in ['let base = order.summary(now: now).state',
                     'OrderLifecycleTime.date(parity.activityCancelTime) != nil',
                     'order.paymentStatus == 2, OrderLifecycleTime.date(parity.firstSuccessfulScanAt) != nil',
                     '!parity.isFree, order.refundable == false']:
            self.assertIn(text, self.core)
        self.assertLess(self.core.index('case .manualRefund, .refunding, .refunded'), self.core.index('parity.activityCancelTime) != nil'))

    def test_cancel_visibility_is_display_only(self):
        for text in ['URLSession', 'transport.send', 'HTTPTransport', 'Task {', 'UserDefaults', 'func cancel(', 'func refund(']:
            self.assertNotIn(text, self.core)
            self.assertNotIn(text, self.views)
        detail = self.journey.split('@MainActor struct ParticipationDetailView: View {', 1)[1].split('@MainActor struct CompletedPlayHistoryView', 1)[0]
        self.assertIn('OrderLifecycleView(id: id, coordinator: lifecycle).id(lifecycle.scope)', detail)
        # MP footer (9fc5c13dc): 取消参与 is drawn only when the source allows a cancel, and it only opens the existing
        # order screen; the old always-on 订单进度 link is not part of the MP page.
        cancel = detail.split('@ViewBuilder private func footerSecondaryActions(_ detail: ParticipationDetail) -> some View {', 1)[1]
        self.assertIn('if detail.sourceCanCancel() {\n            NavigationLink { OrderLifecycleView(id: id, coordinator: lifecycle).id(lifecycle.scope) } label: {\n                Text("pp9.participation.cancel")', cancel)
        self.assertEqual(detail.count('OrderLifecycleView('), 1)
        self.assertIn('if detail.showsContactService() {', detail)
        self.assertIn('order.refundable == true', self.core)
        # 需修改 shows 去修改 and hides 取消参与 / 联系客服. Cancel and 开始游戏 stay on their existing paths.
        contracts = read('Core/PlayerJourneyContracts.swift')
        self.assertIn('needsModification = raw["displayStatus"].text == "需修改"', contracts)
        self.assertIn('guard !needsModification else { return false }', self.core)
        self.assertIn('!sourceCanCancel(now: now) && !needsModification', self.core)
        # The fixed footer is the design-system bottom CTA now; 开始游戏 lost its glyphs, same two targets.
        bottom = detail.split('.cyBottomCTA {', 1)[1].split('.navigationDestination(item: $merchantApplyID)', 1)[0]
        self.assertIn('if let target = detail.record.playEntry {\n                            Button("playerJourney.start") { open(.play(target)) }', bottom)
        self.assertIn('} else {\n                            Button("playerJourney.start") { open(.ticketWallet) }', bottom)
        # a11y-dt r3: 取消参与 / 去修改 / 联系客服 live in footerSecondaryActions (bar below AX sizes, last list section at AX).
        self.assertIn('footerSecondaryActions(detail)', bottom)
        footer = detail.split('@ViewBuilder private func footerSecondaryActions(_ detail: ParticipationDetail) -> some View {', 1)[1].split('private func lifecycleLink(', 1)[0]
        modify = footer.split('if detail.needsModification {', 1)[1]
        self.assertEqual(footer.count('if detail.needsModification {'), 1)
        self.assertIn('Button("participation.editMerchantApply") {', modify)
        self.assertIn('guard id > 0 else { return }', modify)
        self.assertIn('merchantApplyID = id', modify)
        self.assertNotIn('POST', modify)
        self.assertNotIn('open(.play', modify)
        self.assertNotIn('open(.ticketWallet)', modify)
        destination = detail.split('.navigationDestination(item: $merchantApplyID)', 1)[1].split('.task(id: reader.scope)', 1)[0]
        self.assertIn('MPReviewedPageScreen(page: "pages/topic/merchantapply/index", query: ["mode": "1", "id": String(registrationID)])', destination)
        self.assertNotIn('公告', detail)
        self.assertNotIn('open-type', detail)
        self.assertNotIn('playerJourney.modifyNeedsReview', detail)
        catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']['participation.editMerchantApply']
        self.assertEqual(set(catalog['localizations']), {'en', 'zh-Hans'})
        self.assertEqual(catalog['localizations']['zh-Hans']['stringUnit']['value'], '去修改')

    def test_detail_header_stats_and_fixed_rules(self):
        detail = self.journey.split('@MainActor struct ParticipationDetailView: View {', 1)[1].split('@MainActor struct CompletedPlayHistoryView', 1)[0]
        # The header became the MP order info card (title row + card with 最终节点), the stats their own two cells, and
        # the first load the detail skeleton with the same words (9fc5c13dc).
        self.assertIn('ParticipationDetailInfoCard(detail: detail)', detail)
        self.assertIn('CYSkeleton(variant: .detail, label: "playerJourney.parity.detailLoading")', detail)
        self.assertIn('Text("playerJourney.parity.fixedRules")', detail)
        info = self.journey.split('private struct ParticipationDetailInfoCard: View {', 1)[1].split('private extension View {', 1)[0]
        self.assertIn('if let node = detail.nodeName {\n                factRow(MPAsset.FeatureIcon.dCyinfo1, "playerJourney.parity.finalNode", node)', info)
        self.assertIn('if detail.showOrderStats {\n                    ParticipationOrderStats(detail: detail, stacked: typeSize.isAccessibilitySize)', detail)
        stats = self.journey.split('private struct ParticipationOrderStats: View {', 1)[1].split('\n}\n', 1)[0]
        # Live page pendingOrderText / verifiedOrderText / totalOrderText: an unknown count paints 0, not a dash.
        for count in ['let pending = detail.pending.map(String.init) ?? "0"', 'let verified = detail.verified.map(String.init) ?? "0"',
                      'let total = detail.total.map(String.init) ?? "0"']:
            self.assertIn(count, stats)
        self.assertIn('"playerJourney.parity.people \\(pending)"', stats)
        self.assertIn('"playerJourney.parity.peopleRatio \\(verified) \\(total)"', stats)
        self.assertIn('ProfileParticipationSchedule(', self.views)
        self.assertIn('Text("playerJourney.parity.countdown \\(days)")', self.views)

    def test_fragment_bilingual_and_merged(self):
        fragment = json.loads(read('Resources/W204ParticipationLocalizations.fragment.json'))['strings']
        catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        # mp-mine B K50 mycanyuinfo: +3 countdown (hours / 活动) and +2 链接已失效 · 返回 keys.
        self.assertEqual(len(fragment), 27)
        for key, entry in fragment.items():
            self.assertEqual(set(entry['localizations']), {'en', 'zh-Hans'})
            self.assertEqual(catalog.get(key), entry, key)
        zh = lambda key: fragment[key]['localizations']['zh-Hans']['stringUnit']['value']
        self.assertEqual(zh('playerJourney.parity.listFailed'), '参与记录没能打开')
        self.assertEqual(zh('playerJourney.parity.filteredEmpty'), '当前筛选暂无参与记录')
        # MP player-facing rules sentence (component wxml:113, PLY-23-5).
        self.assertTrue(zh('playerJourney.parity.fixedRules').startswith('退出与暂停规则：'))
        used = set(re.findall(r'"(playerJourney\.parity\.[A-Za-z.]+)"', self.core + self.views + self.journey))
        used = {key for key in used if not key.endswith('.')}
        self.assertFalse(used - {key.split(' ')[0] for key in fragment}, used)

    def test_core_tests_present(self):
        tests = read('Tests/CoreTests/ParticipationParityTests.swift')
        # mp-mine B K50 mycanyuinfo: +1 gone-record (403 / 404) test; QA-483: +2 list state, cancel.
        self.assertEqual(len(re.findall(r'func test\w+\(', tests)), 12)


if __name__ == '__main__':
    unittest.main()
