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


if __name__ == '__main__':
    unittest.main()
