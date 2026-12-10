"""Native UI source regressions only; requires Apple UI tests for runtime proof."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def source(path):
    return (ROOT / path).read_text()


class NativeUIAccessibilitySemanticsChecks(unittest.TestCase):
    def test_fixture_viewport_ignores_presenting_bars_under_a_sheet(self):
        helper = source('Tests/AppUITests/FailureScreenshot.swift')
        # The probe now walks one AX snapshot generation: the last in-screen bar belongs to the presented layer.
        for expected in ['foregroundBarFrame(.navigationBar)', 'foregroundBarFrame(.toolbar)', 'foregroundBarFrame(.keyboard)',
                         'hierarchy.last { $0.elementType == type && !$0.frame.isEmpty && screen.intersects($0.frame) }',
                         '$0.descendants(matching: .button).count == 0',
                         'frame.maxY + 4', 'frame.minY - 4',
                         'frame.minY >= bounds.minY', 'frame.maxY <= bounds.maxY', 'element.isHittable',
                         'guard attempt < maximumSwipes']:
            self.assertIn(expected, helper)
        self.assertNotIn('app.navigationBars.firstMatch', helper)
        self.assertNotIn('app.toolbars.firstMatch', helper)
        self.assertNotIn('bar.isHittable', helper)

    def test_club_review_keeps_content_rejection_and_exact_failure_image(self):
        tests = source('Tests/AppUITests/ClubGovernanceFlowTests.swift')
        for expected in ['let revealed = revealFixtureElement(element, in: app)',
                         'if !revealed { attachFixtureScreenshot(self, app: app,',
                         'XCTAssertTrue(revealed, app.debugDescription)',
                         'testAudienceUnknownIsNotZeroAndReviewRequiresContent',
                         'XCTAssertTrue(presentingAction.isHittable)',
                         'XCTAssertTrue(modalBar.isHittable)',
                         'if presentingAction.exists { XCTAssertFalse(presentingAction.isHittable) }',
                         'XCTAssertTrue(app.staticTexts["club.gov.formError"].waitForExistence(timeout: 5))',
                         'XCTAssertFalse(app.buttons["club.gov.confirm"].exists)',
                         'attachFixtureScreenshot(self, app: app, name: "Club notification rejects missing content")']:
            self.assertIn(expected, tests)
        self.assertLess(tests.index('if !revealed { attachFixtureScreenshot'),
                        tests.index('XCTAssertTrue(revealed,'))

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
        tests = source('Tests/AppUITests/SettingsNativeFlowTests.swift')
        for expected in ['testFailedSaveKeepsPreviousValueAndNextTapCanSave',
                         'testSoundSixDefaultsSaveBackAndReopen',
                         'tapNativeSwitch(forest); expectSwitch(forest, value: "1")']:
            self.assertIn(expected, tests)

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
        tests = source('Tests/AppUITests/PlayExperienceFlowTests.swift')
        self.assertIn('XCTAssertEqual(field.value as? String, "Synthetic answer")', tests)
        self.assertIn('exists == true AND enabled == true', tests)

    def test_player_manual_input_has_explicit_keyboard_exit(self):
        view = source('App/PlayerTaskEvidenceView.swift')
        for value in ['@FocusState private var manualFocused', '.focused($manualFocused)',
                      '.scrollDismissesKeyboard(.interactively)', 'playerEvidence.keyboard.done',
                      'private func clear() { manualFocused = false; reviewOwner.retire() }']:
            self.assertIn(value, view)
        tests = source('Tests/AppUITests/NativeNavigationCompletionUITests.swift')
        self.assertIn('XCTAssertFalse(app.keyboards.firstMatch.exists', tests)
        self.assertIn('XCTAssertFalse(manualReview.isEnabled)', tests)

    def test_receipt_and_disabled_pass_identifiers_target_semantic_leaves(self):
        self.assertIn('let message = app.staticTexts["team.message"]', source('Tests/AppUITests/TeamFlowTests.swift'))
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
        tests = source('Tests/AppUITests/TemplateOwnShelfFlowTests.swift')
        self.assertIn('fixtureTemplate.review.signOut', tests)
        self.assertIn('XCTAssertFalse(app.buttons["templateAuthor.shelf.confirm"].exists)', tests)


    def test_switch_taps_require_visible_frames_and_preserve_exact_outcomes(self):
        tests = source('Tests/AppUITests/SettingsNativeFlowTests.swift')
        helper = source('Tests/AppUITests/FailureScreenshot.swift')
        for expected in ['element.descendants(matching: .switch).firstMatch',
                         'revealFixtureElement(control, in: app)',
                         'element.isEnabled, control.isEnabled',
                         'control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()']:
            self.assertIn(expected, helper)
        for expected in ['tapFixtureNativeSwitch(element, in: app, file: file, line: line)',
                         'reveal(app.staticTexts["settingsNative.sound.error"])',
                         'expectSwitch(sound, value: "1")', 'expectSwitch(sound, value: "0")',
                         'back(); open("settingsNative.openSound")']:
            self.assertIn(expected, tests)
        self.assertNotIn('sound.tap()', tests)
        self.assertNotIn('forest.tap()', tests)

    def test_report_receipt_exposes_exact_semantic_status(self):
        view = source('App/PublicMerchantReviewEditor.swift')
        self.assertIn('.accessibilityValue(Text(verbatim: receipt.status))', view)
        self.assertIn('.accessibilityIdentifier("merchant.publicHome.status")', view)
        tests = source('Tests/AppUITests/PublicMerchantHomeFlowTests.swift')
        self.assertIn('XCTAssertEqual(status.value as? String, "PENDING_PLATFORM_REVIEW"', tests)
        self.assertIn('XCTAssertFalse(app.buttons["merchant.publicHome.confirm"].exists)', tests)
        self.assertIn('XCTAssertFalse(app.staticTexts["merchant.publicHome.writeFailure"].exists)', tests)

    def test_square_save_verifies_new_draft_and_scrolls_back_to_local_status(self):
        tests = source('Tests/AppUITests/SquareWorkspaceFlowTests.swift')
        for expected in ['"--uitesting-reset-language"', '"-AppleLocale"',
                         'reveal(savedBody, in: app)',
                         'reveal(status, in: app, upwards: false)',
                         'XCTAssertEqual(status.label, "已保存在本机"',
                         'XCTAssertFalse(app.buttons["squareWorkspace.saveServer"].isEnabled)']:
            self.assertIn(expected, tests)

    def test_operating_market_has_separate_exact_accessible_value(self):
        view = source('App/SettingsAboutView.swift')
        self.assertIn('.accessibilityLabel(Text("region.market"))', view)
        self.assertIn('.accessibilityValue(Text(verbatim: SettingsHomePage.marketText(market)))', view)
        # marketText is the exact raw market or the shared unknown placeholder, never a default market.
        self.assertIn('market?.rawValue ?? unknownDisplay', source('Core/SettingsIdentityApplications.swift'))
        tests = source('Tests/AppUITests/SettingsNativeFlowTests.swift')
        self.assertIn('XCTAssertEqual(market.value as? String, "US")', tests)
        self.assertIn('XCTAssertFalse(app.staticTexts["settingsNative.legal.sourceNotice"].exists)', tests)

    def test_growth_asserts_values_instead_of_unrelated_bare_text(self):
        view = source('App/GrowthCenterView.swift')
        self.assertIn('.accessibilityValue(pointsValue(board.me.score))', view)
        self.assertIn('leaderboardRow(rank: board.me.rank)', view)
        self.assertIn('.accessibilityValue(rankValue(rank))', view)
        self.assertIn('return Text("growth.unknownValue")', view)
        self.assertIn('return Text("growth.unranked")', view)
        tests = source('Tests/AppUITests/GrowthCenterFlowTests.swift')
        self.assertIn('XCTAssertEqual(points.value as? String, value)', tests)
        self.assertIn('XCTAssertEqual(rank.value as? String, "Not ranked yet")', tests)
        self.assertEqual(tests.count('expectPoints("640")'), 3)

    def test_object_menu_keeps_native_action_and_asserts_category_translation(self):
        view = source('App/ObjectCardViews.swift')
        # OCARDS-3b (r10, MP subpackageP3/object-cards/index/index.wxml:14-16): the category Menu is a toolbar item.
        self.assertIn('ToolbarItem(placement: .topBarTrailing)', view)
        self.assertIn('.accessibilityIdentifier("objects.filter")', view)
        self.assertIn('await model.load(category: category, reader: reader)', view)
        tests = source('Tests/AppUITests/ObjectCardFlowTests.swift')
        self.assertIn('app.descendants(matching: .any)["objects.filter"].firstMatch', tests)
        self.assertIn('XCTAssertEqual(category.label, label)', tests)
        for category in ['selectCategory(5, label: "Books and stationery")',
                         'selectCategory(4, label: "Food and drinks")']:
            self.assertIn(category, tests)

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
        tests = source('Tests/AppUITests/PublicMerchantHomeFlowTests.swift')
        self.assertIn('"merchant.publicHome.confirm"', tests)
        self.assertIn('"PENDING_PLATFORM_REVIEW"', tests)

    def test_home_feed_reveals_activation_point_and_keeps_exact_typed_destination(self):
        tests = source('Tests/AppUITests/HomeFeedFlowTests.swift')
        self.assertIn('element.frame.midY > top + 12', tests)
        self.assertIn('element.frame.midY < app.frame.maxY - 80', tests)
        self.assertIn('XCTAssertEqual(app.staticTexts["homeFeed.destination.activity"].label, "Synthetic activity destination 7")', tests)
        self.assertIn('"Currency not provided"', tests)
        self.assertIn('XCTAssertFalse(app.buttons["Buy"].exists)', tests)
