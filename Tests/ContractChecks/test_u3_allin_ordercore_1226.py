import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class U3AllInOrderCore1226(unittest.TestCase):
    """A refused unpaid cancel frees its lock only after an unchanged readback; refunds stay locked."""

    def test_refused_cancel_release_needs_unchanged_readback(self):
        s = read('Core/OrderLifecycleProduction.swift')
        body = s.split('private func releaseRefusedCancel(', 1)[1].split('private func readbackScope', 1)[0]
        self.assertIn('review.action == .cancel', body)
        self.assertIn('readOrder(review.detail.id)', body)
        self.assertIn('readback == review.detail', body)
        self.assertIn('isReviewable(.cancel, detail: readback)', body)
        self.assertIn('if case .response = failure { await releaseRefusedCancel(record, review: review) }', s)

    def test_file_journal_release_is_cancel_only_and_default_keeps_lock(self):
        s = read('Core/OrderLifecycleProduction.swift')
        release = s.split('public func releaseRefused(_ record: OrderLifecycleReservation) throws {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('record.action == OrderLifecycleAction.cancel.rawValue', release)
        self.assertIn('record.paymentObservedPaid != true', release)
        self.assertIn('func releaseRefused(_ record: OrderLifecycleReservation) throws { throw OrderLifecycleFailure.alreadyAttempted }', s)
        self.assertNotIn('func clear(', s)

    def test_confirm_keeps_server_refusal_sentence(self):
        s = read('Core/OrderLifecycleCoordinator.swift')
        confirm = s.split('public func confirm(reviewID: UUID) async {', 1)[1].split('#if DEBUG', 1)[0]
        self.assertIn('case .response(_, let message) = failure { storedServerMessage = message }', confirm)

    def test_core_tests_name_the_cases(self):
        t = read('Tests/CoreTests/OrderLifecycleProductionTests.swift')
        for name in ['testRefusedUnpaidCancelWithUnchangedOrderFreesLockAndKeepsServerSentence',
                     'testRefusedCancelWithChangedOrderKeepsLock', 'testRefusedRefundKeepsLockInFileJournal']:
            self.assertIn(name, t)


if __name__ == '__main__':
    unittest.main()
