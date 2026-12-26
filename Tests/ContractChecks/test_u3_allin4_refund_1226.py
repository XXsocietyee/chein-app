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
        body = between(s, 'public func releaseUntouched(orderID: Int, refused: Bool, reviewed: OrderLifecycleDetail? = nil) async -> Bool {', 'private func readbackScope')
        self.assertIn('action != .payment', body)
        self.assertIn('Self.oldLockAge', body)
        self.assertIn('try? await readOrder(orderID)', body)
        self.assertIn('isReviewable(.cancel, detail: readback)', body)
        self.assertIn('isReviewable(.refund, detail: readback)', body)
        self.assertIn('let untouched = action == .refund ? refundable', body)
        self.assertIn('== record', body)
        journal = between(s, 'public func releaseRefused(_ record: OrderLifecycleReservation) throws {', '\n    }\n')
        self.assertNotIn('payment', journal.replace('paymentObservedPaid', ''))
        self.assertIn('reservedAt: now()', s)

    def test_no_answer_of_this_launch_keeps_its_lock(self):
        c = read('Core/OrderLifecycleCoordinator.swift')
        body = between(c, 'private func releaseUntouchedLock(orderID: Int) async {', '/// Reviews are local only.')
        self.assertIn('records[key] == nil || refused', body)
        confirm = between(c, 'public func confirm(reviewID: UUID) async {', '#if DEBUG')
        self.assertIn('if refused { refusedReviews[key] = review.detail }', confirm)

    def test_core_tests_name_the_cases(self):
        t = read('Tests/CoreTests/OrderLifecycleProductionTests.swift')
        for name in ['testRefusedRefundWithUnchangedOrderFreesLockAndSendsOnceMore',
                     'testOldLockIsFreedWhenAFreshReadShowsTheOrderUntouched',
                     'testOldLockStaysWhenTheOrderHasARefundApplication',
                     'testUnansweredRefundStaysLockedOnReloadAndWhileYoung',
                     'testJournalNeverFreesAPaymentLock',
                     'testOldRefundLockStaysWithAManualCase']:
            self.assertIn('func ' + name + '()', t)


class U3AllIn4Refund1226Figures(unittest.TestCase):
    """The refund page shows only the server's figures and never sends a reason."""

    REFUND = 'CheinUI/Sources/L13Orders/RefundView.swift'

    def test_live_figures_come_from_the_server(self):
        r = read(self.REFUND)
        items = between(r, 'private var backItems: [(value: String, label: String)] {', 'var items')
        self.assertIn('guard let amount = quote?.amount else { return [] }', items)
        self.assertNotIn('calc', items)
        detail = between(r, 'private var successDetail: CheinCopy {', 'private var successSteps')
        first = detail.index('guard session.data != nil else { return L13Copy.refundEstimate(')
        self.assertLess(first, detail.index('receipt?.message'))
        steps = between(r, 'private var successSteps: [L13TimelineStep] {', 'private var success: some View')
        self.assertIn('receipt?.arrived == true', steps)
        self.assertIn('receipt?.amount.map', steps)

    def test_no_reason_picker_and_reason_never_written(self):
        r = read(self.REFUND)
        self.assertNotIn('shownReasons', r)
        self.assertNotIn('L13Fixtures.reasons', r)
        self.assertNotIn('$0.reason =', r)

    def test_confirm_reads_again_and_sends_only_the_confirmed_figures(self):
        r = read(self.REFUND)
        ask = between(r, 'private func askSubmit() {', 'private func ask(_ fresh')
        self.assertIn('await data.refundQuote(id: order.id)', ask)
        self.assertLess(ask.index('apply(read)'), ask.index('ask(quote)'))
        self.assertIn('data.refundOrder(id: id, expecting: confirmed)', r)
        applied = between(r, 'private func apply(_ read: CheinLoad<L13RefundQuote>) {', '\n    }\n')
        self.assertIn('if !value.offersRefund { live = "closed" }', applied)
        q = read('CheinUI/Sources/L13Orders/L13OrdersData.swift')
        self.assertIn('public var offersRefund: Bool { refundable && !manualReview }', q)

    def test_live_reads_the_server_fields(self):
        live = read('App/CheinDataL13OrdersLive.swift')
        quote = between(live, 'static func quote(_ detail: OrderLifecycleDetail', 'static func receipt(')
        self.assertIn('detail.cancelRefundAmount', quote)
        self.assertIn('detail.refundRatio', quote)
        self.assertIn('detail.refundManualReview == true', quote)
        self.assertIn('L13LiveText.reason(detail.refundReason, chinese: chinese)', quote)
        receipt = between(live, 'static func receipt(', '\n    }\n')
        self.assertIn('status == "SUCCESS"', receipt)
        self.assertIn('status == "MANUAL_REVIEW"', receipt)
        self.assertIn('L13LiveText.reason(message, chinese: chinese)', receipt)
        run = between(live, 'private func runLifecycle(', 'static func outcome(')
        self.assertLess(run.index('L13LiveMap.quote(detail) != expecting'), run.index('coordinator.prepare(action'))
        c = read('Core/OrderLifecycleContracts.swift')
        self.assertIn('case refundable, reason, deadline, manualReview, ratio', c)
        o = read('Core/OrderLifecycleCoordinator.swift')
        self.assertIn('public let cashRefundAmount: Decimal?', o)

    def test_tests_name_the_cases(self):
        t = read('Tests/AppUnitTests/VerificationPresentationAppTests.swift')
        for name in ['testRefundQuoteFullShowsTheServersAmountAndNoShare',
                     'testRefundQuoteHalfSaysFiftyPercentWithTheServersAmount',
                     'testRefundQuoteWithoutAmountShowsNoFigureOnlyTheReason',
                     'testRefundQuoteManualReviewOrNotRefundableOffersNoRefund',
                     'testRefundQuoteChangesWhenTheShareChanges',
                     'testRefundReceiptKeepsOnlyTheServersFacts']:
            self.assertIn('func ' + name + '()', t)


class U3AllIn4Refund1226Unsettled(unittest.TestCase):
    """A refund answer with INTERNAL_ERROR, UPSTREAM_UNAVAILABLE or retryable is unknown, never refused."""

    def test_unsettled_is_checked_before_the_refusal(self):
        s = read('Core/OrderLifecycleProduction.swift')
        send = between(s, 'let (data, status) = try await guarded.send(request)', 'return data')
        self.assertLess(send.index('let unsettled = Self.unsettled(in: data) { throw unsettled }'),
                        send.index('let refusal = Self.refusal(in: data) { throw refusal }'))
        helper = between(s, 'static func unsettled(in data: Data) -> OrderLifecycleUnsettledAnswer? {', '\n    }\n')
        for word in ['"INTERNAL_ERROR"', '"UPSTREAM_UNAVAILABLE"', 'envelope.retryable == true', 'envelope.code != 200']:
            self.assertIn(word, helper)
        self.assertNotIn('OrderLifecycleFailure', helper)
        t = read('Tests/CoreTests/OrderLifecycleProductionTests.swift')
        self.assertIn('func testUnsettledRefundAnswerIsUnknownAndKeepsTheLock()', t)


class U3AllIn4Refund1226NotRefunded(unittest.TestCase):
    """Code 200 is not refunded: MANUAL_REVIEW reads the case status, NO_REFUND says so."""

    def test_receipt_rules(self):
        live = read('App/CheinDataL13OrdersLive.swift')
        receipt = between(live, 'static func receipt(', '\n    }\n')
        self.assertIn('observation?.cancellationStatus == "MANUAL_REVIEW"', receipt)
        self.assertIn('observation?.manualRefundCaseStatus ?? caseStatus', receipt)
        self.assertIn('caseNow == "NO_REFUND"', receipt)
        self.assertIn('arrived: status == "SUCCESS" && !manual && !noRefund', receipt)
        self.assertIn('caseStatus: coordinator.detail?.manualRefundCaseStatus', live)
        t = read('Tests/AppUnitTests/VerificationPresentationAppTests.swift')
        self.assertIn('func testRefundReceiptCodeTwoHundredIsNotRefundedForManualReviewOrNoRefund()', t)


if __name__ == '__main__':
    unittest.main()
