"""FP-B4: the privacy manifest declares what the code provably collects.

Each row maps a data type to source evidence in the repo. The final list and the App Store Connect label are the
owner's decision (FP-O4); this check only stops the manifest from falling behind the code. Tracking stays off."""
import pathlib
import plistlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PREFIX = 'NSPrivacyCollectedDataType'

# data type -> (file, snippet that proves the collection path exists)
EVIDENCE = {
    'PhoneNumber': ('Core/AuthChannelService.swift', 'phone'),
    'PreciseLocation': ('Config/Base.xcconfig', 'NSLocationWhenInUseUsageDescription'),
    'AudioData': ('Config/Base.xcconfig', 'NSMicrophoneUsageDescription'),
    'Name': ('Core/RegistrationContracts.swift', 'realName'),
    'EmailAddress': ('Core/RegistrationContracts.swift', 'email: String? = nil'),
    'PhysicalAddress': ('Core/ParticipantForm.swift', 'detailAddress'),
    'PurchaseHistory': ('Core/OrderLifecycleDormantAdapter.swift', 'api/registration/pay/app'),
    'Fitness': ('App/IPhonePedometerProvider.swift', 'CMPedometer'),
    'DeviceID': ('App/AppAttestStepAssertionProvider.swift', 'generateAssertion'),
    'SearchHistory': ('Core/MPGap/PlayerContent/PlayerContentRound2Service.swift', 'api/search/unified'),
    'GameplayContent': ('Core/PlayRuntimeGap.swift', 'api/play/run-session/save'),
    'CustomerSupport': ('Core/JourneyLoopSource.swift', '/api/play/feedback/submit'),
    'OtherDataTypes': ('Core/PublisherIdentityRegistration.swift', 'idCard'),
    'ProductInteraction': ('Core/AnalyticsEventClient.swift', 'api/analytics/events/batch'),
}

# r17 L27: product events also feed the funnel (Analytics). Every other type stays App Functionality only.
EXTRA_PURPOSES = {
    'ProductInteraction': ['NSPrivacyCollectedDataTypePurposeAnalytics', 'NSPrivacyCollectedDataTypePurposeAppFunctionality'],
}

# r17 L27: diagnostics events (r17 #4) must not reach the iOS allow-list before the manifest declares them.
# Self-check 2026-12-22: L04 adds kit_fail/tap_dead and L22 adds verdict_wait/flow_dead_end/client_error to the iOS
# allow-list. client_error carries an error kind code, not a crash log, so it is Other Diagnostic Data.
DIAGNOSTIC_EVENTS = {
    'client_perf': 'PerformanceData',
    'kit_fail': 'OtherDiagnosticData',
    'tap_dead': 'OtherDiagnosticData',
    'verdict_wait': 'OtherDiagnosticData',
    'flow_dead_end': 'OtherDiagnosticData',
    'client_error': 'OtherDiagnosticData',
}

# Events the integrated r17 lanes put on the iOS allow-list; the manifest must already cover them (L04, L22).
R17_LANE_DIAGNOSTIC_EVENTS = ['kit_fail', 'tap_dead', 'verdict_wait', 'flow_dead_end', 'client_error']


class PrivacyManifestContract(unittest.TestCase):
    def setUp(self):
        self.manifest = plistlib.loads((ROOT / 'Resources/PrivacyInfo.xcprivacy').read_bytes())
        self.declared = {item[PREFIX]: item for item in self.manifest['NSPrivacyCollectedDataTypes']}

    def test_tracking_stays_off(self):
        self.assertIs(self.manifest['NSPrivacyTracking'], False)
        self.assertEqual(self.manifest['NSPrivacyTrackingDomains'], [])

    def test_every_evidenced_collection_is_declared(self):
        for name, (path, snippet) in EVIDENCE.items():
            self.assertIn(snippet, (ROOT / path).read_text(), f'{name}: evidence moved, update the table')
            self.assertIn(PREFIX + name, self.declared, f'{name} is collected by {path} but not declared')

    def test_declared_entries_are_linked_untracked_app_functionality(self):
        for key, item in self.declared.items():
            self.assertIs(item['NSPrivacyCollectedDataTypeTracking'], False, key)
            self.assertIs(item['NSPrivacyCollectedDataTypeLinked'], True, key)
            expected = EXTRA_PURPOSES.get(key[len(PREFIX):], ['NSPrivacyCollectedDataTypePurposeAppFunctionality'])
            self.assertEqual(item['NSPrivacyCollectedDataTypePurposes'], expected, key)

    def test_diagnostic_events_are_declared_before_they_ship(self):
        client = (ROOT / 'Core/AnalyticsEventClient.swift').read_text()
        for event, data_type in DIAGNOSTIC_EVENTS.items():
            if '"' + event + '"' in client:
                self.assertIn(PREFIX + data_type, self.declared, f'{event} is sent but {data_type} is not declared')

    def test_r17_lane_diagnostics_are_declared_ahead_of_merge(self):
        # Runs on this branch even before L04/L22 merge, so the integrated build never ships them undeclared.
        for event in R17_LANE_DIAGNOSTIC_EVENTS:
            self.assertIn(PREFIX + DIAGNOSTIC_EVENTS[event], self.declared, event)

    def test_no_duplicate_types(self):
        types = [item[PREFIX] for item in self.manifest['NSPrivacyCollectedDataTypes']]
        self.assertEqual(len(types), len(set(types)))


if __name__ == '__main__':
    unittest.main()
