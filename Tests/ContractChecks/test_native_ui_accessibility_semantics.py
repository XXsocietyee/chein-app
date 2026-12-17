"""Native UI source regressions only; requires Apple UI tests for runtime proof."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def source(path):
    return (ROOT / path).read_text()


class NativeUIAccessibilitySemanticsChecks(unittest.TestCase):
    def test_motion_reminder_host_ids_do_not_override_interactive_children(self):
        view = source('App/NativeMotionReminderViews.swift')
        for family in ['steps', 'reminder']:
            self.assertNotIn('}.accessibilityIdentifier("nativePlatform.' + family + '.host")', view)
            # The host id sits on the combined header row only, never on a container around interactive children.
            self.assertIn('.accessibilityAddTraits(.isHeader)\n            .accessibilityIdentifier("nativePlatform.' + family + '.host")', view)
        for key in ['steps.read', 'steps.disabled', 'steps.count', 'reminder.enable', 'reminder.issue']:
            # cloud-1209 liquid-rest1: the exclusive step actions share one primary helper that takes `identifier:`.
            self.assertTrue('.accessibilityIdentifier("nativePlatform.' + key + '")' in view
                            or 'identifier: "nativePlatform.' + key + '"' in view, key)
    def test_sound_switch_has_control_sized_frame_and_retains_transactional_storage(self):
        view = source('App/SettingsSupportSections.swift')
        toggle = view[view.index('private func soundToggle'):view.index('@MainActor struct SettingsUnavailableFeatureView')]
        for expected in ['Toggle(', '.labelsHidden()', '.toggleStyle(.switch)', '.fixedSize()',
                         '.accessibilityLabel(Text(LocalizedStringKey(key.titleKey)))',
                         '.disabled(model.state.isBusy)', 'await model.set(key, to: value)']:
            self.assertIn(expected, toggle)
        coordinator = source('Core/SettingsSoundPreferences.swift')
        self.assertLess(coordinator.index('try await store.write(next)'), coordinator.index('state.preferences = next'))

    def test_essential_legal_source_notice_uses_adaptive_primary_contrast(self):
        view = source('App/SettingsLegalDocumentView.swift')
        # native r2 (84fd0d480): the system adaptive secondary label style (light/dark/increased-contrast aware)
        # replaces the design-system tokens; never the low-contrast tertiary style or an opacity fade.
        self.assertIn('Label("settingsNative.legal.sourceNotice", systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)', view)
        # B-AG-01 (fix-r3): the version + date footer is one ViewThatFits block with the same secondary style.
        self.assertIn('.font(.footnote).foregroundStyle(.secondary).padding(.top, 16)', view)
        self.assertNotIn('.foregroundStyle(.tertiary)', view)
        self.assertNotIn('.opacity(', view)

    def test_adaptive_review_cancel_preserves_answer_and_consumes_submission_first(self):
        view = source('App/PlayExperienceView.swift')
        consume = view.index('self.review = nil // Consume before adaptive dismissal')
        send = view.index('Task { await model.submit(review) }', consume)
        self.assertLess(consume, send)
        self.assertIn('if !visible, review != nil { model.cancelReview(); review = nil }', view)

    def test_player_manual_input_has_explicit_keyboard_exit(self):
        view = source('App/PlayerTaskEvidenceView.swift')
        for value in ['@FocusState private var manualFocused', '.focused($manualFocused)',
                      '.scrollDismissesKeyboard(.interactively)', 'playerEvidence.keyboard.done',
                      'private func clear() { manualFocused = false; reviewOwner.retire() }']:
            self.assertIn(value, view)

    def test_receipt_and_disabled_pass_identifiers_target_semantic_leaves(self):
        view = source('App/OrderPassPreviewView.swift')
        self.assertNotIn('}.accessibilityIdentifier("orderLifecycle.pass.preview")', view)
        # The disabled state is the system empty state: the title leaf carries the preview id, the description says
        # disabled, and the container keeps its own id (native r2 ContentUnavailableView).
        self.assertRegex(view, r'ContentUnavailableView \{\s*Label \{ Text\("verificationCode\.ticket\.title"\)\.accessibilityIdentifier\("orderLifecycle\.pass\.preview"\) \}'
                               r' icon: \{ Image\(systemName: "ticket"\) \}\s*\} description: \{\s*Text\("verificationCode\.phase\.disabled"\)\s*\}'
                               r' actions: \{[\s\S]*?\}\s*\}'
                               r'\s*\.accessibilityIdentifier\("verificationCode\.disabled"\)')
        # k60-states #827: the pushed disabled state offers 返回 / Back (F11), never a dead end.
        self.assertIn('accessibilityIdentifier("verificationCode.disabled.back")', view)

    def test_shelf_account_event_is_delivered_inside_active_review(self):
        fixture = source('App/TemplateAuthoringFixtureSupport.swift')
        self.assertIn('fixtureSignOut: { context.signOut() }', fixture)


    def test_report_receipt_exposes_exact_semantic_status(self):
        view = source('App/PublicMerchantReviewEditor.swift')
        self.assertIn('.accessibilityValue(Text(verbatim: receipt.status))', view)
        self.assertIn('.accessibilityIdentifier("merchant.publicHome.status")', view)

    def test_operating_market_has_separate_exact_accessible_value(self):
        view = source('App/SettingsAboutView.swift')
        self.assertIn('.accessibilityLabel(Text("region.market"))', view)
        self.assertIn('.accessibilityValue(Text(verbatim: SettingsHomePage.marketText(market)))', view)
        # marketText is the exact raw market or the shared unknown placeholder, never a default market.
        self.assertIn('market?.rawValue ?? unknownDisplay', source('Core/SettingsIdentityApplications.swift'))

    def test_growth_asserts_values_instead_of_unrelated_bare_text(self):
        view = source('App/GrowthCenterView.swift')
        self.assertIn('.accessibilityValue(pointsValue(board.me.score))', view)
        self.assertIn('leaderboardRow(rank: board.me.rank)', view)
        self.assertIn('.accessibilityValue(rankValue(rank))', view)
        self.assertIn('return Text("growth.unknownValue")', view)
        self.assertIn('return Text("growth.unranked")', view)

    def test_object_menu_keeps_native_action_and_asserts_category_translation(self):
        view = source('App/ObjectCardViews.swift')
        # OCARDS-3b (r10, MP subpackageP3/object-cards/index/index.wxml:14-16): the category Menu is a toolbar item.
        self.assertIn('ToolbarItem(placement: .topBarTrailing)', view)
        self.assertIn('.accessibilityIdentifier("objects.filter")', view)
        self.assertIn('await model.load(category: category, reader: reader)', view)

    def test_report_action_identity_and_navigation_survive_parent_disappearance(self):
        reviews = source('App/PublicMerchantReviewsView.swift')
        self.assertNotIn('}.accessibilityIdentifier("merchant.publicHome.review.', reviews)
        self.assertIn('.accessibilityIdentifier("merchant.publicHome.report.\\(item.id)")', reviews)
        self.assertIn('if loadedKey == key, let snapshot', reviews)
        self.assertIn('current == key, !Task.isCancelled', reviews)
        self.assertIn('.onDisappear { generation += 1; loading = false }', reviews)
        home = source('App/PublicMerchantHomeView.swift')
        self.assertIn('else if loading || loadedKey != key', home)
        self.assertIn('snapshot == key, !Task.isCancelled', home)
        self.assertIn('.onDisappear { generation += 1; loading = false }', home)
