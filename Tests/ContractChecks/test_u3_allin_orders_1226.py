"""UI-3 all-in orders (12-26): repairs found behind taps and states of the orders and wallet pages.

Source guards, one class per repair: each fails when its fault comes back.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / 'App/CheinDataL13OrdersLive.swift'
REFUND = ROOT / 'CheinUI/Sources/L13Orders/RefundView.swift'
L13 = ROOT / 'CheinUI/Sources/L13Orders'
L14 = ROOT / 'CheinUI/Sources/L14Wallet'


def read(path):
    return path.read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class UnansweredWriteIsNeverFailedTests(unittest.TestCase):
    """A cancel / refund sent without an answer is unknown, never 网络异常 nor 退款申请未提交."""

    def test_live_checks_the_attempt_before_the_issue(self):
        run = body(read(LIVE), 'private func runLifecycle(', 'private func currentLifecycle(')
        after = run[run.index('await coordinator.confirm(reviewID: review.id)'):]
        self.assertIn('Self.outcome(issue, refused: coordinator.wasRefusedByServer', after)
        outcome = body(read(LIVE), 'static func outcome(', 'static func unanswered(')
        refused = outcome.index('if refused { return .refused(message: L13LiveText.reason(server) ?? L13LiveText.refused) }')
        self.assertLess(refused, outcome.index('if unanswered(attempt) { return .unknown }'))
        self.assertLess(outcome.index('if unanswered(attempt) { return .unknown }'), outcome.index('L13LiveText.result(issue'))
        rule = body(read(LIVE), 'static func unanswered(', 'private func currentLifecycle(')
        self.assertIn('case .submitted, .outcomeUnknown:\n            return true', rule)

    def test_refund_page_does_not_show_not_submitted_for_unknown(self):
        submit = body(read(REFUND), 'case .unknown:', '                return\n')
        self.assertNotIn('live = "failed"', submit)
        self.assertIn('session.l13LoadOrder(data, id: id)', submit)
        self.assertIn('L13LiveCopy.writeUnknown', submit)


class RefusalKeepsOnlyAChineseSentenceTests(unittest.TestCase):
    """A refusal shows the server's sentence only on a Chinese page, with Chinese characters, at most 80."""

    def test_reason_filter(self):
        rule = body(read(LIVE), 'static func reason(_ server: String?', 'static func result(')
        self.assertIn('guard chinese, let text = PlayerSafeMessage.display(server), text.count <= 80', rule)
        self.assertIn('lowered.contains("exception") || lowered.contains("error")', rule)

    def test_no_raw_server_message_reaches_a_refusal(self):
        result = body(read(LIVE), 'static func result(_ issue: OrderLifecycleCoordinatorIssue', '\n    }\n}')
        self.assertNotIn('server ??', result)
        self.assertEqual(result.count('reason(server) ??'), 2)


class LargestTextTests(unittest.TestCase):
    """AX5: the failed entry code grows with its text; the order footer stacks its two buttons."""

    def test_failed_code_box_grows_at_ax_sizes(self):
        face = read(L13 / 'TicketViews.swift')
        box = body(face, 'private var codeBox: some View {', 'private var codeContent: some View {')
        self.assertIn('if typeSize.isAccessibilitySize && qr == "error" {', box)
        self.assertIn('.frame(minWidth: 176, maxWidth: .infinity, minHeight: 176)', box)
        self.assertNotIn('codeContent\n                    .frame(width: 176, height: 176)\n                    .background', face)

    def test_order_footer_stacks_at_ax_sizes(self):
        footer = body(read(L13 / 'OrderDetailView.swift'), 'private var footer: some View {', 'private var entryButton')
        self.assertIn('typeSize.isAccessibilitySize\n                    ? AnyLayout(VStackLayout(spacing: CheinRadius.s))', footer)


class VoiceOverTests(unittest.TestCase):
    """The wallet banner icon is decoration; the coupon skeleton says it is loading."""

    def test_banner_icon_is_hidden(self):
        banner = body(read(L14 / 'L14Chrome.swift'), 'Image(systemName: "exclamationmark.triangle")', 'VStack(alignment: .leading')
        self.assertIn('.accessibilityHidden(true)', banner)

    def test_coupon_skeleton_keeps_its_loading_label(self):
        loading = body(read(L13 / 'CouponViews.swift'), 'case "loading":', 'case "error":')
        self.assertNotIn('accessibilityLabel', loading)


if __name__ == '__main__':
    unittest.main()
