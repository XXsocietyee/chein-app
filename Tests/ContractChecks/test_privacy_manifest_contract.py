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
    'ProductInteraction': ('Core/AnalyticsEventClient.swift', 'actorScope: "member:\\(accountID)"'),
}


# r17 L27: diagnostics events (r17 #4) must not reach the iOS allow-list before the manifest declares them.
# client_error carries an error kind code, not a crash log, so it is Other Diagnostic Data.
DIAGNOSTIC_EVENTS = {
    'client_perf': 'PerformanceData',
    'kit_fail': 'OtherDiagnosticData',
    'tap_dead': 'OtherDiagnosticData',
    'verdict_wait': 'OtherDiagnosticData',
    'flow_dead_end': 'OtherDiagnosticData',
    'client_error': 'OtherDiagnosticData',
}

# Events the r17 lanes L04 / L22 add. Port note (r17 on the preview line): #614 sends only names the server list takes,
# so on this line they wait in AnalyticsEventClient.awaitingServerEvents and are not declared until they are sent.
R17_LANE_DIAGNOSTIC_EVENTS = ['kit_fail', 'tap_dead', 'verdict_wait', 'flow_dead_end', 'client_error']


def sendable_events():
    """Names in AnalyticsEventClient.allowedEvents: the only events `track` lets through."""
    import re
    text = (ROOT / 'Core/AnalyticsEventClient.swift').read_text(encoding='utf-8')
    body = text.split('allowedEvents: Set<String> = [', 1)[1].split(']', 1)[0]
    return set(re.findall(r'"([a-z_]+)"', body))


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
            # Usage events also measure how the app is used, and the server builds recommendations from them (chengyin
            # `member_interest_profile`). Every other type serves the app's own functions only.
            usage = ['AppFunctionality', 'Analytics', 'ProductPersonalization']
            purposes = usage if key == PREFIX + 'ProductInteraction' else ['AppFunctionality']
            self.assertEqual(item['NSPrivacyCollectedDataTypePurposes'],
                             ['NSPrivacyCollectedDataTypePurpose' + purpose for purpose in purposes], key)

    def test_no_duplicate_types(self):
        types = [item[PREFIX] for item in self.manifest['NSPrivacyCollectedDataTypes']]
        self.assertEqual(len(types), len(set(types)))


    def test_diagnostic_events_are_declared_before_they_ship(self):
        sendable = sendable_events()
        for event, data_type in DIAGNOSTIC_EVENTS.items():
            if event in sendable:
                self.assertIn(PREFIX + data_type, self.declared, f'{event} is sent but {data_type} is not declared')

    def test_r17_lane_diagnostics_are_declared_or_not_sent(self):
        sendable = sendable_events()
        for event in R17_LANE_DIAGNOSTIC_EVENTS:
            self.assertTrue(event not in sendable or PREFIX + DIAGNOSTIC_EVENTS[event] in self.declared, event)


if __name__ == '__main__':
    unittest.main()
