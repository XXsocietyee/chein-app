"""Profile, crop, addresses, support requests, about, legal, marketing: the last exact comparison with the approved HTML
(ui-1 all-in 5 / 10, 12-26). Each test pins one repaired difference; every one fails on 98b4c3aff's tree."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(path):
    return path.read_text(encoding="utf-8")


def body(text, header):
    """The source of one declaration, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class SupportRequests(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "SupportRequestsScreen.swift")

    def test_loading_draws_the_cards_of_the_page(self):
        # `AccountSkeleton` has its own 16 pt sides: a second pair stood the blocks 32 pt from the edge.
        self.assertNotIn("AccountSkeleton(", self.page)
        self.assertIn("SupportRequestSkeleton(heights: [88, 88, 88, 88])", self.page)
        self.assertIn("SupportRequestSkeleton(heights: [120, 60, 104])", self.page)

    def test_the_label_is_26_high_and_wraps_at_the_largest_text(self):
        chip = body(self.page, "private struct SupportRequestChip: View")
        self.assertIn(".frame(minHeight: SupportRequestsPalette.chipHeight)", chip)
        self.assertIn("static let chipHeight: CGFloat = 26", read(L15 / "SupportRequestsPalette.swift"))
        self.assertIn(".fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)", chip)
        self.assertNotIn(".fixedSize()", chip)

    def test_no_label_of_the_last_account_after_signing_out(self):
        load = body(body(self.page, "private struct SupportRequestDetailScreen: View"), "private func load() async")
        self.assertIn("guard data.isSignedIn else { detail = nil; phase = .signedOut; return }", load)


class Shared(unittest.TestCase):
    def setUp(self):
        self.kit = read(L15 / "AccountSupport.swift")

    def test_rows_have_the_weight_and_sizes_of_the_cell(self):
        # `.cell b` 500 17 pt, `.val` 15 pt.
        for name in ("struct AccountRow: View", "struct AccountToggleRow: View"):
            with self.subTest(name):
                row = body(self.kit, name)
                self.assertIn(".font(.chein(.body, weight: .medium))", row)
                self.assertNotIn("AccountRowTitle(text: hub.text(title))\n                        .font(.chein(.body, weight: .semibold))", row)
        value = body(self.kit, "struct AccountRow: View")
        self.assertRegex(value, r"hub\.text\(value\)\)\s+\.font\(\.chein\(\.subhead\)\)")

    def test_a_failure_banner_is_grey_with_16_pt_corners(self):
        banner = body(self.kit, "struct AccountBanner: View")
        self.assertIn("in: CheinRadius.continuous(CheinRadius.m)", banner)
        self.assertNotIn("CheinColor.destructive", banner)

    def test_a_sheet_closes_leading_and_confirms_trailing(self):
        header = body(self.kit, "struct AccountSheetHeader: View")
        self.assertLess(header.index("CheinRoundButton("), header.index("Text(hub.text(title))"))
        self.assertLess(header.index("Text(hub.text(title))"), header.index("CheinFormConfirm("))


class Addresses(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "AddressScreens.swift")

    def test_the_delete_question_is_one_sheet_of_its_own_height(self):
        # A 320 pt card floated in a half-height sheet, its two buttons side by side.
        panel = body(self.page, "private struct LaneDangerPanel: View")
        self.assertIn(".cheinSheetBody()", panel)
        self.assertNotIn("HStack(spacing: CheinSpace.side)", panel)
        ask = body(panel, "private var askCard: some View")
        self.assertLess(ask.index("hub.text(spec.confirm)"), ask.index('C("取消", "Cancel")'))
        self.assertIn("if spec.irreversible", ask)

    def test_signing_out_and_withdrawing_can_be_taken_back(self):
        for name, plain in (("logout", True), ("cancelDeletion", True), ("addressDelete", False), ("clearChats", False)):
            with self.subTest(name):
                spec = body(self.page, f"static func {name}(")
                self.assertEqual("irreversible: false" in spec, plain)

    def test_a_masked_number_is_not_read_as_asterisks(self):
        row = body(self.page, "private func row(_ person: AccountAddress)")
        self.assertIn("CheinPhoneLinkText.spoken(AccountAddressList.masked(person.phone))", row)


class Offline(unittest.TestCase):
    def test_a_read_without_a_network_path_opens_the_page_for_it(self):
        # Both pages had the state, but live nothing ever led to it.
        live = read(ROOT / "App/CheinDataL15AccountProfileLive.swift")
        self.assertIn('path.offline ? "offline" : "load"', live)
        for name in ("private func readProfile() async", "func participant(id: String) async"):
            self.assertIn(".failed(message: readFailure)", body(live, name))
        profile = body(read(L15 / "ProfileEditScreen.swift"), "@MainActor private func liveLoad() async")
        self.assertIn('message == "offline" {\n                phase = "offline"', profile)
        edit = read(L15 / "AddressScreens.swift")
        load = body(edit[edit.index("struct AddressEditScreen"):], "@MainActor private func liveLoad() async")
        self.assertIn('case "signed-out", "offline": phase = message', load)


class Crop(unittest.TestCase):
    def test_the_bar_stands_40_pt_above_the_edge_of_the_screen(self):
        page = read(L15 / "CropScreen.swift")
        bar = body(page, "private func bar(safeBottom: CGFloat) -> some View")
        self.assertIn(".padding(.bottom, max(6, 40 - safeBottom))", bar)
        self.assertEqual(bar.count(".padding(.horizontal, 22)"), 1)
        self.assertIn("bar(safeBottom: geo.safeAreaInsets.bottom)", page)

    def test_the_stepper_is_32_pt_with_a_44_pt_touch_area(self):
        page = read(L15 / "CropScreen.swift")
        self.assertIn("stepperTouch: CGFloat = 6", page)
        self.assertIn("minWidth: CheinHit.minimum, minHeight: CheinHit.minimum", body(page, "private func zoomButton("))


class Profile(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "ProfileEditScreen.swift")

    def test_the_saved_qr_code_is_a_small_picture(self):
        pictures = body(self.page, "private var qrPictures: [String]")
        self.assertIn("!shown.stagedQR", pictures)
        self.assertIn("savedProfile?.contactQRURL", pictures)
        # After a save that was not read back the old picture must not stand for the new code.
        saved = body(self.page, "@MainActor private func showSavedPhotos(")
        self.assertIn("savedProfile?.contactQRURL = nil", saved)

    def test_voiceover_names_the_pictures_of_a_row(self):
        line = body(self.page, "private struct ProfileLine: View")
        self.assertIn(".accessibilityLabel(Text(picturesSpoken", line)
        self.assertEqual(self.page.count("picturesSpoken: "), 3)


    def test_the_joining_row_stacks_at_the_largest_text(self):
        row = body(read(L15 / "ProfilePhoneLink.swift"), "struct AccountPhoneJoiningRow: View")
        self.assertIn("AccountRowLayout.line(typeSize", row)


class AboutLegal(unittest.TestCase):
    def test_small_lines(self):
        about = read(L15 / "AboutScreen.swift")
        self.assertRegex(about, r"hub\.text\(versionLine\)\)\s+\.font\(\.chein\(\.footnote\)\)")
        self.assertRegex(about, r'"Asset credits"\)\)\)\s+\.font\(\.chein\(\.footnote, weight: \.semibold\)\)')
        self.assertNotIn("opacity(0.85)", read(L15 / "LegalScreen.swift"))

    def test_a_document_the_server_has_not_can_be_asked_for_again(self):
        legal = read(L15 / "LegalScreen.swift")
        missing = legal[legal.index('phase == "missing" {'):legal.index('phase == "error" {')]
        self.assertIn("await loadLive()", missing)


if __name__ == "__main__":
    unittest.main()
