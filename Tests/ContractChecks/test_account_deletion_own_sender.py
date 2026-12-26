"""An account without a phone number must be deletable (App Store 5.1.1(v)).

The shared lane lost its installer on 12-16, so the delete page brings its own sender for WeChat and Apple.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(text, head):
    start = text.index(head)
    return text[start:text.index('\n    }\n', start)]


class AccountDeletionOwnSenderTests(unittest.TestCase):
    def test_delete_page_installs_the_sender_before_it_is_used(self):
        live = read('App/CheinDataL15SettingsLive.swift')
        self.assertEqual(live.count('model.contractSender = '), 1)
        self.assertLess(live.index('model.contractSender = '), live.index('deregisterModel = model'))
        sender = live[live.index('model.contractSender = '):live.index('deregisterModel = model')]
        self.assertIn('runtimeHTTPTransport', sender)
        self.assertNotIn('URLSession', sender)

    def test_wechat_and_apple_move_on_and_sms_stays_with_the_coordinator(self):
        views = read('App/AccountComplianceViews.swift')
        other = body(views, 'private func precheckOtherProof(')
        self.assertIn('AccountDeleteProofMethod.wechatApp.rawValue', other)
        self.assertIn('AccountDeleteProofMethod.apple.rawValue', other)
        self.assertNotIn('.sms', other)
        self.assertLess(other.index('coordinator.state.step == .verify'), other.index('ownSenderProof = true'))
        precheck = body(views, 'func precheckOnContract(')
        self.assertLess(precheck.index('precheckOtherProof('), precheck.index('coordinator.precheckAndAgree('))

    def test_apply_uses_the_same_sender_and_the_chosen_method(self):
        apply = body(read('App/AccountComplianceViews.swift'), 'func applyOnContract(')
        self.assertIn('guard let lane = applyLane', apply)
        self.assertIn('method: contractApplyMethod, token: credential', apply)
        self.assertLess(apply.index('let credential = lane.token()'), apply.index('prepareContractApplyConsent('))
        self.assertIn('lane.token() == credential else { return }', apply)
        self.assertIn('lane.send(request)', apply)
        self.assertIsNone(re.search(r'AccountPublishContractLane\.(send|token|baseURL)', apply))

    def test_submit_that_sent_nothing_is_a_failure(self):
        live = read('App/CheinDataL15SettingsLive.swift')
        self.assertRegex(live, r'\[ComplianceStep\.notice, \.verify, \.review\]\.contains\(step\) \{\s+return \.failed')


if __name__ == '__main__':
    unittest.main()
