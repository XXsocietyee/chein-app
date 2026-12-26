import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class U3AllIn4Refund1226Locks(unittest.TestCase):
    """QA-534: a refused refund and an old lock go only after a fresh read shows the order untouched."""

    def test_refused_refund_needs_an_unchanged_refundable_readback(self):
        s = read('Core/OrderLifecycleProduction.swift')
        body = between(s, 'private func releaseRefusedRefund(', 'public static let oldLockAge')
        self.assertIn('review.action == .refund', body)
        self.assertIn('readOrder(review.detail.id)', body)
        self.assertIn('readback == review.detail', body)
        self.assertIn('isReviewable(.refund, detail: readback)', body)
        self.assertIn('if case .response = failure { await releaseRefusedRefund(record, review: review) }', s)

    def test_old_lock_needs_a_fresh_read_and_age_and_never_frees_a_payment(self):
        s = read('Core/OrderLifecycleProduction.swift')
        body = between(s, 'public func releaseUntouched(orderID: Int, refused: Bool) async -> Bool {', 'private func readbackScope')
        self.assertIn('action != .payment', body)
        self.assertIn('Self.oldLockAge', body)
        self.assertIn('try? await readOrder(orderID)', body)
        self.assertIn('isReviewable(.cancel, detail: readback)', body)
        self.assertIn('isReviewable(.refund, detail: readback)', body)
        self.assertIn('== record', body)
        journal = between(s, 'public func releaseRefused(_ record: OrderLifecycleReservation) throws {', '\n    }\n')
        self.assertNotIn('payment', journal.replace('paymentObservedPaid', ''))
        self.assertIn('reservedAt: now()', s)

    def test_no_answer_of_this_launch_keeps_its_lock(self):
        c = read('Core/OrderLifecycleCoordinator.swift')
        body = between(c, 'private func releaseUntouchedLock(orderID: Int) async {', '/// Reviews are local only.')
        self.assertIn('records[key] == nil || refused', body)
        confirm = between(c, 'public func confirm(reviewID: UUID) async {', '#if DEBUG')
        self.assertIn('if refused { refusedKeys.insert(key) }', confirm)

    def test_core_tests_name_the_cases(self):
        t = read('Tests/CoreTests/OrderLifecycleProductionTests.swift')
        for name in ['testRefusedRefundWithUnchangedOrderFreesLockAndSendsOnceMore',
                     'testOldLockIsFreedWhenAFreshReadShowsTheOrderUntouched',
                     'testOldLockStaysWhenTheOrderHasARefundApplication',
                     'testUnansweredRefundStaysLockedOnReloadAndWhileYoung',
                     'testJournalNeverFreesAPaymentLock']:
            self.assertIn('func ' + name + '()', t)


if __name__ == '__main__':
    unittest.main()
