"""Static contract checks for Step 3 (ui/h-chrome-v1): per-screen domain switching, tab bar visibility, back nav split, pinned footer bars, and player sheet glass."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read_swift(rel_path: str) -> str:
    return (ROOT / rel_path).read_text(encoding="utf-8")


def strip_swift_comments(src: str) -> str:
    no_block = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
    return re.sub(r"//.*", "", no_block)


class TestGlobalChromeDomainContract(unittest.TestCase):
    def test_game_domain_uses_dark_play_stage_and_game_tokens(self):
        theme = read_swift("App/Theme/Theme.swift")
        self.assertRegex(
            theme,
            r"case [^:]*\.game[^:]*:\s*return \.dark",
            "Play runtime (.game) must resolve to dark colorScheme, not system/merchant light.",
        )

        palette = read_swift("App/DesignSystem/CYDomainPalette.swift")
        self.assertIn("private var surfaceDomain: ThemeDomain { domain == .game ? .player : domain }", palette)
        self.assertNotIn("0x0F172B", palette)
        self.assertNotIn("0x0F172A", palette)

        # N-PLAY-DARK (r10, MP pages/play/index.wxml is a normal page): the runtime shell, session fallback and
        # route map follow the system appearance under the player domain; only the focused kit stage stays .game.
        for rel in ("App/PlayExperienceView.swift", "App/PlaySessionView.swift", "App/PlayRouteMapView.swift"):
            src = read_swift(rel)
            self.assertNotRegex(src, r"cyDomainScreen\(\.game\)|cyPushedChrome\(domain: \.game\)|CYColor\.gameAccent", rel)
            self.assertNotIn(".themeDomain(.player)", src)
        self.assertIn("private var screenDomain: ThemeDomain { .player }", read_swift("App/PlayExperienceView.swift"))
        # N-ORIENT (r10, MP subpackageMember/orient-score is a normal member page): the score list is not a stage.
        orient = read_swift("App/OrientScoreView.swift")
        self.assertNotRegex(orient, r"cyDomainScreen\(\.game\)|cyPushedChrome\(domain: \.game\)")
        self.assertIn(".cyDomainScreen(.player)", orient)
        for rel in (
            "App/PlayKitTimedChallengeView.swift",
            "App/PlayKitSensorChallengeView.swift",
            "App/CityOnsiteTaskView.swift",
            "App/CityNeutralTaskView.swift",
            "App/PlayKitScreen.swift",
        ):
            src = read_swift(rel)
            self.assertRegex(
                src,
                r"cyDomainScreen\(\.game\)|cyPushedChrome\(domain: \.game\)",
                f"{rel} must bind Play Runtime to the .game domain.",
            )
            self.assertNotIn(".themeDomain(.player)", src)

    def test_merchant_and_coop_screens_use_merchant_light_domain_not_player_dark(self):
        for rel in (
            "App/MerchantHomeView.swift",
            "App/MerchantProjectsView.swift",
            "App/CooperationBrowserView.swift",
            "App/CooperationFlowWorkbench.swift",
            "App/CooperationInviteDetailView.swift",
            "App/CoopFinanceProfitView.swift",
            "App/CoopSettlementDetailView.swift",
            "App/MerchantCoopCenterView.swift",
            "App/MerchantBusinessViews.swift",
            "App/MerchantOrdersView.swift",
            "App/MerchantPayoutAccountView.swift",
            "App/MerchantCityNodeHubView.swift",
            "App/MerchantCityNodeCreateView.swift",
            "App/MerchantLedgerSettlementOverview.swift",
            "App/MerchantOnboardingView.swift",
            "App/CouponManagementView.swift",
            "App/PublicMerchantHomeView.swift",
            "App/CityNodeRedeemView.swift",
        ):
            src = read_swift(rel)
            self.assertRegex(
                src,
                r"\.(?:cyDomainScreen|themeDomain)\(\.merchant\b|\.cyPushedChrome\([^)]*domain:\s*\.merchant\b",
                f"{rel} must explicitly apply the .merchant light domain.",
            )
            self.assertNotRegex(
                src,
                r"\.themeDomain\(\.player\)",
                f"{rel} must not override merchant/coop surfaces with .player dark domain.",
            )

        # MerchantOperationsViews, MerchantEngagementViews, and MerchantContentEditor are hash-pinned by
        # submission import contracts; MerchantHomeView wraps all three pushed destinations in `.cyPushedChrome(domain: .merchant)`.
        merchant_home = read_swift("App/MerchantHomeView.swift")
        self.assertRegex(
            merchant_home,
            r"MerchantOperationsHomeView\([\s\S]*?\.cyPushedChrome\(domain: \.merchant\)",
        )
        self.assertRegex(
            merchant_home,
            r"MerchantEngagementHomeView\([\s\S]*?\.cyPushedChrome\(domain: \.merchant\)",
        )
        self.assertRegex(
            merchant_home,
            r"MerchantContentHomeView\([\s\S]*?\.cyPushedChrome\(domain: \.merchant\)",
        )

    def test_creator_studio_and_topic_editor_use_topic_editor_domain(self):
        # PublishingModesViews is hash-pinned by activity publishing wizard contracts;
        # SessionPublishingModesView wraps it with `.cyPushedChrome(domain: .topicEditor)`.
        for rel in (
            "App/ProjectEditView.swift",
            "App/SessionPublishingModesView.swift",
            "App/TemplateAuthoringView.swift",
            "App/StoryRuleEditorView.swift",
            "App/CreatorContentViews.swift",
        ):
            src = read_swift(rel)
            self.assertRegex(
                src,
                r"\.(?:cyDomainScreen|themeDomain)\(\.topicEditor\b|\.cyPushedChrome\([^)]*domain:\s*\.topicEditor\b",
                f"{rel} must explicitly apply the .topicEditor light domain.",
            )

    def test_tab_bar_uses_hidden_preference_and_miniprogram_opacity(self):
        tab_bar = read_swift("App/DesignSystem/CYDomainTabBar.swift")
        self.assertIn("Theme.MiniProgramChrome.tabUnselectedOpacity", tab_bar)
        self.assertIn("struct CYTabBarHiddenPreferenceKey", tab_bar)
        self.assertIn("func cyHideTabBar", tab_bar)

        night_bar = read_swift("App/DesignSystem/CYNightTabBar.swift")
        self.assertIn("@Environment(\\.cyTabBarHidden) private var isTabBarHidden", night_bar)
        self.assertIn("if !isTabBarHidden {", night_bar)
        # L1 P-001: the system TabView insets tab content itself; no per-tab clearance padding.
        self.assertNotIn("func cyFloatingTabBarClearance", night_bar)

        app_root = read_swift("App/QuestifyApp.swift")
        self.assertIn("CYTabBarHiddenPreferenceKey.self", app_root)
        self.assertIn("isTabBarHidden", app_root)
        self.assertNotIn(".tint(QuestifyPalette.accent)", app_root)

        home_search = read_swift("App/HomeSearchTabParityViews.swift")
        self.assertNotIn("QuestifyPalette.accent", home_search)

    def test_screen_chrome_respects_nested_domain_and_hero_vs_bare_back(self):
        screen_style = read_swift("App/DesignSystem/CYScreenStyle.swift")
        self.assertIn("effectiveDomain", screen_style)
        self.assertIn("traitCollection.userInterfaceStyle", screen_style)
        self.assertIn("struct CYBareBackButton", screen_style)
        self.assertIn("struct CYHeroBackButton", screen_style)
        self.assertIn("func cyHeroPushedChrome", screen_style)
        self.assertIn("func cyPushedChrome", screen_style)
        self.assertIn("struct CYFooterBar", screen_style)

        # Full-bleed hero pushed chrome belongs ONLY on full-bleed hero cover views. Parity r2 (PC-C-1-9 / PC-B-1-8):
        # activity and topic heroes are inset list rows, so they keep the system back (no custom bar chevron).
        for rel in ("App/ActivityDetailView.swift", "App/TopicDetailView.swift"):
            detail = read_swift(rel)
            self.assertNotIn(".cyHeroPushedChrome(", detail)
            if rel == "App/ActivityDetailView.swift":
                # G8-pages: MP activity detail shell is theme-merchant for merchant viewers, theme-dark otherwise.
                self.assertIn(".cyPushedChrome(domain: viewerDomain)", detail)
                self.assertIn("isMerchantViewer ? .merchant : .player", detail)
            else:
                self.assertIn(".cyPushedChrome(domain: .player)", detail)
        # CLB-detail-32 (owner native-iOS rule 11-24): the club page keeps the system bar and system back.
        club = read_swift("App/ClubDetailView.swift")
        self.assertNotIn(".cyHeroChrome(", club)
        self.assertNotIn("CYHeroBackButton()", club)
        self.assertIn(".cyPushedChrome(domain: viewerDomain)", club)

        # Standard L2+ non-hero pushed detail views must not wrap back chevrons in glass hero pills.
        for rel in ("App/OfficialEventDetailView.swift", "App/DiscoveryTemplateDetailView.swift", "App/ProfileEditView.swift"):
            src = read_swift(rel)
            self.assertIn("cyPushedChrome", src)
            self.assertNotIn("cyHeroPushedChrome", src)

    def test_pinned_footer_bars_use_cy_footer_bar(self):
        for rel in (
            "App/ActivityDetailView.swift",
            "App/RegistrationSheetView.swift",
            "App/MerchantCityNodeCreateView.swift",
            "App/SquareDetailView.swift",
            "App/QuestifyMotionComponents.swift",
        ):
            self.assertIn("CYFooterBar", read_swift(rel), f"{rel} must use CYFooterBar for its pinned footer action bar.")
        # R10-PC-B-N6: the topic bottom bar is the system `.bar` material inside the host's bottom safe-area inset.
        topic_bar = read_swift("App/TopicXcxSections.swift")
        self.assertNotIn("CYFooterBar {", topic_bar)
        self.assertIn(".background(.bar)", topic_bar)
        # native r2 (8bd25cb04 / 28976a8a0 / da7f2c201): one pinned primary CTA is a system bottom bar —
        # a bottom safe-area inset on the .bar material holding a .borderedProminent button (same id, same gate).
        for rel, ident in (
            ("App/OrderLifecycleView.swift", '"orderLifecycle.review." + action.rawValue'),
            ("App/InvoiceLaunchApplyView.swift", '"invoice.submit"'),
            ("App/ProfileEditView.swift", '"profile.edit.review"'),
        ):
            src = read_swift(rel)
            self.assertNotIn("CYFooterBar", src)
            self.assertIn(".safeAreaInset(edge: .bottom, spacing: 0)", src, rel)
            bar = src[src.index(".safeAreaInset(edge: .bottom, spacing: 0)"):] if rel != "App/OrderLifecycleView.swift" \
                else src[src.index("private var pinnedPrimary"):]
            # G11 (DESIGN-SYSTEM.md §6.1 / §6.3): once its screen lane has migrated it, the pinned primary is the
            # design-system primary and floats with no bar behind it; until then it is the system bar + button.
            migrated = ".buttonStyle(.cy(.primary))" in bar
            if migrated:
                self.assertNotIn(".background(.bar)", bar, rel)
            else:
                self.assertIn(".background(.bar)", src, rel)
                self.assertIn(".buttonStyle(.borderedProminent)", bar, rel)
            self.assertIn(".disabled(", bar, rel)
            self.assertIn(f".accessibilityIdentifier({ident})", bar, rel)
        # native r2 (59d575d2c N-07, 8c9408404 NAT-6): single form saves are the toolbar confirmation action.
        for rel, ident in (
            ("App/ParticipantFormView.swift", "participant.form.save"),
            ("App/InvoiceLaunchTitleEditor.swift", "invoice.title.save"),
        ):
            src = read_swift(rel)
            self.assertNotIn("CYFooterBar", src)
            item = src[src.index("ToolbarItem(placement: .confirmationAction)"):]
            self.assertIn(f'.accessibilityIdentifier("{ident}")', item, rel)
        # native r2: the project editor's pinned action bar is now the system bottom toolbar (same actions/ids).
        # G11-editor (DESIGN-SYSTEM §6.3): it is the design-system floating pinned primary (same actions/ids).
        editor = read_swift("App/ProjectEditView.swift")
        bar = editor[editor.index(".cyPinnedPrimary {"):]
        for ident in ("projectEdit.saveCloudDraft", "projectEdit.submitServerDraft", "projectEdit.review"):
            self.assertIn(f'.accessibilityIdentifier("{ident}")', bar)
        # r10 C-F4: MP fabu/index.js (saveDraft=1) bar is 保存草稿 + 下一步; 存到本机 moved into the ⋯ menu.
        self.assertNotIn('.accessibilityIdentifier("projectEdit.saveLocal")', bar)
        menu = editor[editor.index('.accessibilityIdentifier("projectEdit.saveLocal")'):]
        self.assertIn('.accessibilityIdentifier("projectEdit.more")', menu[:menu.index(".cyPinnedPrimary {")])

    def test_sheets_use_player_sheet_glass_and_no_cynight_chrome(self):
        # Native restyle (native-ios-r1 §3.4): sheets use the system corners and background in the role
        # appearance. cyPlayerSheetGlass() stays as the player-appearance sheet modifier at every call site below.
        role_theme = strip_swift_comments(read_swift("App/Theme/RoleTheme.swift"))
        self.assertIn("func cyPlayerSheetGlass()", role_theme)
        self.assertIn(".themeDomain(.player)", role_theme)
        self.assertNotIn("presentationCornerRadius", role_theme)

        confirm_sheet = read_swift("App/DesignSystem/CYConfirmSheet.swift")
        self.assertIn("CYColor.sheetGlass", confirm_sheet)
        self.assertNotIn("presentationCornerRadius", strip_swift_comments(confirm_sheet))
        self.assertNotIn("CYNight", strip_swift_comments(confirm_sheet))

        for rel in (
            "App/DesignSystem/CYAnchoredMenu.swift",
            "App/DesignSystem/CYSquareShareSheet.swift",
            "App/DesignSystem/CYSquareActivityPicker.swift",
            "App/DesignSystem/CYSquarePostDraftsSheet.swift",
            "App/DesignSystem/CYMapChrome.swift",
            "App/MemberReportProgressDetailView.swift",
        ):
            self.assertNotIn(
                "CYNight.",
                strip_swift_comments(read_swift(rel)),
                f"{rel} must not use CYNight colors on chrome or sheets.",
            )

        for rel in (
            "App/QuestifyApp.swift",
            "App/TopicDetailView.swift",
            "App/CatalogShareCardView.swift",
            # ContextualReviewComposer dropped: mp-home r3 continue 89 removed its nested preview sheet (MP posts from the form).
            "App/JourneyLandingViews.swift",
            "App/PlayStoreDayMerchantView.swift",
        ):
            self.assertIn("cyPlayerSheetGlass", read_swift(rel), f"{rel} must apply cyPlayerSheetGlass() on sheets.")

        # restyle/r4-me-account (native iOS r1, spec §3.4): R4 sheets use the system sheet (no custom corner or
        # glass background) but stay in the player role's appearance.
        for rel in (
            "App/AccountView.swift",
            "App/TicketPassSheet.swift",
            "App/SettingsView.swift",
            "App/BundleDetailView.swift",
        ):
            src = strip_swift_comments(read_swift(rel))
            self.assertIn(".themeDomain(.player)", src, f"{rel} sheets must stay in the player role.")
            self.assertNotIn("presentationCornerRadius", src, f"{rel} must use the system sheet corners.")

        # Native restyle R1 (owner-approved, spec native-ios-r1 §2.2/§3.4): the player glass is retired on R1 sheets.
        # They keep the player domain tokens and use the one system sheet chrome (detents + drag indicator).
        for rel in ("App/ActivityDetailView.swift", "App/RegistrationSheetView.swift"):
            src = strip_swift_comments(read_swift(rel))
            self.assertNotIn("cyPlayerSheetGlass", src, f"{rel} uses the system sheet chrome.")
            self.assertIn(".themeDomain(.player)", src, f"{rel} keeps player tokens on its sheets.")
            self.assertIn(".cySheet(", src, f"{rel} uses cySheet detents and drag indicator.")


if __name__ == "__main__":
    unittest.main()
