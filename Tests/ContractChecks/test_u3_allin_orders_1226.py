"""UI-3 all-in orders (12-26): repairs found behind taps and states of the orders and wallet pages.

Source guards, one class per repair: each fails when its fault comes back.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / 'App/CheinDataL13OrdersLive.swift'
REFUND = ROOT / 'CheinUI/Sources/L13Orders/RefundView.swift'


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
        self.assertLess(after.index('Self.unanswered(coordinator.attempt(orderID: number))'),
                        after.index('L13LiveText.result(issue'))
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


class EntryCodeRefusalIsASentenceTests(unittest.TestCase):
    """An entry-code refusal shows the server's text only when it is a sentence for people."""

    def test_entry_code_filters_the_server_text(self):
        code = body(read(LIVE), 'static func entryCode(from coordinator:', '// MARK: Coupons')
        self.assertIn('L13LiveText.reason(message, chinese: true) ?? L13LiveText.codeFailed', code)
        self.assertNotIn('message ?? L13LiveText.codeFailed', code)


if __name__ == '__main__':
    unittest.main()
