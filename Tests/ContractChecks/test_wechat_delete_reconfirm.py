"""st-wechat-reconfirm: source checks only. They do NOT compile Swift or run the WeChat SDK.

A signed-in member may ask WeChat for a one-time code only to confirm an account deletion. The normal sign-in
path keeps every check it had; the reconfirmation never exchanges, commits, stores or logs the code."""
from pathlib import Path
import re, unittest
ROOT = Path(__file__).resolve().parents[2]

def read(path): return (ROOT / path).read_text()

def body(source, signature):
    start = source.index(signature)
    depth, i = 0, source.index('{', start)
    for j in range(i, len(source)):
        if source[j] == '{': depth += 1
        elif source[j] == '}':
            depth -= 1
            if depth == 0: return source[start:j + 1]
    raise AssertionError(signature)

class WeChatDeleteReconfirmChecks(unittest.TestCase):
    def test_sign_in_start_keeps_every_check(self):
        adapter = read('Core/WeChatSDKAuthAdapter.swift')
        start = body(adapter, 'public func start(_ request: WeChatAppAuthorizationRequest,')
        for check in ['guard pending == nil else { callback(nil, .launchFailed); return }',
                      'guard gate().permitsAuthorization, context().permitsLogin,',
                      'let configuration, let driver, driver.isLinked,',
                      '!request.state.isEmpty, request.state.utf8.count <= 1024,',
                      'request.state.utf8.allSatisfy({ $0 > 0x20 && $0 < 0x7f }) else {',
                      'callback(nil, .unavailable); return',
                      'launch(request, purpose: .signIn,']:
            self.assertIn(check, start)
        self.assertNotIn('permitsAccountDeleteReconfirm', start)
        permits = body(adapter, 'private func permits(_ purpose: Purpose) -> Bool')
        self.assertIn('case .signIn: return context().permitsLogin', permits)
        current = body(adapter, 'private func current(_ id: UUID) -> Bool')
        self.assertIn('guard gate().permitsAuthorization, permits(pending.purpose), pending.context == context() else {', current)
        self.assertLess(adapter.index('response.state == expected'), adapter.index('switch response.errorCode'))

    def test_login_rule_and_sign_in_coordinator_unchanged(self):
        auth = read('Core/WeChatAppAuth.swift')
        self.assertIn('market == .china && namespace?.isEmpty == false && session.accountID == nil && !session.isBusy', auth)
        coordinator = body(auth, 'public final class WeChatAppAuthCoordinator')
        self.assertNotIn('Reconfirm', coordinator)
        self.assertIn('context().permitsLogin && adapter != nil && service != nil', coordinator)
        self.assertIn('captured == context() && context().permitsLogin && gate().permitsAuthorization', coordinator)
        # Two separate protocols: the sign-in coordinator only sees WeChatAppAuthorizing.
        self.assertIn('private let adapter: (any WeChatAppAuthorizing)?', coordinator)
        session = read('App/AppSession.swift')
        self.assertIn('guard let self, self.weChatContext == expected, expected.permitsLogin else { return false }', session)
        line = next(x for x in session.splitlines() if 'lazy var accountDeleteWeChatReconfirm =' in x)
        for banned in ['commit', 'exchange', 'vault', 'token', 'weChatAuth']:
            self.assertNotIn(banned, line)

    def test_reconfirm_ties_purpose_member_state_and_time(self):
        adapter = read('Core/WeChatSDKAuthAdapter.swift')
        entry = body(adapter, 'public func startAccountDeleteReconfirm(')
        self.assertIn('context().permitsAccountDeleteReconfirm(memberID: memberID)', entry)
        self.assertIn('guard pending == nil else { callback(nil, .launchFailed); return }', entry)
        auth = read('Core/WeChatAppAuth.swift')
        self.assertIn('memberID > 0 && session.accountID == memberID && !session.isBusy', auth)
        contracts = read('Core/AccountComplianceContracts.swift')
        reconfirm = body(contracts, 'public final class AccountDeleteWeChatReconfirm')
        for check in ['guard attempt == nil, let adapter, memberID > 0, member() == memberID, isAvailable else { return .failed }',
                      'state: UUID().uuidString + UUID().uuidString',
                      'guard let current = attempt, current.id == id else { return }',
                      'guard member() == current.memberID else { finish(id, .failed); return }',
                      'guard state == current.state else { finish(id, .failed); return }',
                      'Task.sleep(nanoseconds: limit)']:
            self.assertIn(check, reconfirm)
        for banned in ['exchange', 'commit', 'UserDefaults', 'Keychain', 'print(', 'Logger', 'os_log', 'NSLog', 'URLSession']:
            self.assertNotIn(banned, reconfirm)

    def test_offered_only_when_ready_and_code_never_logged(self):
        contracts = read('Core/AccountComplianceContracts.swift')
        self.assertIn('public static let thisPhone: Set<AccountDeleteProofMethod> = [.sms, .apple]', contracts)
        self.assertIn('weChatAppReady ? thisPhone.union([.wechatApp]) : thisPhone', contracts)
        live = read('App/CheinDataL15SettingsLive.swift')
        self.assertIn('model.proofMethods = AccountDeleteProofMethod.thisPhone(weChatAppReady: session.accountDeleteWeChatReconfirm.isAvailable)', live)
        views = read('App/AccountComplianceViews.swift')
        self.assertEqual(views.count('deregisterPrecheck(from: data, phoneCan: proofMethods)'), 2)
        self.assertNotIn('deregisterPrecheck(from: data)', views)
        for path in ['App/CheinDataL15SettingsLive.swift', 'App/AccountComplianceViews.swift', 'Core/AccountComplianceCoordinator.swift']:
            for line in read(path).splitlines():
                if re.search(r'wxCode|reviewWeChatCode|WeChatAppCode', line):
                    for banned in ['print(', 'Logger', 'os_log', 'NSLog', 'debugPrint', 'UserDefaults', 'Diagnostics']:
                        self.assertNotIn(banned, line, f'{path}: {line.strip()}')

    def test_any_wechat_failure_renews_request_id(self):
        views = read('App/AccountComplianceViews.swift')
        self.assertIn('if outcome == nil, refusal != nil || wxCode != nil { contractApplyRequestID = UUID().uuidString.lowercased() }', views)
        self.assertIn('if wxCode != nil { contractApplyRequestID = UUID().uuidString.lowercased() }', views)
        coordinator = read('Core/AccountComplianceCoordinator.swift')
        self.assertIn('reviewCode = nil; reviewAppleProof = nil; reviewWeChatCode = nil\n        if outcome == nil, let refusal {', coordinator)

if __name__ == '__main__': unittest.main()
