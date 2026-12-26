"""Kit 29 (12-24, U10 lane): menus open at their control, share with a single choice, one letter palette,
`CheinPaperStamp(shadow:)`, the kit's sheet root in our lanes. Source guards: each fails when its fault comes back."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
S = ROOT / "CheinUI/Sources"


def read(rel):
    return (S / rel).read_text(encoding="utf-8")


class MenuOpensAtItsControl(unittest.TestCase):
    def test_the_kit_has_the_source_modifier_and_the_host_takes_it(self):
        host = read("CheinDesign/CheinPopupHost.swift")
        self.assertIn("public func cheinMenuSource() -> some View", host)
        self.assertIn(".simultaneousGesture(TapGesture().onEnded { CheinMenuSource.mark(box) })", host)
        self.assertIn("let tapped = kind == .actionSheet && !bottomEdge ? CheinMenuSource.take() : nil", host)
        # The control's frame is converted in window coordinates, so a control in a sheet works too.
        self.assertIn("rect = control.convert(control.bounds, to: self).integral", host)
        # A menu opened by a menu item opens at the same control.
        self.assertIn("if let source { CheinMenuSource.mark(source) }", host)

    def test_our_lanes_mark_their_menu_controls(self):
        expected = {
            "L01Frame": 9, "L03RoamLive": 8, "L15Account": 11, "L16Growth": 1, "L20Play": 1,
        }
        for lane, least in expected.items():
            count = sum(p.read_text(encoding="utf-8").count(".cheinMenuSource()") for p in (S / lane).glob("*.swift"))
            with self.subTest(lane=lane):
                self.assertGreaterEqual(count, least)

    def test_the_frame_menu_is_the_kit_host(self):
        shell = read("L01Frame/Shell.swift")
        popups = shell[shell.index("struct L01Popups: ViewModifier"):]
        popups = popups[:popups.index("\n}\n")]
        self.assertIn("CheinActionsHost(", popups)
        self.assertNotIn(".cheinActions(", popups)

    def test_journey_landing_directions_hang_on_the_meet_cell(self):
        page = read("L05Journey/JourneyLanding.swift")
        self.assertNotIn("placement: .bottomEdge", page)
        self.assertRegex(page, r'L05Cell\(title: CheinCopy\(zh: "集合".*\n\s*directions = true\n\s*\}\n\s*\.overlay \{ directionsMenu \}')


class ShareWithOneChoice(unittest.TestCase):
    def test_the_kit_shares_at_once(self):
        targets = read("CheinDesign/CheinShareTargets.swift")
        self.assertIn("public struct CheinShareNow<Label: View>: View", targets)
        self.assertIn("public static func share(_ title: String, kind: Kind = .primary, shareTitle: String",
                      read("CheinDesign/CheinComponents.swift"))

    def test_live_share_buttons_of_our_lanes_go_straight_to_the_system_sheet(self):
        places = {
            "L01Frame/L01PostFeed.swift": 3,
            "L15Account/UserProfileScreen.swift": 1,
            "L16Growth/L16Chrome.swift": 2,
        }
        for rel, least in places.items():
            source = read(rel)
            with self.subTest(file=rel):
                self.assertGreaterEqual(source.count("CheinShareNow(") + source.count("CheinButton.share("), least)
        self.assertNotIn("sharing = true", read("L01Frame/L01PostFeed.swift"))

    def test_a_share_carries_the_thing_on_the_page(self):
        # ui-1 review of 56e9fd313: the brand name and the app link alone are no share. Without the page's own link
        # these pages draw no 分享 in Release; the preview keeps its prototype sheet.
        for rel in ("L03RoamLive/POIDetailView.swift", "L03RoamLive/OfficialViews.swift", "L04Passport/L04Chrome.swift",
                    "L04Passport/RecordPage.swift"):
            source = read(rel)
            with self.subTest(file=rel):
                self.assertNotIn("CheinShareNow(", source)
                self.assertNotIn("CheinButton.share(", source)
        self.assertIn('if sheet == nil && CheinData.samplesAllowed && !["loading"', read("L03RoamLive/POIDetailView.swift"))
        self.assertIn("if isDetail && L03Wire.data == nil && CheinData.samplesAllowed {", read("L03RoamLive/OfficialViews.swift"))
        self.assertIn("if onShare != nil || CheinData.samplesAllowed {", read("L04Passport/L04Chrome.swift"))

    def test_badge_shares_carry_the_badge(self):
        chrome = read("L16Growth/L16Chrome.swift")
        self.assertIn("@MainActor enum L16ShareNow {", chrome)
        self.assertIn("static func text(_ subject: String, _ lang: CheinLang) -> String { subject + \" · \" + text(lang) }", chrome)
        self.assertEqual(chrome.count("if let subject, !subject.text(lang).isEmpty {"), 2)
        badges = read("L16Growth/BadgesPage.swift")
        self.assertIn('subject: badge.name)', badges)
        self.assertIn('L16ShareIconButton(subject: ["signed-out", "empty", "error", "loading"].contains(phase) ? nil : L16ShareNow.lit(lit))', badges)
        self.assertIn('guard phase != "loading", phase != "missing-param" else { return nil }', badges)
        self.assertEqual(badges.count("subject: shareSubject"), 2)

    def test_copy_link_says_only_the_host(self):
        targets = read("CheinDesign/CheinShareTargets.swift")
        self.assertNotIn(".accessibilityValue(Text(verbatim: link))", targets)
        self.assertIn(".accessibilityValue(Text(verbatim: Self.spokenHost(link)))", targets)
        self.assertIn('URL(string: link)?.host ?? ""', targets)


class StampAndSheets(unittest.TestCase):
    def test_paper_stamp_can_drop_its_shadow(self):
        paper = read("CheinDesign/CheinPaper.swift")
        self.assertIn("shadow: Bool = true,", paper)
        self.assertIn(".shadow(color: .black.opacity(shadow ? 0.28 : 0), radius: shadow ? 9 : 0, y: shadow ? 8 : 0)", paper)

    def test_sheets_of_our_lanes_use_the_kit_root(self):
        for rel in ("L01Frame/L01RoamMapSheets.swift", "L01Frame/L01RoamMapParts.swift", "L01Frame/L01RoamIntroSheets.swift",
                    "L15Account/MinorKit.swift", "L05Journey/AlbumBadges.swift", "L20Play/Reveal.swift",
                    "L03RoamLive/L03TeamInvite.swift"):
            source = read(rel)
            with self.subTest(file=rel):
                self.assertNotRegex(source, r"\bNavigationStack\s*\{")
                self.assertIn("CheinSheetRoot {", source)

    def test_frame_sheets_close_on_the_leading_side(self):
        shell = read("L01Frame/Shell.swift")
        self.assertNotIn("if sheetKind(sheet) == .tall { Spacer() }", shell)


class EmptyDrawing(unittest.TestCase):
    """ui-1 point 7: the HTML's empty drawing (`xcxArt`, `ui.artEmpty`) as vectors from CheinAssets."""

    ASSETS = S / "CheinAssets/assets/empty"

    def test_the_two_drawings_are_bundled_as_the_prototype_has_them(self):
        for name in ("empty_state_bg.svg", "empty_state_figure.svg"):
            path = self.ASSETS / name
            with self.subTest(file=name):
                self.assertTrue(path.exists())
                self.assertLess(path.stat().st_size, 48_000)
        self.assertFalse((self.ASSETS / "empty_state_figure.png").exists())

    def test_the_reader_understands_every_command_the_drawings_use(self):
        # CheinVectorFile.path reads M L H V C Z (absolute and relative); anything else would cut a shape short.
        for name in ("empty_state_bg.svg", "empty_state_figure.svg"):
            text = (self.ASSETS / name).read_text(encoding="utf-8")
            self.assertRegex(text, r' viewBox="0 0 [0-9.]+ [0-9.]+"')
            paths = re.findall(r"<path\b[^>]*>", text)
            self.assertTrue(paths, name)
            for tag in paths:
                data = re.search(r' d="([^"]*)"', tag).group(1)
                fill = re.search(r' fill="([^"]*)"', tag).group(1)
                with self.subTest(file=name):
                    self.assertLessEqual(set(re.findall(r"[A-DF-Za-df-z]", data)), set("MLHVCZmlhvcz"))
                    self.assertRegex(fill, r"^(#[0-9A-Fa-f]{6}|white|black)$")
                    # Numbers the scanner reads: optional sign, digits with at most one dot, optional exponent.
                    for token in re.split(r"[MLHVCZmlhvcz ,]+", data):
                        if token:
                            self.assertRegex(token, r"^(-?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?)+$")

    def test_the_kit_views_and_their_places(self):
        kit = read("CheinAssets/CheinVectorArt.swift")
        for name in ("public struct CheinVectorArt: View", "public struct CheinEmptyFigure: View", "public struct CheinEmptyArt: View"):
            self.assertIn(name, kit)
        self.assertIn("private var scale: CGFloat { typeSize.isAccessibilitySize ? 0.6 : 1 }", kit)
        self.assertIn('.target(name: "CheinAssets", dependencies: ["CheinDesign"]', (ROOT / "CheinUI/Package.swift").read_text(encoding="utf-8"))
        places = {
            "L04Passport/HistoryPage.swift": "CheinEmptyArt(L04Copy.noHistory.text(lang), actionTitle: L04Copy.firstRoam.text(lang))",
            "L03RoamLive/OfficialViews.swift": "CheinEmptyArt(L03Text.noRoutes.text(lang))",
            "L16Growth/InvitePage.swift": 'CheinEmptyArt(CheinCopy(zh: "还没有人接受你的邀请"',
            "L04Passport/ToolsPages.swift": "CheinEmptyFigure()",
            "L05Journey/AlbumParity.swift": "CheinEmptyFigure(width: figureWidth, height: figureHeight)",
            "L03RoamLive/RoamNearbyView.swift": 'CheinVectorArt("empty/empty_state_figure.svg")',
        }
        for rel, line in places.items():
            with self.subTest(file=rel):
                self.assertIn(line, read(rel))
        self.assertIn("CheinEmptyArt(L03Text.gone.text(lang), actionTitle: L03OfficialFixture.otherRoutes.text(lang))",
                      read("L03RoamLive/OfficialViews.swift"))


class OnePin(unittest.TestCase):
    """ui-1 point 8: the HTML's drop pin (`ic('pin')`) from the kit, not SF `mappin`."""

    def test_the_kit_draws_the_drop(self):
        pin = read("CheinDesign/CheinPin.swift")
        self.assertIn("public struct CheinPinShape: Shape", pin)
        self.assertIn("public struct CheinPin: View", pin)
        self.assertIn(".fill(style: FillStyle(eoFill: true))", pin)
        self.assertIn(".accessibilityHidden(true)", pin)
        frame = read("L01Frame/L01AFid6.swift")
        self.assertIn("CheinPin(style: style)", frame)
        self.assertNotIn("struct L01APinShape", frame)

    def test_our_places_take_it(self):
        places = {
            "L20Play/Merchant.swift": 2,
            "L20Play/Explore.swift": 1,
            "L15Account/UserProfileScreen.swift": 1,
            "L03RoamLive/RoamSessionView.swift": 1,
            "L03RoamLive/PlaceCardSheet.swift": 1,
            "L05Journey/AlbumObjects.swift": 1,
        }
        for rel, least in places.items():
            source = read(rel)
            with self.subTest(file=rel):
                self.assertGreaterEqual(source.count("CheinPin(style:"), least)
                self.assertNotIn('Image(systemName: "mappin")', source)
                self.assertNotIn('systemImage: "mappin")', source)
        glyph = read("L03RoamLive/L03Chrome.swift")
        self.assertIn('if symbol == "mappin" {\n            CheinPin(style: style)', glyph)
        count = sum(p.read_text(encoding="utf-8").count("L03Glyph(symbol,") for p in (S / "L03RoamLive").glob("*.swift"))
        self.assertGreaterEqual(count, 17)


class FeedShareOutsideTheHold(unittest.TestCase):
    """ui-1 point 10: the live 分享 of a post card is a ShareLink that cannot ask `suppressTap`, so it stays out of
    the card's hold: a hold there never opens the card's menu as well as the share sheet."""

    def test_the_hold_fails_on_a_control_outside_it(self):
        session = read("L01Frame/Session.swift")
        press = session[session.index("final class Recognizer: UILongPressGestureRecognizer {"):]
        press = press[:press.index("override func reset()")]
        self.assertIn("if touches.contains(where: { L01HoldExclusion.covers($0) }) {\n                state = .failed", press)
        self.assertIn("@MainActor enum L01HoldExclusion {", session)
        self.assertIn("func l01OutsideHold() -> some View {", session)

    def test_the_live_share_is_outside_the_hold_and_the_rest_goes_through_consume_tap(self):
        feed = read("L01Frame/L01PostFeed.swift")
        live = feed[feed.index("private var liveShareAct: some View {"):]
        live = live[:live.index("#endif")]
        self.assertIn("CheinShareNow(", live)
        self.assertIn(".l01OutsideHold()", live)
        self.assertIn("@available(iOS 18.0, *)\n    private var liveShareAct", feed)
        # iOS 17 (SwiftUI long press, no exclusion) and previews keep the sheet through `consumeTap`.
        sheet = feed[feed.index("private var sheetShareAct: some View {"):]
        sheet = sheet[:sheet.index("\n    }\n")]
        self.assertIn("session.presentShare(shareTarget)", sheet)
        act = feed[feed.index("private func actButton("):]
        self.assertIn("session.consumeTap(action)", act[:act.index("\n    }\n")])
        self.assertEqual(feed.count("CheinShareNow("), 3)


if __name__ == "__main__":
    unittest.main()
