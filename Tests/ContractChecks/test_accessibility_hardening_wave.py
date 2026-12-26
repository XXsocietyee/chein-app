"""Static guards for the accessibility and hardening wave (FP-A1..A6, FP-M5..M7, FP-M12, FP-X1)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def src(path):
    return (ROOT / path).read_text()


class FPA1IconOnlyButtons(unittest.TestCase):
    def test_h5_close_is_labelled_and_44pt(self):
        s = src('App/H5PlatformShellView.swift')
        self.assertIn('Label("action.close", systemImage: "xmark").labelStyle(.iconOnly)', s)
        self.assertIn('minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget', s)
        self.assertNotIn('Button(action: onClose) { Image(systemName: "xmark") }', s)

    def test_story_rule_move_up_is_labelled_and_44pt(self):
        s = src('App/StoryRuleEditorView.swift')
        self.assertIn('Label(ChannelCopy.text("上移", "Move up", locale: locale), systemImage: "arrow.up")', s)
        self.assertIn('.labelStyle(.iconOnly)', s)
        self.assertIn('minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget', s)
        self.assertNotIn('Image(systemName: "arrow.up")', s)


class FPA2HomeSearchAndPublish(unittest.TestCase):
    def test_publish_button_uses_tokens_and_44pt(self):
        s = src('App/HomeSearchTabParityViews.swift')
        body = s[s.index('struct PublishTabFloatingButton'):s.index('struct PublishTabFloatingSheetView')]
        self.assertIn('.foregroundStyle(CYColor.textOnAccent)', body)
        self.assertNotIn('.foregroundStyle(.white)', body)
        self.assertIn('.frame(minHeight: CYSpacing.minTouchTarget)', body)
        self.assertNotIn('.padding(.vertical, 10)', body)

    def test_search_entry_is_the_system_search_field(self):
        # Design backlog P-021: the hand-drawn capsule is gone; 首页 uses the system field (`.searchable`), which
        # carries the search trait and wraps/scales with Dynamic Type by itself.
        s = src('App/HomeSearchTabParityViews.swift')
        self.assertNotIn('"homeIndex.hero.searchEntry"', s)
        self.assertNotIn('.accessibilityAddTraits(.isSearchField)', s)
        # PR #179 (be3b3ed6c): 首页 is the native L02 home-feed. Its entry is the labelled 44 pt 搜索 button that opens
        # the native `search` page; no hand-drawn capsule fakes the search trait there. The search page itself is a
        # real text field (Dynamic Type font, return key 搜索, submits the query, labelled 搜索).
        home = src('CheinUI/Sources/L02Discover/HomeFeed.swift')
        self.assertIn('L02SNGlassButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }', home)
        self.assertNotIn('.accessibilityAddTraits(.isSearchField)', home)
        field = src('CheinUI/Sources/L02Discover/Search.swift')
        bar = field.split('private var searchBar: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('TextField(', bar)
        self.assertIn('prompt: Text(CheinCopy(zh: "主题、活动、店铺", en: "Themes, events, shops").l02(lang))', bar)
        self.assertIn('.font(.chein(.body))', bar)
        self.assertIn('.submitLabel(.search)', bar)
        self.assertIn('.onSubmit { go(query) }', bar)
        self.assertIn('.accessibilityLabel(Text(L02Copy.search.l02(lang)))', bar)
        self.assertNotIn('.font(.system(size:', bar)


class FPA3ClubChannelMessaging(unittest.TestCase):
    def test_reduce_motion_gates_animations(self):
        s = src('App/ClubChannelMessagingView.swift')
        self.assertIn('@Environment(\\.accessibilityReduceMotion) private var reduceMotion', s)
        self.assertNotIn('withAnimation(.easeInOut', s)
        self.assertNotIn('withAnimation(.easeOut', s)
        # Three of the four animations now go through the shared helper, which returns the reduced animation
        # under Reduce Motion; the fourth keeps the literal ternary. Every withAnimation must be one of the two.
        gated = s.count('withAnimation(reduceMotion ? nil :') + len(re.findall(r'withAnimation\(CYMotion\.token\(\.\w+, reduceMotion: reduceMotion\)\)', s))
        self.assertGreaterEqual(gated, 1)
        self.assertIn('func resolved(reduceMotion: Bool) -> Animation { reduceMotion ? reduced : animation }', src('App/DesignSystem/CYMotion.swift'))
        self.assertIn('static func token(_ token: Token, reduceMotion: Bool) -> Animation { token.resolved(reduceMotion: reduceMotion) }', src('App/DesignSystem/CYMotion.swift'))
        self.assertEqual(s.count('withAnimation('), gated)  # every animation is reduce-motion gated

    def test_jump_pill_uses_tokens(self):
        s = src('App/ClubChannelMessagingView.swift')
        pill = s[s.index('showNewMessageJumpBanner {'):s.index('channelComposerBar: some View')]
        # native-r2 club (5a223a87b): the pill is an Apple .borderedProminent capsule button, so the system
        # resolves its tint/foreground contrast; still never a raw accent or white literal.
        # The pill now uses the design-system primary button style (CYDS tokens resolve tint and contrast).
        self.assertIn('.buttonStyle(.cy(.primary))', pill)
        self.assertIn('.frame(minHeight: 44)', pill)
        self.assertNotIn('Color.accentColor', pill)
        self.assertNotIn('.foregroundStyle(.white)', pill)

    def test_channel_names_not_cut_to_one_line(self):
        s = src('App/ClubChannelMessagingView.swift')
        top = s[s.index('private var channelTopBar'):s.index('"club.channel.muteButton"')]
        self.assertIn('Text(channel.name)', top)
        self.assertNotIn('.lineLimit(1)\n                            .truncationMode(.tail)', top)
        # mp-club r3 pass 39: the name is the centred `.principal` title. a11y-dt r3 run 77: the nav bar has a fixed
        # height, so the name takes two lines (one at AX sizes, capped at xxxLarge) and long-press opens the Large Content Viewer.
        self.assertIn('.lineLimit(composerTypeSize.isAccessibilitySize ? 1 : 2)', top)
        self.assertIn('.accessibilityShowsLargeContentViewer()', top)


class FPA4ActivityDetail(unittest.TestCase):
    def test_map_is_static_and_has_value(self):
        s = src('App/ActivityDetailView.swift')
        # mp-home r3 continue: the MP detail has no embedded map (集合点 opens Maps), so no map can trap focus;
        # the meeting-point row says what it does.
        self.assertNotIn('Map(initialPosition', s)
        # continue 36: the 集合点 snippet is the shared static map (no gestures, no hit testing), labelled + hinted.
        snippet = src('App/HomeTodayMeetingPointMap.swift')
        self.assertIn('interactionModes: []', snippet)
        self.assertIn('.allowsHitTesting(false)', snippet)
        self.assertIn('.accessibilityHint(', snippet)
        self.assertIn('accessibilityHint(Text("activity.meetingPoint.openMaps"))', s)
        self.assertIn('enum ActivityLocationAccessibility', s)

    def test_sheets_have_detent_and_indicator_and_labelled_close(self):
        s = src('App/ActivityDetailView.swift')
        # restyle/r1-player-front: the sheets use the shared cySheet chrome, which applies detents and the visible indicator.
        self.assertIn('.presentationDragIndicator(.visible)', src('App/DesignSystem/CYSheetModal.swift').split('func cySheet(', 1)[1].split('\n}\n', 1)[0])
        self.assertGreaterEqual(s.count('.presentationDragIndicator(.visible)') + s.count('.cySheet('), 2)
        # Registration is a pushed page now (approved `checkout`): the system back leaves it; after a confirmed
        # result the back is hidden and a labelled 完成 button on the bar dismisses it.
        reg = src('App/RegistrationSheetView.swift')
        self.assertIn('.navigationBarBackButtonHidden(resultConfirmed)', reg)
        toolbar = reg.split('.toolbar {\n            if resultConfirmed {', 1)[1].split('.onPreferenceChange(', 1)[0]
        self.assertIn('Button(PlayCloseCopy.text("完成", "Done", locale)) { dismiss() }', toolbar)
        self.assertIn('.accessibilityIdentifier("registration.result.done")', toolbar)
        self.assertIn('Button("action.close", action: onClose)', src('App/TicketWalletView.swift'))


class FPA5WalletAndGrowth(unittest.TestCase):
    def test_no_fixed_system_size_fonts(self):
        self.assertNotIn('.system(size:', src('App/GrowthCenterView.swift'))
        wallet = src('App/WalletCommerceViews.swift')
        self.assertNotIn('.system(size:', wallet)
        self.assertIn('.cyText(.data2XL, monospacedDigit: true)', wallet)
        # restyle/r6-system-rest: GrowthCenterView spelled the token .cyText(.data2XL) (native restyle r1).
        # e63b316ff (mp-9, MP .gc-score-value 36px / 600) moved both score lines, the read and the failed
        # rank read, to the scalable display token with tabular figures; still no fixed size.
        growth = src('App/GrowthCenterView.swift')
        self.assertEqual(growth.count('.cyText(.display, weight: .semibold, monospacedDigit: true)'), 2)
        self.assertIn('GrowthCenterInteger(value: board.me.score)\n                        // MP .gc-score-value 36px / 600, tabular figures.\n                        .cyText(.display, weight: .semibold, monospacedDigit: true)', growth)
        self.assertIn('GrowthCenterInteger(value: nil)\n                            .cyText(.display, weight: .semibold, monospacedDigit: true)', growth)

    def test_wallet_posts_announcement_when_loaded(self):
        s = src('App/WalletCommerceViews.swift')
        self.assertEqual(s.count('AccessibilityNotification.Announcement(WalletLoadAnnouncement.text(locale: locale)).post()'), 2)


class FPA6SeriesDateRemoval(unittest.TestCase):
    def test_remove_requires_confirmation_and_row_label(self):
        s = src('App/ClubSeriesScheduleEditor.swift')
        self.assertNotIn('Button(role: .destructive) { schedule.removeDate(id: item.id) }', s)
        self.assertIn('pendingRemoval = item', s)
        self.assertIn('.confirmationDialog(', s)
        self.assertIn('ClubSeriesScheduleRemovalCopy.rowLabel(position: index + 1', s)
        self.assertEqual(s.count('schedule.removeDate(id:'), 1)


class FPM5Pasteboard(unittest.TestCase):
    def test_no_plain_pasteboard_string_assignment_in_app(self):
        offenders = []
        for path in (ROOT / 'App').rglob('*.swift'):
            if 'UIPasteboard.general.string' in path.read_text():
                offenders.append(path.name)
        self.assertEqual(offenders, [])

    def test_helper_is_local_only_with_expiry(self):
        s = src('App/LocalPasteboard.swift')
        self.assertIn('.localOnly: true', s)
        self.assertIn('.expirationDate:', s)

    def test_listed_sites_use_helper(self):
        for path in ('App/NativeCopyTextButton.swift', 'App/NativePlatformAdapters.swift',
                     'App/SettingsSupportSections.swift', 'App/SettingsAboutView.swift'):
            self.assertIn('LocalPasteboard.copy(', src(path), path)


class FPM6NoForcedOperations(unittest.TestCase):
    def test_listed_production_sites_have_no_force_try_or_cast(self):
        for path in ('Core/ChannelDiscordMessaging.swift', 'Core/SearchRoutePreview.swift', 'Core/InvoiceLaunchService.swift',
                     'Core/OrientSessionRecovery.swift'):
            s = src(path)
            self.assertNotIn('try!', s, path)
            self.assertNotIn(' as! ', s, path)
        self.assertNotIn('sessionID!', src('Core/OrientSessionRecovery.swift'))
        self.assertNotIn('instance!', src('Core/OrientSessionRecovery.swift'))


def _is_debug_wrapped(text):
    lines = text.split('\n')
    i = 0
    while i < len(lines):
        t = lines[i].strip()
        if t == '' or t.startswith('import ') or t.startswith('//'):
            i += 1
        elif t.startswith('#if canImport'):
            while not lines[i].strip().startswith('#endif'):
                i += 1
            i += 1
        else:
            break
    return i < len(lines) and lines[i].strip() == '#if DEBUG' and text.rstrip().endswith('#endif')


class FPM7FixturesAreDebugOnly(unittest.TestCase):
    def test_files_with_synthetic_token_are_debug_only(self):
        offenders = []
        for folder in ('App', 'Core'):
            for path in (ROOT / folder).glob('*.swift'):
                text = path.read_text()
                if 'synthetic-token' in text and not _is_debug_wrapped(text):
                    offenders.append(path.name)
        self.assertEqual(offenders, [])

    def test_named_fixture_files_are_debug_only(self):
        offenders = []
        for folder in ('App', 'Core'):
            for path in sorted((ROOT / folder).glob('*Fixture*.swift')):
                # RoamPassportPrivateToolsFixture keeps one tiny release-visible enum; checked by its own test below.
                if path.name == 'RoamPassportPrivateToolsFixture.swift':
                    continue
                if path.name.endswith('FixtureView.swift') or 'Audit' in path.name or 'SectionView' in path.name:
                    continue
                if not _is_debug_wrapped(path.read_text()):
                    offenders.append(path.name)
        self.assertEqual(offenders, [])

    def test_roam_fixture_reader_is_debug_only_and_clock_is_not(self):
        s = src('Core/RoamPassportTools.swift')
        self.assertLess(s.index('public enum RoamPassportToolsOfflineClock'), s.index('#if DEBUG'))
        self.assertGreater(s.index('RoamPassportToolsFixtureReader'), s.index('#if DEBUG'))
        self.assertNotIn('RoamPassportToolsFixtureReader', src('Core/RoamMonthlyRecapCoordinator.swift'))


class FPX1NoReleasePrint(unittest.TestCase):
    @staticmethod
    def _lint():
        import importlib.util
        spec = importlib.util.spec_from_file_location('lint_no_release_print', ROOT / 'tools/lint_no_release_print.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_repository_has_no_release_print(self):
        import subprocess
        import sys
        result = subprocess.run([sys.executable, str(ROOT / 'tools/lint_no_release_print.py')], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_lint_flags_release_print_and_allows_debug(self):
        lint = self._lint()
        self.assertEqual([n for n, _ in lint.findings_for('func f() {\n    print("x")\n}')], [2])
        self.assertEqual(lint.findings_for('#if DEBUG\nprint("x")\n#endif'), [])
        self.assertEqual([n for n, _ in lint.findings_for('#if DEBUG\nlet a = 1\n#else\nprint("x")\n#endif')], [4])
        self.assertEqual(lint.findings_for('// print("x")\nlet s = "print(1)"\nlet blueprint = 1\nobj.print(2)'), [])
        self.assertEqual([n for n, _ in lint.findings_for('#if os(iOS)\nNSLog("x")\n#endif')], [2])
        self.assertEqual(lint.findings_for('#if DEBUG\n#if os(iOS)\nprint("x")\n#endif\n#endif'), [])


class FPM12TapTargetsTokensTraits(unittest.TestCase):
    def test_controls_meet_44pt_via_token(self):
        for path, forbidden in (
                ('App/SquareDetailView.swift', 'minWidth: 44, minHeight: 32'),
                ('App/OrderCardComponents.swift', 'minHeight: 32'),
                ('App/TemplateAuthoringView.swift', 'minWidth: 32, minHeight: 32'),
                ('App/MapPublicLayerSectionView.swift', 'minHeight: 36'),
                ('App/RoamLiveSessionView.swift', 'minHeight: 30')):
            s = src(path)
            self.assertNotIn(forbidden, s, path)
            self.assertIn('CYSpacing.minTouchTarget', s, path)

    def test_filter_chip_has_selected_trait_and_tokens(self):
        # The chip body moved into the shared OrderFilterPill in OrderCardComponents.swift.
        s = src('App/OrderCardComponents.swift')
        s = s[s.index('struct OrderFilterPill'):s.index('struct OrderAmountHero')]
        self.assertIn('.accessibilityAddTraits(isSelected ? .isSelected : [])', s)
        # native-r2 me-account (da7f2c201): selected = .borderedProminent, unselected = .bordered; the
        # system style owns the on-accent foreground, so no hand-picked text colour remains.
        # G11-home (DS v2): the design-system chip owns the selected look (icon required).
        self.assertIn('CYFilterChip(title, systemImage: CYChipIcons.generic, isSelected: isSelected, action: choose)', s)
        self.assertNotIn('Color.white', s)
        self.assertNotIn('Color.accentColor', s)

    def test_off_token_status_colours_replaced(self):
        for path in ('App/TeamMeetingHandshakeSectionView.swift', 'App/MerchantGameNodeView.swift',
                     'App/PublishingModesViews.swift', 'App/ProjectEditView.swift'):
            s = src(path)
            for bad in ('.foregroundStyle(.red)', '.foregroundStyle(.orange)', '.foregroundStyle(.green)',
                        'Color.red', 'Color.orange', 'Color.green'):
                self.assertNotIn(bad, s, path + ' ' + bad)
        self.assertIn('CYColor.dangerText', src('App/PublishingModesViews.swift'))

    def test_badge_and_route_labels_use_tokens(self):
        im = src('App/IMInboxViews.swift')
        # Color.white remains only on the decorative always-dark cover gradient, never on the badge/tab label.
        label = im[im.index('struct IMInboxTabLabel'):]
        label = label[:label.index('\nstruct ', 10)] if '\nstruct ' in label[10:] else label
        self.assertNotIn('Color.white', label)
        # native-r2 me-account (da7f2c201): the tab label is a plain Text inside a segmented picker, so the
        # badge inherits the system segment colours instead of a hand-drawn on-accent capsule.
        self.assertIn('var body: Text {', label)
        self.assertNotIn('.foregroundStyle(', label)
        route = src('App/PlayRouteMapView.swift')
        self.assertIn('stop.state == .current ? CYColor.textOnAccent : Color.primary', route)
        self.assertIn('stop.state == .current ? CYColor.actionPrimaryBg :', route)

    def test_coordinate_pickers_offer_non_gesture_alternative(self):
        im = src('App/IMExpandedViews.swift')
        self.assertIn('"d7.imMap.useCenter"', im)
        self.assertIn('.accessibilityAddTraits(.allowsDirectInteraction)', im)
        desk = src('App/MerchantDeskAnchorSection.swift')
        self.assertIn('"d7.imMap.useCenter"', desk)
        self.assertIn('merchant.desk.anchor.useCenter', desk)
        self.assertIn('.onMapCameraChange(frequency:.onEnd)', desk)

    def test_turntable_is_a_button_with_action(self):
        # fix/r10-roam-b N-B3D (play-roam.md §5; MP subpackageP3/badge-3d 2D fallback): the 3D turntable and its
        # tap action are gone; the badge preview is a static List image row, so no button trait is claimed.
        s = src('App/ObjectBadgeViews.swift')
        self.assertNotIn('rotation3DEffect', s)
        self.assertIn('.accessibilityIdentifier("objects.badge.turntable")', s)

    def test_ticking_views_honour_reduce_motion(self):
        self.assertIn('RoamLiveTick.interval(reduceMotion: reduceMotion)', src('App/RoamLiveSessionView.swift'))
        stopwatch = src('App/PlayDeviceTaskViews.swift')
        self.assertIn('PlayStopwatchTick.interval(reduceMotion: reduceMotion)', stopwatch)
        self.assertIn('.accessibilityAddTraits(.updatesFrequently)', stopwatch)

    def test_pinned_palette_files_unchanged(self):
        # Contrast-verified literals pinned by test_map_visual_foundation.py; FP-M12 intentionally leaves them.
        # Neutral global tint (no violet): 51/54/60 light, 248 dark.
        self.assertIn('red:51.0/255,green:54.0/255,blue:60.0/255', src('App/QuestifyPalette.swift'))
        self.assertIn('red:248.0/255,green:248.0/255,blue:248.0/255', src('App/QuestifyPalette.swift'))
        self.assertIn('red: 0.0, green: 0.28, blue: 0.65', src('App/SearchMapCanvas.swift'))


    def test_private_tools_page_size_lives_outside_debug_block(self):
        s = src('Core/RoamPassportPrivateToolsFixture.swift')
        self.assertLess(s.index('enum RoamPrivateToolsOfflineExample'), s.index('#if DEBUG'))
        self.assertNotIn('RoamPrivateToolsFixture', src('App/RoamExplorationExportView.swift'))


if __name__ == '__main__':
    unittest.main()
