"""Offline source guardrails for w2-01 entry/auth parity, not Swift or runtime evidence."""
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
FILES = ['UsageConsentGateView', 'PrivacyProtectionView', 'SessionExpiryNoticeModifier', 'DeregistrationParityViews', 'LoginView']


class AuthEntryParitySourceChecks(unittest.TestCase):
    def test_every_auth_entry_key_is_bilingual_in_its_own_table(self):
        catalog = json.loads((ROOT/'Resources/AuthEntry.xcstrings').read_text())['strings']
        for name in FILES:
            source = re.sub(r'\.accessibilityIdentifier\("[^"]*"\)|\bid: "[^"]*"', '', (ROOT/'App'/(name + '.swift')).read_text())
            keys = re.findall(r'"(authEntry\.[A-Za-z0-9.]+)"', source)
            for key in keys:
                self.assertIn(key, catalog, (name, key))
            for match in re.finditer(r'Text\("(authEntry\.[^"]+)"(.{0,30})', source):
                self.assertTrue(match.group(2).startswith(', tableName: "AuthEntry")'), (name, match.group(0)))
        for key, entry in catalog.items():
            self.assertEqual(set(entry['localizations']), {'en', 'zh-Hans'}, key)

    def test_catalog_matches_its_generator(self):
        with tempfile.TemporaryDirectory() as directory:
            target = pathlib.Path(directory)/'AuthEntry.xcstrings'
            subprocess.run([sys.executable, '-B', str(ROOT/'tools/build_auth_entry_catalog.py'), str(target)], check=True)
            self.assertEqual(target.read_text(), (ROOT/'Resources/AuthEntry.xcstrings').read_text())

    def test_root_mounts_gate_and_expiry_notice_without_new_dispatch(self):
        for name in FILES:
            source = (ROOT/'App'/(name + '.swift')).read_text()
            self.assertNotIn('URLRequest', source, name)
            self.assertNotIn('/api/', source, name)

    def test_consent_recording_and_feature_flags_stay_unapproved(self):
        policy = (ROOT/'Core/UsageConsentPolicy.swift').read_text()
        self.assertIn('public static let liveRecordingApproved = false', policy)
        self.assertNotIn('HTTPTransport', policy)
        composition = (ROOT/'App/AppCompositionRoot.swift').read_text()
        self.assertNotIn('LaunchFeatureFlagsReader', composition)

    def test_deregister_never_sends_wechat_code_and_checks_method_before_consent(self):
        coordinator = (ROOT/'Core/AccountComplianceCoordinator.swift').read_text()
        service = (ROOT/'Core/AccountComplianceService.swift').read_text()
        self.assertNotIn('wxcode', coordinator + service)
        precheck = coordinator.split('public func precheckAndAgree', 1)[1].split('public func sendSMS', 1)[0]
        self.assertLess(precheck.index('verificationAvailableOnThisDevice'), precheck.index('self.service.consent('))

    def test_sign_in_channels_require_current_agreement(self):
        login = (ROOT/'App/LoginView.swift').read_text()
        # Sweep 3348aa51f (P33): buttons stay enabled; without the agreement a tap opens the agreement sheet instead.
        self.assertIn('if !consentGranted { asksConsent = true; return }', login)
        self.assertIn('AuthChannelAppleButton(model: model, needsConsent: !consentGranted, onConsentNeeded: askConsent)', login)
        apple = (ROOT/'App/AuthChannelAppleButton.swift').read_text()
        self.assertLess(apple.index('if needsConsent {'), apple.index('guard model.canStart'))
        # Apple also needs a sign-in service behind it (P27, mp-nav 11-28: no half-transparent button).
        self.assertIn('if model.coordinator.appleConfigurationVerified && model.coordinator.isConfigured {', login)
        # P33: China storefront = WeChat (agreement on record) -> phone -> Apple; any other storefront = Apple -> phone.
        # Order reads storefrontMarket. The shipped backend market stays China for both storefronts.
        self.assertIn('if signInLeadsWithWeChat {\n            if consentGranted {\n                WeChatAppAuthSection(', login)
        self.assertIn('(RegionalLaunchConfiguration.storefrontMarket ?? session.operationalMarket) == .china', login)
        # L1 P-005: the legal documents push inside the one sign-in sheet.
        self.assertIn('Button("auth.channels.privacyPolicy") { path.append(.legal(.privacyPolicy)) }', login)

    def test_apple_button_drops_attempt_cancelled_while_nonce_loads(self):
        # A coordinator cancel while the nonce loads must not open the Apple sheet for the dead attempt.
        apple = (ROOT/'App/AuthChannelAppleButton.swift').read_text()
        nonce_task = apple.split('await self.model.coordinator.prepareAppleNonce(attempt)', 1)[1].split('private func present', 1)[0]
        self.assertIn('guard self.model.coordinator.canCompleteAppleAuthorization(attempt) else {\n'
                      '                    self.attempt = nil; self.window = nil\n                    return', nonce_task)
        self.assertLess(nonce_task.index('canCompleteAppleAuthorization(attempt)'), nonce_task.index('self.present(rawNonce: rawNonce)'))

if __name__ == '__main__':
    unittest.main()
