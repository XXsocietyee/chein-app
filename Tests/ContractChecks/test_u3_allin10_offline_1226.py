"""allin10 offline (12-26, review's binding conditions for 35): writes captured offline are never sent again.

No captured kind meets all four conditions on the pages of 1.0, so only the dropping is built. Each test reads the
Swift source the way the other contract checks do; the behaviour itself is tested in
Tests/CoreTests/OfflineRetryPackage63Tests.swift (testAllin10*) and Tests/AppUnitTests/OfflineBannerPackage63Tests.swift.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
QUEUE = 'Core/OfflineIdempotentWriteQueue.swift'
SUPPORT = 'App/SessionOfflineRetrySupport.swift'
SERVICES = 'App/NativeSessionServices.swift'


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class ReplayPolicyHoldsTheConditions(unittest.TestCase):
    def setUp(self):
        self.queue = code_only(read(QUEUE))
        self.policy = body_of(self.queue, 'public enum OfflineReplayPolicy')

    def test_no_kind_is_replayable(self):
        self.assertRegex(self.policy, r'static let replayablePaths: Set<String> = \[\]')

    def test_a_consents_and_permission_writes(self):
        start = self.policy.index('static let permissionOrLegalMarkers')
        markers = self.policy[start:self.policy.index('static let signUpOrderOrCancelMarkers')]
        for marker in ('"compliance/"', '"roam/presence-visibility"', '"roam/reveal"'):
            self.assertIn(marker, markers)
        self.assertIn('permissionOrLegalMarkers.contains(where: { lower.hasPrefix("/api/" + $0) })', self.policy)
        may = body_of(self.policy, 'public static func mayQueue')
        self.assertIn('statesPermissionOrLegalChoice(path)', may)

    def test_d_sign_ups_orders_and_cancellations(self):
        for marker in ('"registration/"', '"club/join"', '"club/quit"'):
            self.assertIn(marker, self.policy)
        self.assertIn('signUpOrderOrCancelMarkers.contains(where: { lower.hasPrefix("/api/" + $0) })', self.policy)
        self.assertIn('isMoneyOrCashSensitiveWrite(path)', self.policy)
        self.assertIn('maxAge: TimeInterval = 24 * 60 * 60', self.policy)
        self.assertIn('return .otherAccount', self.policy)

    def test_b_and_c_in_the_drop_reason(self):
        reason = body_of(self.policy, 'public static func dropReason')
        order = ['.permissionOrLegalChoice', '.moneySignUpOrderOrCancel', '.otherAccount', '.olderThanOneDay',
                 '.repeatedOrUndone', '.noServerProofOfOnce', '.notItsFirstRequestID']
        positions = [reason.index('return ' + name) for name in order]
        self.assertEqual(positions, sorted(positions))

    def test_may_queue_needs_its_own_request_id(self):
        may = body_of(self.policy, 'public static func mayQueue')
        self.assertIn('presentedIdempotencyKey(on: request) != nil', may)
        self.assertIn('replayablePaths.contains(path)', may)

    def test_flush_replayable_drops_first(self):
        flush = body_of(self.queue, 'public func flushReplayable')
        self.assertLess(flush.index('dropUnreplayable(scope: scope)'), flush.index('flushPending('))


class AppNeverSendsWhatThePolicyForbids(unittest.TestCase):
    def setUp(self):
        self.support = code_only(read(SUPPORT))

    def test_enqueue_is_guarded(self):
        enqueue = body_of(self.support, 'func enqueueNonMoneyIdempotentWrite')
        self.assertLess(enqueue.index('OfflineReplayPolicy.mayQueue(request)'), enqueue.index('enqueueOfflineWrite('))

    def test_bind_drops_queued_writes(self):
        bind = body_of(self.support, 'func bind(session: AppSession)')
        self.assertIn('dropUnreplayableQueued()', bind)
        drop = body_of(self.support, 'func dropUnreplayableQueued()')
        self.assertIn('queue.dropUnreplayable(scope: scope)', drop)

    def test_no_raw_flush_in_the_app(self):
        for path in (ROOT / 'App').rglob('*.swift'):
            self.assertNotIn('.flushPending(', code_only(path.read_text()), str(path))
        self.assertIn('queue.flushReplayable(', body_of(self.support, 'func flushIfOnline'))


class RootDropsWithoutASecondBanner(unittest.TestCase):
    def test_one_modifier_line_at_the_root(self):
        services = code_only(read(SERVICES))
        self.assertEqual(services.count('.modifier(SessionOfflineQueueDrop(session: session))'), 1)
        self.assertNotIn('sessionOfflineBanner(', services)
        self.assertNotIn('SessionOfflineBannerModifier', services)

    def test_drop_modifier_draws_and_sends_nothing(self):
        support = code_only(read(SUPPORT))
        body = body_of(support, 'struct SessionOfflineQueueDrop')
        for drawn in ('safeAreaInset', 'overlay', 'CYStatusOfflineBanner', 'CYGlobalToast', 'flushIfOnline', 'Text('):
            self.assertNotIn(drawn, body)
        self.assertIn('SessionOfflineSyncModel.shared.bind(session: session)', body)
        self.assertIn('onChange(of: session.sessionRevision)', body)


if __name__ == '__main__':
    unittest.main()
