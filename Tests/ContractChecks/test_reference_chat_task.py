"""Finite M1/M2/T1 source contracts; these do not compile Swift or prove UI behavior."""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]

def read(path): return (ROOT / path).read_text()

class ReferenceChatTaskContracts(unittest.TestCase):
    def test_shared_bubble_is_presentation_only(self):
        text = read('App/ChatMessageBubble.swift')
        for forbidden in ['URLSession', 'AsyncImage', 'import AVFoundation', 'Coordinator', 'MessagingMessage', 'ShopNPCMessage', 'delivered', 'readReceipt']:
            self.assertNotIn(forbidden, text)
        self.assertIn('typeSize.isAccessibilitySize ? 0 : 48', text)
        self.assertIn('fixedSize(horizontal: false, vertical: true)', text)
        for file in ['ShopNPCView.swift', 'MerchantNPCViews.swift']:
            # The NPC page uses its own presentation-only NPCChatBubble (avatar + tail), declared in ShopNPCView.
            self.assertIn('NPCChatBubble(' if file == 'ShopNPCView.swift' else 'ChatMessageBubble(', read('App/' + file))
        # Telegram-style chat (7125ef7fc): the history draws the shared CYTelegramMessageBubble, which must stay
        # presentation-only with the same Dynamic Type rules (no side room at AX sizes, text grows vertically).
        self.assertIn('CYTelegramMessageBubble(', read('App/MessagingHistoryView.swift'))
        components = read('App/MessagingComponents.swift')
        bubble = components.split('struct CYTelegramMessageBubble<Sender: View, Content: View>: View {', 1)[1]
        bubble = bubble[:re.search(r'\n(?:@MainActor |private |fileprivate )*(?:struct|final class|class|enum|extension) ', bubble).start()]
        for forbidden in ['URLSession', 'AsyncImage', 'import AVFoundation', 'Coordinator', 'MessagingMessage', 'ShopNPCMessage', 'delivered', 'readReceipt', 'Task {', 'await ']:
            self.assertNotIn(forbidden, bubble)
        self.assertIn('typeSize.isAccessibilitySize ? 0 : bubbleSideRoom', bubble)
        self.assertIn('fixedSize(horizontal: false, vertical: true)', bubble)
    def test_history_preserves_authority_and_pagination_anchor(self):
        text = read('App/MessagingHistoryView.swift')
        for token in ['message.senderID == accountID && accountID > 0', 'scrollPosition(id: $visibleMessageID, anchor: .top)', 'visibleMessageID = anchor', 'loadedIdentity == reader.identity', 'generation == request', 'MessagingMessageDetailView', 'scrollDismissesKeyboard(.interactively)']:
            self.assertIn(token, text)
        # Telegram-style chat (7125ef7fc): the composer is CYTelegramMessageComposer on the same MessageActionCoordinator
        # and the same MessageComposerModel that MessageActionComposer uses.
        self.assertIn('CYTelegramMessageComposer(\n                    coordinator: sender,', text)
        composer = read('App/MessagingComponents.swift').split('struct CYTelegramMessageComposer: View {', 1)[1].split('var body', 1)[0]
        self.assertIn('@StateObject private var model: MessageComposerModel', composer)
        self.assertIn('coordinator: MessageActionCoordinator,', composer)
    def test_im_outcomes_not_mapped_to_delivery(self):
        text = read('App/MessageActionComposer.swift')
        for token in ['case .sending:', 'case .outcomeUnknown,.rejected:', 'message.send.unknown', 'message.send.accepted', 'model.draft="";confirmsRetry=false']:
            self.assertIn(token, text)
        # F-10: the keyboard toolbar's floating 完成 pill covered Send; the composer has none.
        self.assertNotIn('message.send.keyboard.done', text)
        self.assertNotIn('checkmark', text)
    def test_npc_requires_review_and_preserves_cancelled_draft(self):
        text = read('App/ShopNPCView.swift')
        self.assertIn('coordinator.reviewText(draft)', text)
        self.assertIn('await coordinator.transmit(reviewID: review.id, intent: intent)', text)
        self.assertIn('coordinator.pending == nil, coordinator.failure == nil', text)
        self.assertIn('Button(role: .cancel) { coordinator.cancelReview(); revision += 1 }', text)
        self.assertIn('.safeAreaInset(edge: .bottom) {', text)
    def test_npc_lifecycle_and_voice_grants_still_fail_closed(self):
        text = read('App/ShopNPCView.swift')
        for token in ['shopNPC.disclosure', 'shopNPC.voiceDisclosure', 'shopNPC.transmissionDisclosure', '.onDisappear { cancelSensitiveConfirmation(); invalidate() }', '.onChange(of: coordinator.scope)', '.onChange(of: coordinator.grants)', 'phase != .active', 'capture?.cancel()', 'grants.voiceAllowed', 'grants.microphone', 'startAfterExplicitMicrophoneIntent']:
            self.assertIn(token, text)
        self.assertNotIn('requestRecordPermission', text)
    def test_merchant_resources_and_chat_have_separate_authority(self):
        text = read('App/MerchantNPCViews.swift')
        for token in ['MerchantNPCChatCoordinator', 'MerchantNPCResourcesCoordinator', 'model.coordinator.canSend', 'model.coordinator.invalidate()', 'referenceChat.merchantAI', 'reply.safeText', 'reply.outcomeStatus']:
            self.assertIn(token, text)
        self.assertNotIn('ShopNPCCoordinator', text)
        self.assertIn('coordinator.canRetry', read('App/MerchantNPCRecoveryPresentation.swift'))
    def test_progress_never_infers_total_or_success(self):
        text = read('Core/PlayTaskSummaryPresentation.swift')
        for token in ['snapshot.displayedDoneCount', 'snapshot.result.total', 'count > 0', '(0...count).contains(done)', 'candidates.count == 1', 'snapshot.availability == .active']:
            self.assertIn(token, text)
        for forbidden in ['total = snapshot.visibleNodes.count', 'func submit', 'Timer', 'URLSession']:
            self.assertNotIn(forbidden, text)
    def test_status_uses_existing_server_facts(self):
        text = read('Core/PlayTaskSummaryPresentation.swift')
        self.assertIn('if snapshot.isDone(node)', text)
        self.assertIn('snapshot.isLocked(node)', text)
        self.assertIn('snapshot.result.mode == 2 && node.selfReported == true', text)
        self.assertIn('else { self = .unknown }', text)
    def test_summary_is_bilingual_phase_only_and_motion_aware(self):
        text = read('App/PlayTaskSummaryView.swift')
        for token in ['@Environment(\\.locale)', 'appLocalized("referenceTask.completedCount", locale: locale)', 'referenceTask.phaseOnly', '@QuestifyReduceMotion', '$0.animation = nil', 'QuestifyStatusBadge']:
            self.assertIn(token, text)
        self.assertNotIn('String(localized:', text)
    def test_current_task_uses_existing_destination_and_unknown_gate(self):
        text = read('App/PlayExperienceView.swift')
        for token in ['model.hasCurrentMediaSnapshot, !model.unresolved', 'PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID', 'Button("referenceTask.open") { selectedNode = id }', '.navigationDestination(item: $selectedNode)']:
            self.assertIn(token, text)
    def test_key_only_fragment_is_additive_and_bilingual(self):
        fragment = json.loads(read('Resources/ReferenceChatTaskLocalizations.fragment.json'))['strings']
        catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        self.assertEqual(len(fragment), 10)
        for key, value in fragment.items():
            self.assertTrue(key.startswith(('referenceChat.', 'referenceTask.')))
            self.assertEqual(catalog[key], value)
            for lang in ['en', 'zh-Hans']:
                self.assertTrue(value['localizations'][lang]['stringUnit']['value'])
    def test_runtime_regressions_authored_without_claiming_execution(self):
        self.assertEqual(read('Tests/CoreTests/PlayTaskSummaryPresentationTests.swift').count('func test'), 10)
        self.assertEqual(read('Tests/AppUnitTests/ReferenceChatTaskAppTests.swift').count('func test'), 3)

    def test_app_unit_layout_does_not_assign_read_only_system_motion_preference(self):
        test = (ROOT / 'Tests/AppUnitTests/ReferenceChatTaskAppTests.swift').read_text()
        self.assertNotIn('.environment(\\.accessibilityReduceMotion,', test)
        self.assertIn('$0.animation = nil; $0.disablesAnimations = true', test)
        self.assertIn('testSummaryCanRenderBothLanguagesAtMaximumTextWithAnimationsDisabled', test)
        self.assertIn('XCTAssertEqual(snapshot.displayedDoneCount, 0', test)

    def test_known_read_only_environment_write_matcher_has_positive_and_negative_controls(self):
        pattern = r"\.environment\s*\(\s*\\(?:EnvironmentValues)?\.\s*(accessibilityReduceMotion|colorSchemeContrast)\s*,"
        for source in [r"view.environment(\.accessibilityReduceMotion, true)",
                       r"view.environment(\.colorSchemeContrast, .increased)",
                       ".environment(\n \\EnvironmentValues.colorSchemeContrast, .standard)"]:
            self.assertRegex(source, pattern)
        for source in [r"@Environment(\.accessibilityReduceMotion) var reduced",
                       r"view.environment(\.locale, selectedLocale)",
                       r"view.environment(\.accessibilityEnabled, true)",
                       "host.traitOverrides.accessibilityContrast = .high"]:
            self.assertNotRegex(source, pattern)

    def test_app_and_tests_do_not_write_known_read_only_environment_values(self):
        pattern = r"\.environment\s*\(\s*\\(?:EnvironmentValues)?\.\s*(accessibilityReduceMotion|colorSchemeContrast)\s*,"
        violations = []
        for directory in ['App', 'Tests']:
            for path in (ROOT / directory).rglob('*.swift'):
                for match in re.finditer(pattern, path.read_text()):
                    violations.append(str(path.relative_to(ROOT)) + ':' + match.group(1))
        self.assertEqual(violations, [])
