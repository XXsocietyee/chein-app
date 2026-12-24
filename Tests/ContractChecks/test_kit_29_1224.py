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
            "L03RoamLive/POIDetailView.swift": 1,
            "L03RoamLive/OfficialViews.swift": 1,
            "L04Passport/L04Chrome.swift": 1,
            "L04Passport/RecordPage.swift": 1,
            "L15Account/UserProfileScreen.swift": 1,
            "L16Growth/L16Chrome.swift": 2,
        }
        for rel, least in places.items():
            source = read(rel)
            with self.subTest(file=rel):
                self.assertGreaterEqual(source.count("CheinShareNow(") + source.count("CheinButton.share("), least)
        self.assertNotIn("sharing = true", read("L01Frame/L01PostFeed.swift"))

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


if __name__ == "__main__":
    unittest.main()
