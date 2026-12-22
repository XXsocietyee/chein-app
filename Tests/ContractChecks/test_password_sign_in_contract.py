"""Phone number and password sign-in (chengyin docs/api/password-sign-in.md). Source checks only: no Swift is compiled or run."""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ROUTES = ['/api/login/password', '/api/user/login-password/status', '/api/user/login-password/send-code', '/api/user/login-password/set']
NEW_SOURCES = ['Core/PasswordSignIn.swift', 'Core/LoginPasswordFlow.swift', 'App/AppSession+PasswordSignIn.swift', 'App/LoginPasswordPage.swift',
               'App/PhonePasswordField.swift', 'CheinUI/Sources/L15Account/LoginPassword.swift']


def read(name):
    return (ROOT / name).read_text(encoding='utf-8')


class PasswordSignInContract(unittest.TestCase):
    def test_the_production_grant_names_exactly_the_four_routes(self):
        table = read('Core/ChinaReviewedRouteCapability.swift')
        grant = table.split('public static let passwordSignInGrant: Set<String> = [', 1)[1].split(']', 1)[0]
        self.assertEqual(re.findall(r'"([^"]+)"', grant), ROUTES)
        self.assertIn('if passwordSignInGrant.contains(key) { return true }', table)
        self.assertIn('if key == "/api/login" { return "password-login" }', table)  # the old route stays closed
        self.assertEqual(sum(table.count(f'"{route}"') for route in ROUTES), 4, 'the routes are in no other table')

    def test_routes_are_named_once_and_sent_from_core_only(self):
        endpoint, contract = read('Core/APIConfiguration.swift'), read('Core/PasswordSignIn.swift')
        self.assertIn('case phonePassword = "api/login/password"', endpoint)
        self.assertIn('case password = "api/login"\n', endpoint)
        for route in ROUTES[1:]:
            self.assertEqual(contract.count(f'"{route[1:]}"'), 1, route)
        for folder in ('App', 'CheinUI/Sources'):
            for path in (ROOT / folder).rglob('*.swift'):
                text = path.read_text(encoding='utf-8')
                self.assertNotIn('"api/login/password"', text, path)
                self.assertNotIn('"api/user/login-password', text, path)

    def test_the_composition_admits_only_the_exact_bodies(self):
        root = read('App/AppCompositionRoot.swift')
        sign_in = root.split('} else if passwordAuth {', 1)[1].split('} else if ', 1)[0]
        for needed in ('deployment.regional.market == .china', 'canUseDomesticChinaPhone', 'PasswordSignInContract.acceptsSignIn(request, configuration: api)'):
            self.assertIn(needed, sign_in)
        member = root.split('} else if PasswordSignInContract.acceptsMember(request, configuration: api, token: captured.token) {', 1)[1].split('} else if ', 1)[0]
        self.assertIn('captured.isSignedInContentViewer', member)
        contract = read('Core/PasswordSignIn.swift')
        self.assertIn('Set(fields.keys).subtracting([SignInDeviceFields.nameKey, SignInDeviceFields.versionKey]) == ["phone", "password"]', contract)
        self.assertIn('phone: phone, password: password, device: deviceFields)', read('Core/AuthChannelService.swift'))
        self.assertIn('Set(fields.keys) == ["code", "password"]', contract)

    def test_flag_and_failure_codes(self):
        contract = read('Core/PasswordSignIn.swift')
        self.assertIn('featureFlagKey = "passwordSignIn"', contract)
        self.assertIn('PasswordSignInContract.featureFlagKey]', read('Core/LaunchFeatureFlags.swift'))
        for code in ('PASSWORD_INCORRECT', 'PASSWORD_LOCKED', 'PASSWORD_SIGN_IN_DISABLED', 'PASSWORD_SIGN_IN_UNAVAILABLE', 'ACCOUNT_FROZEN',
                     'ACCOUNT_DELETED', 'SMS_CODE_INCORRECT', 'PASSWORD_INVALID', 'PASSWORD_PHONE_REQUIRED', 'SMS_NOT_SENT'):
            self.assertIn(f'case "{code}"', contract, code)
        self.assertNotRegex(contract, r'\bmsg\b')

    def test_one_way_to_store_a_session(self):
        for name in NEW_SOURCES:
            source = read(name)
            for forbidden in ('vault', 'UserDefaults', '@AppStorage', '@SceneStorage', 'Keychain(', 'commitAuthenticatedSession', 'print(', 'NSLog',
                              'Logger(', 'os_log', 'UIPasteboard', 'enqueueOfflineWrite', 'enqueueNonMoneyIdempotentWrite'):
                self.assertNotIn(forbidden, source, name)
        # Setting a password keeps this session's token (contract, section 4): nothing there stores or replaces one.
        self.assertNotIn('commitNewSession', read('App/AppSession+PasswordSignIn.swift') + read('Core/LoginPasswordFlow.swift'))
        self.assertNotIn('holdsCredential', read('Core/LoginPasswordFlow.swift'))
        coordinator = read('Core/AuthChannelCoordinator.swift').split('public func loginWithPassword(phone: String, password: String) async {', 1)[1]
        self.assertIn('try await validateAndCommit(result, id: id, snapshot: snapshot, service: service)', coordinator.split('\n    }\n', 1)[0])

    def test_the_old_password_form_is_untouched_and_off(self):
        session, login = read('App/AppSession.swift'), read('App/LoginView.swift')
        self.assertIn('guard Self.passwordLoginCompiledIn else { errorKey="auth.notConfigured";return }', session)
        self.assertIn('return false // Release signs in by phone code (or Apple) only.', login)
        self.assertEqual(login.count('session.login('), 1)

    def test_native_fields(self):
        kit, page = read('CheinUI/Sources/CheinDesign/CheinFormKit.swift'), read('App/PhonePasswordField.swift')
        for pair in ('case .phoneUsername: .username', 'case .password: .password', 'case .newPassword: .newPassword', 'case .oneTimeCode: .oneTimeCode'):
            self.assertIn(pair, kit)
        self.assertIn('.textContentType(usesPassword ? .username : .telephoneNumber)', read('App/AuthChannelView.swift'))
        self.assertIn('.textContentType(.password)', page)
        for source in (kit, page):
            self.assertIn('SecureField(', source)
        self.assertIn('if now == .background { model.wipePassword() }', page)
        self.assertIn('if now == .background { model.wipePassword() }', read('App/LoginPasswordPage.swift'))

    def test_words(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']

        def value(key, language):
            entry = strings[key]['localizations'][language]
            return (entry.get('stringUnit') or entry.get('variations', {}).get('plural', {}).get('other', {}).get('stringUnit'))['value']
        expected = {
            'auth.password.usePassword': ('Password Sign-In', '密码登录'),
            'auth.password.useCode': ('Code Sign-In', '验证码登录'),
            'auth.password.incorrect': ('Incorrect phone number or password', '手机号或密码错误'),
            'auth.password.lockedMinutes %lld': ('Too many attempts. Try again in %lld minutes.', '尝试次数过多，请 %lld 分钟后重试'),
        }
        for key, (english, chinese) in expected.items():
            self.assertEqual((value(key, 'en'), value(key, 'zh-Hans')), (english, chinese))
        used = set()
        for name in ('App/AuthChannelView.swift', 'App/PhonePasswordField.swift', 'Core/AuthChannelCoordinator.swift', 'App/LoginView.swift'):
            used |= {re.sub(r'\\\([^)]*\)', '%lld', key) for key in re.findall(r'"(auth\.password\.[^"]+)"', read(name))}
        identifiers = {'auth.password.reveal'}
        self.assertEqual(sorted(k for k in used - identifiers if k not in strings), [])


if __name__ == '__main__':
    unittest.main()
