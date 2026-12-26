"""Source/catalog regression contracts only; these do not run SwiftUI or XCTest."""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / 'App/NativeChannelAppealEntry.swift').read_text()
STRINGS = json.loads((ROOT / 'Resources/NativeChannelAppealDetails.xcstrings').read_text())['strings']


def text_calls():
    for match in re.finditer(r'\bText\(', SOURCE):
        depth = 1
        pos = match.end()
        start = pos
        quoted = escaped = False
        while depth:
            char = SOURCE[pos]
            if escaped:
                escaped = False
            elif char == '\\' and quoted:
                escaped = True
            elif char == '"':
                quoted = not quoted
            elif not quoted:
                if char == '(':
                    depth += 1
                elif char == ')':
                    depth -= 1
            pos += 1
        yield SOURCE[start:pos - 1]


class NativeChannelAppealLocalizationContracts(unittest.TestCase):
    def testAllOwnedVisibleTextUsesTheFeatureTable(self):
        self.assertIsNone(re.search(r'[\u3400-\u9fff]', SOURCE))
        for call in text_calls():
            if not call.startswith('verbatim:'):
                self.assertIn('tableName: "NativeChannelAppealDetails"', call)
        for control in ['Button', 'Label', 'TextField', 'navigationTitle', 'confirmationDialog']:
            self.assertNotIn(control + '("', SOURCE)

    def testAllDirectDynamicAndFactKeysResolveInBothLanguages(self):
        keys = set()
        for call in text_calls():
            if not call.startswith('verbatim:'):
                keys.update(re.findall(r'"([^"]+)"', call.split('tableName:')[0]))
        keys.update(re.findall(r'(?:originalFact|fact)\("([^"]+)"', SOURCE))
        # Liquid Dark (2baf46ac6): the retry floating dialog takes resolved strings through appealText(key).
        keys.update(re.findall(r'appealText\("([^"]+)"\)', SOURCE))
        keys.update(re.findall(r'(?:case [^\n]+|default): "((?:status|operation)\.[^"]+)"', SOURCE))
        self.assertGreater(len(keys), 60)
        self.assertEqual(keys, set(STRINGS))
        for key in keys:
            for language in ['en', 'zh-Hans']:
                unit = STRINGS[key]['localizations'][language]['stringUnit']
                self.assertEqual(unit['state'], 'translated', key)
                self.assertTrue(unit['value'].strip(), key)
                self.assertNotEqual(unit['value'], key)

    def testOriginalValuesAreNotTranslatedOrFormatted(self):
        # Request/notice identifiers are no longer rendered on this screen; the remaining server-owned values stay verbatim.
        for value in ['flow.reviewedText', 'flow.deadline', 'flow.actionReason', 'flow.decisionReason', 'value ?? "—"', 'event', 'reason']:
            self.assertIn('Text(verbatim: ' + value + ')', SOURCE)
        self.assertNotIn('LocalizedStringKey(flow.reviewedText', SOURCE)
        self.assertNotIn('String(format:', SOURCE)
        # The floating dialog needs resolved strings: String(localized:) is allowed once, in appealText, for owned
        # table keys in the app's chosen locale; it is never applied to a server value.
        self.assertEqual(SOURCE.count('String(localized:'), 1)
        self.assertIn('private func appealText(_ key: String) -> String {\n        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "NativeChannelAppealDetails", locale: locale))\n    }', SOURCE)
        calls = re.findall(r'appealText\(([^)]*)\)', SOURCE.replace('private func appealText(_ key: String)', ''))
        self.assertTrue(calls)
        for arg in calls:
            self.assertRegex(arg, r'^"[a-zA-Z.]+"$')
        self.assertNotIn('Locale.current', SOURCE)

    def testActionHandlersStillUseTheOriginalPermissionAndRecoveryGuards(self):
        for call in ['await flow.confirm()', 'flow.cancelReview()', 'await flow.retryOriginal()',
                     'flow.prepare(.submit, text: explanation)', 'flow.prepare(.evidence, text: explanation)',
                     'flow.prepare(.withdraw, text: explanation)']:
            self.assertEqual(SOURCE.count(call), 1, call)
        for guard in ['if flow.isCurrent', 'if flow.hasPending', 'if flow.journalUnavailable',
                      'if flow.canSubmit', 'if flow.canSupplement', 'if flow.canWithdraw',
                      'if flow.canRecover {', 'if flow.canRetry {', 'if flow.isCurrent, !reading { await flow.refresh() }']:
            self.assertIn(guard, SOURCE)
        self.assertEqual(SOURCE.count('.disabled(!validExplanation)'), 3)
        # Liquid Dark (2baf46ac6): the retry confirmation is the floating dialog with a visible title; only its primary
        # button retries, after closing the dialog.
        dialog = SOURCE.split('.cyFloatingDialog(isPresented: $retryConfirmation) {', 1)[1].split('.privacySensitive()', 1)[0]
        self.assertIn('verbatimTitle: appealText("retry.confirmation")', dialog)
        self.assertIn('onPrimary: {\n                    retryConfirmation = false\n                    Task { await flow.retryOriginal() }\n                }', dialog)
        self.assertIn('onSecondary: { retryConfirmation = false }', dialog)
        self.assertIn('Button { retryConfirmation = true } label:', SOURCE)

    def testLengthAndLifecycleGuardsRemainExact(self):
        self.assertIn('explanation.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count', SOURCE)
        self.assertIn('explanationCount > 0 && explanationCount <= 500', SOURCE)
        self.assertIn('Text(verbatim: "\\(explanationCount)/500")', SOURCE)
        self.assertIn('if explanationCount > 500 {\n                                Text("input.tooLong", tableName:', SOURCE)
        self.assertIn('.task { await flow.activate() }', SOURCE)
        self.assertIn('.onDisappear { retryConfirmation = false; flow.deactivate() }', SOURCE)
        self.assertIn('else { retryConfirmation = false; flow.deactivate() }', SOURCE)
        self.assertIn('.privacySensitive()', SOURCE)
        self.assertNotIn('.prefix(500)', SOURCE)

    def testStatusKeysHaveAnExplicitUnknownFallback(self):
        for status in ['PENDING', 'REVIEWING', 'UPHELD', 'REVERSED', 'WITHDRAWN']:
            self.assertIn('case "' + status + '": "status.' + status + '"', SOURCE)
        self.assertIn('default: "status.unknown"', SOURCE)
        self.assertNotIn('"status." + flow.appealStatus', SOURCE)
        self.assertIn('Text(LocalizedStringKey(NativeChannelAppealPresentation.statusTitleKey(flow.appealStatus)), tableName:', SOURCE)
        self.assertIn('Text(LocalizedStringKey(NativeChannelAppealPresentation.operationTitleKey(flow.reviewedOperation)), tableName:', SOURCE)

    def testReceiptCopyNeverPromisesReversalOrAutomaticResubmission(self):
        expected = {
            'retry.confirmation': "Check the status first. Only try again, with the same content, if your request wasn't received.",
            'recovery.journalUnavailable': "Your appeal record isn't available right now. Refresh to try again; this won't create another appeal or send anything again.",
            'result.acceptedNotReversed': "Your appeal was received and is being reviewed. This doesn't mean the decision has been reversed.",
            'result.currentSeparate': "Your request went through. The appeal's current status is loaded separately and doesn't reopen adding a statement or withdrawing.",
            'session.unavailable': "Your session has expired or your access changed. Your unsent request is still saved.",
        }
        for key, english in expected.items():
            self.assertEqual(STRINGS[key]['localizations']['en']['stringUnit']['value'], english)
        self.assertEqual(STRINGS['input.explanation']['localizations']['zh-Hans']['stringUnit']['value'],
                         '最多 500 个字符；补充说明不会另行上传媒体。')

    def testAccessibilityIdentifiersAndOriginalDetailsRemainAvailable(self):
        for identifier in ['channel.appeal.journalUnavailable', 'channel.appeal.explanation', 'channel.appeal.currentStatus']:
            self.assertIn('.accessibilityIdentifier("' + identifier + '")', SOURCE)
        self.assertIn('Text(verbatim: value ?? "—").textSelection(.enabled)', SOURCE)
        self.assertIn('ForEach(details.evidence)', SOURCE)
        self.assertIn('ForEach(details.timeline)', SOURCE)
        self.assertIn('details.evidenceUnavailable', SOURCE)
        self.assertIn('flow.locatorUnavailable', SOURCE)


if __name__ == '__main__':
    unittest.main()
