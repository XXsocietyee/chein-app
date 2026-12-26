"""Column D (native behaviour) of the ui-1 pages, half B (batch 28, 12-24).

One source guard per kind of repair on the pages of L05Journey, L15Account, L16Growth and the L20Play kits.
Nothing here needs a view or a compiler.
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI" / "Sources"
L15 = SOURCES / "L15Account"
L05 = SOURCES / "L05Journey"
L16 = SOURCES / "L16Growth"
L20 = SOURCES / "L20Play"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


class ProfileShareCarriesTheProfile(unittest.TestCase):
    """The 分享 in the head of another player's page shares that player's public link, or is not drawn live."""

    def test_live_share_uses_the_profile_link(self) -> None:
        text = read(L15 / "UserProfileScreen.swift")
        self.assertIn("if let id = liveMemberID, let url = memberData?.shareURL(id: id) {", text)

    def test_general_app_share_only_on_sample_pages(self) -> None:
        text = read(L15 / "UserProfileScreen.swift")
        nav = text[text.index("@ViewBuilder private var navButtons"):text.index("private var shareTitle")]
        self.assertIn("} else if CheinData.samplesAllowed {", nav)
        self.assertNotIn("} else {\n                AccountIconButton(systemImage: \"square.and.arrow.up\"", nav)

    def test_profile_link_parses_back(self) -> None:
        text = read(ROOT / "Core" / "PublicContentShareLink.swift")
        self.assertIn('reviewedPage("pages/userinfo/userinfo", items: [URLQueryItem(name: "userId"', text)


class HiddenBarKeepsTheSwipeBack(unittest.TestCase):
    """Check 1: a pushed page that hides the bar gets the kit's edge swipe back."""

    def test_crop(self) -> None:
        text = read(L15 / "CropScreen.swift")
        self.assertIn(".accountBarHidden()\n                    // The bar is hidden", text)
        self.assertIn('.cheinSystemSwipeBack(phase != "submitting")', text)


class DragsLeaveTheLeadingEdge(unittest.TestCase):
    """Check 1: a drag on the page does not start at the leading edge, where the system swipe back lives."""

    def test_journey_report_ruler(self) -> None:
        text = read(L05 / "JourneyReportScrubber.swift")
        self.assertIn("locked = value.startLocation.x < CheinSpace.sectionTop ? .vertical", text)

    def test_badge_3d_stage(self) -> None:
        text = read(L05 / "AlbumBadges.swift")
        target = text[text.index("@ViewBuilder private var target: some View"):]
        target = target[:target.index("private var face")]
        self.assertIn(".contentShape(Rectangle())\n            // The turn starts away from the screen edges", target)
        self.assertIn(".padding(.horizontal, CheinSpace.sectionTop)", target)

    def test_l16_badge_3d_coin(self) -> None:
        text = read(L16 / "BadgesPage.swift")
        self.assertIn(""".gesture(rotate, including: phase == "loading" ? GestureMask.subviews : GestureMask.all)
        // The turn starts away from the screen edges, so the edge swipe back stays the system's.
        .padding(.horizontal, CheinSpace.sectionTop)""", text)


class SheetCloseIsLeading(unittest.TestCase):
    """Check 1: the sheets of L16 have their Close leading, where the kit's sheet bar puts it."""

    def _header(self, text: str, start: str) -> str:
        body = text[text.index(start):]
        return body[:body.index(".padding(.top, CheinSpace.side)")]

    def test_l16_sheet(self) -> None:
        header = self._header(read(L16 / "L16Chrome.swift"), "HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {\n                // UI-STANDARD")
        self.assertLess(header.index('systemName: "xmark"'), header.index("Text(title.text(lang))"))
        self.assertEqual(header.count('systemName: "xmark"'), 1)

    def test_l16_headed_sheet_keeps_the_approved_plain_title(self) -> None:
        # The approved 账号信誉 sheet is a plain title closed by the grabber (review on #1084, as #1070 for clubs).
        text = read(L16 / "ReportPages.swift")
        sheet = text[text.index("struct L16HeadedSheet"):text.index("private struct L16Settle")]
        self.assertNotIn('systemName: "xmark"', sheet)
        self.assertNotIn("native-ok", sheet)


class SheetsFollowTheirContent(unittest.TestCase):
    """Check 2: short sheets hug their content through the kit and have their close in the kit's place."""

    def test_l05_share_sheet_uses_the_kit_body(self) -> None:
        text = read(L05 / "Chrome.swift")
        body = text[text.index("struct L05ShareSheet: View"):text.index("struct L05Cover: Identifiable")]
        self.assertIn(".cheinSheetBody()", body)

    def test_object_rename_sheet_hugs_its_field(self) -> None:
        text = read(L05 / "AlbumObjects.swift")
        self.assertIn("CheinSheetHost(kind: .medium, onClose: { sheet = .card(id) }) {\n                        L05SheetNav(title: nil", text)
        rename = text[text.index("struct RenameSheet: View"):]
        self.assertIn(".cheinSheetBody()", rename)
        self.assertIn(".interactiveDismissDisabled(saving)", rename)

    def test_badge_detail_is_a_short_sheet(self) -> None:
        badges = read(L16 / "BadgesPage.swift")
        self.assertIn('L16Sheet(title: CheinCopy(zh: "", en: ""), fits: true) {', badges)
        self.assertIn(".l16Sheet(item: $selected) { badge in", badges)
        growth = read(L16 / "GrowthPages.swift")
        self.assertNotIn("sheetIsFull", growth)

    def test_bounty_appeal_holds_while_sending(self) -> None:
        self.assertIn(".interactiveDismissDisabled(appealBusy)", read(L16 / "VideoBountyPage.swift"))

    def test_badge_3d_share_has_the_bar_close(self) -> None:
        text = read(L05 / "AlbumBadges.swift")
        self.assertIn('L05DragSheet(full: false, title: CheinCopy(zh: "分享", en: "Share"), onDismiss: { share = false })', text)
        self.assertNotIn('L05SheetHost(full: false, token: "share"', text)


class KeyboardCloses(unittest.TestCase):
    """Check 6: the return key does the right thing, and a scroll closes a keyboard that has no return key."""

    def test_address_edit_name_moves_to_phone(self) -> None:
        text = read(L15 / "AddressScreens.swift")
        self.assertIn("@FocusState private var phoneFocus: Bool", text)
        self.assertIn("if boundPhone { nameFocus = false } else { phoneFocus = true }", text)
        self.assertIn("keyboard: .phone,\n            focus: $phoneFocus,", text)

    def test_settings_appeal_sheet(self) -> None:
        text = read(L15 / "SettingsScreen.swift")
        self.assertIn(""".scrollDismissesKeyboard(.interactively)
        .cheinSheetBar(hub.text(C("帖文处置与申诉", "Post actions & appeals")), close: dismiss)""", text)

    def test_deregister_code_field(self) -> None:
        text = read(L15 / "DeregisterScreen.swift")
        self.assertIn("a scroll closes the keyboard.\n            .scrollDismissesKeyboard(.interactively)", text)

    def test_object_card_rename_saves_on_return(self) -> None:
        text = read(L05 / "AlbumObjects.swift")
        self.assertIn(".submitLabel(.done)\n                    .onSubmit { save() }", text)

    def test_l16_forms_close_the_keyboard_on_scroll(self) -> None:
        for name in ("VideoBountyPage.swift", "ReportPages.swift", "ComplaintPage.swift"):
            with self.subTest(name):
                self.assertIn(".scrollDismissesKeyboard(.interactively)", read(L16 / name))

    def test_bounty_link_field_content_type(self) -> None:
        self.assertIn(".textContentType(field == .url ? .URL : nil)", read(L16 / "VideoBountyPage.swift"))


class VoiceOverNamesAndDecoration(unittest.TestCase):
    """Check 4: cards say what they show, decoration is hidden, state is not only a colour."""

    def test_l05_cell_chevron_hidden(self) -> None:
        text = read(L05 / "Chrome.swift")
        self.assertIn(""".foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)""", text)

    def test_xmas_city_card_says_lit_count(self) -> None:
        text = read(L05 / "JourneyXmas.swift")
        self.assertIn(".accessibilityLabel(Text(cityLabel(city, index: index)))", text)
        self.assertIn('"\\(base)，已点亮 \\(lit)"', text)

    def test_xmas_route_row_says_its_facts(self) -> None:
        text = read(L05 / "JourneyXmas.swift")
        self.assertIn("[head, L05Format.routeLine(item, lang), item.fit.text(lang)]", text)

    def test_profile_button_icon_hidden(self) -> None:
        self.assertIn("// The text beside it names the button.\n                        .accessibilityHidden(true)", read(L15 / "UserProfileScreen.swift"))

    def test_follow_search_magnifier_hidden(self) -> None:
        self.assertIn(""".foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(""", read(L15 / "FollowListScreen.swift"))

    def test_address_picked_row_is_selected(self) -> None:
        self.assertIn(".accessibilityAddTraits(picked == person.id ? .isSelected : [])", read(L15 / "AddressScreens.swift"))

    def test_l16_loading_is_spoken_in_both_languages(self) -> None:
        for path in sorted(L16.glob("*.swift")):
            with self.subTest(path.name):
                text = read(path)
                self.assertNotIn('Text("Loading")', text)
                self.assertNotIn('? "Loading" : ""', text)
        chrome = read(L16 / "L16Chrome.swift")
        self.assertIn('let text = CheinCopy(zh: "正在加载", en: "Loading").text(lang)', chrome)

    def test_l16_decoration_hidden(self) -> None:
        self.assertIn(""".foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)""", read(L16 / "AppealPage.swift"))
        self.assertIn(""".foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Text((liveFailure""", read(L16 / "ComplaintPage.swift"))

    def test_quiz_option_state_in_words(self) -> None:
        text = read(L20 / "FidAKit.swift")
        self.assertNotIn('mark == .correct ? "✓"', text)
        self.assertIn('CheinCopy(zh: "正确", en: "Correct").text(optionLang)', text)
        self.assertIn('CheinCopy(zh: "错误", en: "Wrong").text(optionLang)', text)

    def test_badge_wall_chevron_hidden(self) -> None:
        text = read(L05 / "AlbumBadges.swift")
        button = text.split("查看 3D 徽章\", en:", 1)[1].split("primaryFill", 1)[0]
        lines = [line.strip() for line in button.splitlines()]
        chevron = lines.index('Image(systemName: "chevron.right")')
        self.assertEqual(lines[chevron + 2], ".accessibilityHidden(true)")


class RowsStackAtLargestText(unittest.TestCase):
    """Check 3: a title and its value stack at the accessibility sizes instead of squeezing side by side."""

    STACK = "typeSize.isAccessibilitySize"

    def _assert_stacks(self, text: str, start: str, end: str) -> None:
        part = text[text.index(start):text.index(end, text.index(start))]
        self.assertIn("@Environment(\\.dynamicTypeSize) private var typeSize", part)
        self.assertIn(self.STACK, part)
        self.assertIn("AnyLayout(VStackLayout(", part)

    def test_journey_report_row(self) -> None:
        self._assert_stacks(read(L05 / "JourneyReportScrubber.swift"), "struct JourneyReportRow: View", "struct JourneyReportNodeRow")

    def test_xmas_city_dots_grow_with_text(self) -> None:
        text = read(L05 / "JourneyXmas.swift")
        self.assertIn("@ScaledMetric(relativeTo: .footnote) private var letterSide: CGFloat = CheinRadius.l", text)
        self.assertIn("@ScaledMetric(relativeTo: .caption) private var stopSide: CGFloat = CheinSpace.titleToContent", text)
        self.assertNotIn(".frame(width: CheinRadius.l, height: CheinRadius.l)", text)
        self.assertNotIn(".frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)", text)

    def test_badge_sheet_earned_row(self) -> None:
        self._assert_stacks(read(L05 / "AlbumBadges.swift"), "struct BadgeSheet: View", "如何点亮")

    def test_object_detail_rows(self) -> None:
        self._assert_stacks(read(L05 / "AlbumObjects.swift"), "struct ObjectDetailSheet: View", "struct RenameSheet: View")

    def test_object_empty_state_has_no_fixed_height(self) -> None:
        text = read(L05 / "AlbumObjects.swift")
        self.assertIn(".frame(minHeight: L05AlbPile.height)", text)
        self.assertNotIn(".frame(height: L05AlbPile.height)", text)

    def test_stamp_camera_scrolls_when_it_outgrows_the_screen(self) -> None:
        text = read(L05 / "AlbumStamps.swift")
        page = text[text.index("struct StampCameraPage: View"):]
        body = page[page.index("var body: some View"):page.index(".l05PopAsk($ask)")]
        self.assertIn("ScrollView {", body)
        self.assertIn(".scrollBounceBehavior(.basedOnSize)", body)

    def test_account_state_button_wraps_at_largest_text(self) -> None:
        text = read(L15 / "AccountSupport.swift")
        button = text[text.index("struct AccountStateButton: View"):]
        button = button[:button.index(".buttonStyle(AccountPressStyle())")]
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", button)
        self.assertNotIn(".lineLimit(1)", button)

    def test_deregister_code_row(self) -> None:
        self._assert_stacks(read(L15 / "DeregisterScreen.swift"), "struct DeregisterScreen: View", "extension DeregisterScreen")

    def test_landing_duo_is_clamped_as_decoration(self) -> None:
        text = read(L05 / "JourneyLandingLive.swift")
        duo = text[text.index("L05InvLinkDots()"):][:600]
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", duo)
        self.assertIn(".accessibilityElement(children: .ignore)", duo)

    def test_seals_are_clamped_only_where_decorative(self) -> None:
        address = read(L15 / "AddressScreens.swift")
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)\n                        .foregroundStyle(CheinPaper.onSeal)", address)
        marketing = read(L15 / "MarketingScreen.swift")
        mark = marketing[marketing.index("Text(merchant.mark)"):marketing.index("Text(hub.text(merchant.name))")]
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xLarge)", mark)
        self.assertIn(".accessibilityHidden(true)", mark)

    def test_report_bar_stacks(self) -> None:
        text = read(L16 / "ReportPages.swift")
        self.assertIn("@Environment(\\.dynamicTypeSize) private var typeSize", text[text.index("struct ReportPage: View"):])
        # The approved form has one button; its 举报原因 row is the title and value that stack.
        bar = text[text.index("private var bar: some View"):]
        self.assertNotIn("HStackLayout", bar[:bar.index("// MARK: - report-list")])
        cell = text[text.index("private func reasonCell("):]
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))", cell[:900])

    def test_bounty_submission_row_stacks(self) -> None:
        text = read(L16 / "VideoBountyPage.swift")
        row = text[text.index("private func submissionRow"):][:400]
        self.assertIn("typeSize.isAccessibilitySize", row)

    def test_poi_photo_buttons_stack(self) -> None:
        self._assert_stacks(read(L20 / "L20PoiLive.swift"), "struct L20PoiLivePhoto: View", ".padding(.top, CheinSpace.cardGap / 4)")

    def test_growth_and_complaint_limits_only_lift_at_largest_text(self) -> None:
        # The approved HTML keeps one line (`.r5-is`, `.g5-pod b`, `.g5-medal span`); only AX sizes lift it.
        growth = read(L16 / "GrowthPages.swift")
        self.assertEqual(growth.count(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)"), 4)
        complaint = read(L16 / "ComplaintPage.swift")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)\n                    .truncationMode(.middle)", complaint)
        self.assertIn("lines: 1)", complaint)
        kit = read(L16 / "L16G6Kit.swift")
        self.assertIn("var lines: Int = 2", kit)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : lines)", kit)

    def test_l05_cell(self) -> None:
        self._assert_stacks(read(L05 / "Chrome.swift"), "struct L05Cell: View", "if let action {")


class ServerListsRefresh(unittest.TestCase):
    """Check 7: a page whose list or numbers come from the server has pull to refresh, and a failed read keeps
    what is shown and says 加载失败 once."""

    SAYS_FAILED = 'C("刷新失败，请重试", "Couldn\'t refresh. Try again")'

    def test_l15_pages_refresh(self) -> None:
        for name in ("UserProfileScreen.swift", "FollowListScreen.swift", "AddressScreens.swift", "ConsentRecordScreen.swift",
                     "SignedInDevicesScreen.swift", "SupportRequestsScreen.swift"):
            with self.subTest(name):
                self.assertIn(".refreshable {", read(L15 / name))

    def test_l05_pages_refresh(self) -> None:
        for name in ("JourneyReport.swift", "JourneyPromo.swift", "JourneyXmas.swift", "AlbumBadges.swift",
                     "AlbumStamps.swift", "AlbumObjects.swift"):
            with self.subTest(name):
                self.assertIn(".refreshable {", read(L05 / name))

    def test_l05_failed_refresh_keeps_what_is_shown(self) -> None:
        self.assertIn("if liveCities == nil { unavailable = true } else {", read(L05 / "JourneyXmas.swift"))
        for name, kept in (("AlbumBadges.swift", "live != nil"), ("AlbumStamps.swift", "liveStamps != nil"),
                           ("AlbumObjects.swift", "liveObjects != nil")):
            with self.subTest(name):
                text = read(L05 / name)
                self.assertIn(f"if refreshing, {kept}, failed == \"error\" {{", text)
                self.assertIn('if !refreshing { state = "loading" }', text)
        promo = read(L05 / "JourneyPromo.swift")
        refresh = promo[promo.index("private func refresh() async"):promo.index("private func load() async")]
        self.assertNotIn('state = "loading"', refresh)
        self.assertIn('CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")', refresh)
        self.assertIn('if failed == "error" {', refresh)

    def test_l16_pages_refresh(self) -> None:
        expected = {"BadgesPage.swift": 1, "GrowthPages.swift": 2, "VideoBountyPage.swift": 1, "AppealPage.swift": 1,
                    "InvitePage.swift": 1, "ReportPages.swift": 2}
        for name, count in expected.items():
            with self.subTest(name):
                text = read(L16 / name)
                self.assertEqual(text.count(".refreshable {"), count)
                self.assertEqual(text.count("loadLive(refreshing: true)"), count)
                self.assertGreaterEqual(text.count("bus.say(L16Network.refreshFailed, lang: lang)"), count)
                self.assertGreaterEqual(text.count("L16Network.keepsPage(message)"), count)
        chrome = read(L16 / "L16Chrome.swift")
        self.assertIn('static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")', chrome)
        # A refusal changes the page as the first read does; only a connection or server failure keeps it.
        self.assertIn('!["signed-out", "no-permission", "not-open"].contains(message)', chrome)

    def test_l16_refresh_is_not_on_sheets(self) -> None:
        # The refresh sits on the page, before the sheet hosts, so a sheet never inherits it.
        for name in ("BadgesPage.swift", "GrowthPages.swift", "VideoBountyPage.swift"):
            with self.subTest(name):
                text = read(L16 / name)
                first = text.index("loadLive(refreshing: true)")
                self.assertLess(first, text.index(".l16Sheet(", first - 2000 if first > 2000 else 0))

    def test_l15_failed_refresh_keeps_the_rows(self) -> None:
        for name in ("UserProfileScreen.swift", "FollowListScreen.swift", "AddressScreens.swift", "ConsentRecordScreen.swift"):
            with self.subTest(name):
                self.assertIn(self.SAYS_FAILED, read(L15 / name))
        profile = read(L15 / "UserProfileScreen.swift")
        self.assertIn("if livePosts == nil { livePostsFailed = true }", profile)
        self.assertNotIn("livePosts = nil\n            livePostsFailed = true", profile)
        self.assertIn('} else if memberPosts != nil, message != "signed-out" {', profile)


class FreedRowsAfterTheirBranches(unittest.TestCase):
    """Rows that waited for #1057 / #1071 (L16G6Kit, XmasKit, PrivacyScreen)."""

    def test_g6_tabs_wrap_at_largest_text(self) -> None:
        text = read(L16 / "L16G6Kit.swift")
        tabs = text[text.index("struct L16PillTabs: View"):]
        tabs = tabs[:tabs.index("\n}\n")]
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", tabs)
        self.assertNotIn(".lineLimit(1)\n", tabs)

    def test_g6_stat_grid_stacks(self) -> None:
        text = read(L16 / "L16G6Kit.swift")
        grid = text[text.index("struct L16StatGrid: View"):text.index("private func cell(_ stat: L16Stat)")]
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))", grid)

    def test_g6_status_line_capped_only_at_usual_sizes(self) -> None:
        text = read(L16 / "L16G6Kit.swift")
        self.assertNotIn(".lineLimit(2)\n                .fixedSize(horizontal: false, vertical: true)", text)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : lines)", text)

    def test_g6_header_symbols_hidden(self) -> None:
        text = read(L16 / "L16G6Kit.swift")
        self.assertEqual(text.count("Image(systemName: linkSymbol).font(.chein(.caption, weight: .semibold)).accessibilityHidden(true)"), 2)

    def test_xmas_route_chosen_is_selected(self) -> None:
        self.assertEqual(read(L05 / "XmasKit.swift").count(".accessibilityAddTraits(selected == index ? .isSelected : [])"), 2)

    def test_privacy_symbols_hidden(self) -> None:
        text = read(L15 / "PrivacyScreen.swift")
        self.assertIn("""Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)""", text)
        self.assertIn("// The row text names the type", text)


class AgeGateIsClosedWithoutItsStore(unittest.TestCase):
    """age-gate: without the live birthday store and outside samples, 确认 would show a result that was never saved."""

    def test_age_gate_shows_unavailable(self) -> None:
        text = read(L15 / "MinorScreens.swift")
        gate = text[text.index("struct AgeGateScreen: View"):text.index("struct MinorHelpButton: View")]
        self.assertIn('private var source: CheinSource<L15MinorData> { L15MinorSource.source("age-gate") }', gate)
        body = gate[gate.index("    var body: some View {"):gate.index("private var formPage: some View")]
        self.assertIn("if closed {", body)
        self.assertIn('CheinUnavailable(actionTitle: C("返回", "Back")) { hub.back() }', body)


if __name__ == "__main__":
    unittest.main()
