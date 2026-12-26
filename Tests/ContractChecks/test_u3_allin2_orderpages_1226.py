import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class U3AllIn2OrderPages1226(unittest.TestCase):
    """Order and wallet pages, second pass (12-26)."""

    def test_refusal_is_read_after_the_page_is_gone_but_never_by_another_account(self):
        s = read('Core/OrderLifecycleProduction.swift')
        send = s.split('let (data, status) = try await guarded.send(request)', 1)[1].split('return data', 1)[0]
        account = send.index('guard current() == captured else { throw OrderLifecycleFailure.stale }')
        refusal = send.index('let refusal = Self.refusal(in: data) { throw refusal }')
        visible = send.index('try check(review, visible: visible)')
        self.assertLess(account, refusal)
        self.assertLess(refusal, visible)
        helper = s.split('static func refusal(in data: Data) -> OrderLifecycleFailure? {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('envelope.code == 200 || envelope.code == 401 || envelope.code == 403', helper)
        release = s.split('private func releaseRefusedCancel(', 1)[1].split('private func readbackScope', 1)[0]
        self.assertIn('Task { @MainActor [weak self]', release)
        t = read('Tests/CoreTests/OrderLifecycleProductionTests.swift')
        self.assertIn('testRefusedCancelAfterLeavingThePageIsStillReadBackAndFreed', t)
        self.assertIn('testRefusedCancelAfterAccountChangeIsNotReadAndKeepsLock', t)

    def test_entry_code_refusal_keeps_only_a_chinese_sentence(self):
        live = read('App/CheinDataL13OrdersLive.swift')
        mapping = live.split('static func entryCode(from coordinator: VerificationCodeCoordinator) -> L13EntryCode {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('L13LiveText.reason(message) ?? L13LiveText.codeFailed', mapping)
        self.assertNotIn('message ?? L13LiveText.codeFailed', mapping)
        t = read('Tests/AppUnitTests/VerificationPresentationAppTests.swift')
        self.assertIn('func testTicketCodeRefusalWithTechnicalTextShowsOurLine()', t)

    def test_pass_refund_refusal_keeps_its_sentence(self):
        s = read('Core/BundleRefundClient.swift')
        self.assertIn('private struct Code: Decodable { let code: Int; let businessCode: String?; let msg: String? }', s)
        self.assertIn('businessCode: header?.businessCode, message: header?.msg)', s)
        self.assertNotIn('businessCode: header?.businessCode, message: nil)', s)
        self.assertIn('if write, status >= 500 || header == nil { throw FreeExploreLaunchFailure.outcomeUnknown }', s)
        self.assertIn('func testRefusalKeepsTheServerSentence()', read('Tests/CoreTests/BNDRefundProgressModelTests.swift'))

    def test_coupon_detail_live_line_leaves_the_well_at_ax_sizes(self):
        s = read('CheinUI/Sources/L13Orders/CouponViews.swift')
        square = s.split('private var squareCode: some View {', 1)[1].split('private var squareWell: some View {', 1)[0]
        self.assertIn('squareWell', square)
        self.assertIn('if liveLineBelow {', square)
        self.assertIn('guard session.data != nil, typeSize.isAccessibilitySize else { return false }', square)
        live = s.split('private var liveCode: some View {', 1)[1].split('private var liveCodeLine: CheinCopy {', 1)[0]
        self.assertIn('if !typeSize.isAccessibilitySize {', live)

    def test_invoice_detail_status_and_timeline_fit_at_ax_sizes(self):
        inv = read('CheinUI/Sources/L14Wallet/L14Invoices.swift')
        detail = inv.split('struct L14InvoiceDetail: View {', 1)[1]
        self.assertIn('@Environment(\\.dynamicTypeSize) private var typeSize', detail.split('var body: some View', 1)[0])
        self.assertIn('AnyLayout(VStackLayout(alignment: .leading, spacing: 4))', detail)
        self.assertIn('statusLayout {', detail)
        rows = read('CheinUI/Sources/L14Wallet/L14Rows.swift')
        timeline = rows.split('struct L14Timeline: View {', 1)[1].split('/// `R.note`', 1)[0]
        self.assertIn('if typeSize.isAccessibilitySize, let meta = step.meta {', timeline)
        self.assertIn('if !typeSize.isAccessibilitySize, let meta = step.meta {', timeline)
        self.assertIn('.accessibilityValue(Text(stateWord(step.state).text(lang)))', timeline)

    def test_large_titles_are_headers_and_stats_stack_at_ax_sizes(self):
        l13 = read('CheinUI/Sources/L13Orders/Components.swift').split('struct L13LargeTitle: View {', 1)[1].split('struct L13Footnote', 1)[0]
        self.assertIn('.accessibilityAddTraits(.isHeader)', l13)
        l14 = read('CheinUI/Sources/L14Wallet/L14Chrome.swift').split('struct L14LargeTitle: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.accessibilityAddTraits(.isHeader)', l14)
        stats = read('CheinUI/Sources/L13Orders/L13Rows.swift').split('struct L13StatRow: View {', 1)[1].split('struct L13SegmentBar', 1)[0]
        self.assertIn('AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))', stats)
        self.assertIn('if !typeSize.isAccessibilitySize, items.count < columns {', stats)


if __name__ == '__main__':
    unittest.main()
