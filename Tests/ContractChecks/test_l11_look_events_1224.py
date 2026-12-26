"""Event and official pages like the approved HTML (ui-3 look-events 12-24, batch 29).

One check per point of the brief; each fails when its fault comes back.
Approved pages: branch proto/studio-1221, proto/pages/ticketing-a.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(name):
    return (L11 / name).read_text(encoding="utf-8")


class CheckoutSuccessTitle(unittest.TestCase):
    """`.r2ta-done .r2-moment{font-size:40px}`: 支付成功 / 报名成功 is 40 pt and grows with the text size."""

    def test_title_is_40_and_scales(self):
        source = read("CheckoutSuccessView.swift")
        start = source.index('Text(free ? t("报名成功", "You’re in") : t("支付成功", "Paid"))')
        title = source[start:start + 300]
        self.assertIn(".font(.cheinSerif(40, relativeTo: .largeTitle))", title)
        self.assertNotIn(".frame(height", title)

    def test_live_header_is_40_and_scales(self):
        """Review on #1104: the app draws L11LiveSuccessHeader (checkout-success@live), not the sample view."""
        header = body(read("LiveCheckoutKit.swift"), "public struct L11LiveSuccessHeader: View {")
        title = header[header.index("Text(title)"):header.index("if let line")]
        self.assertIn(".font(.cheinSerif(40, relativeTo: .largeTitle))", title)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", title)
        self.assertNotIn(".frame(height", header)
        self.assertNotIn("lineLimit(1)", title)


def body(source, head):
    """The text of the declaration that starts with `head`, up to its closing brace at column 0."""
    return source.split(head, 1)[1].split("\n}\n", 1)[0]


class DockButtonFadesOnce(unittest.TestCase):
    """The switched-off dock button is faded once, by the kit style (`CheinButton.disabledOpacity`, 4.6:1 on black).

    `.disabled` makes CheinDockButtonStyle fade itself (CheinDisabledLook); the button's own second fade on top left
    the word at 54/255 grey. ui-3 on #1104: keep `.disabled` so VoiceOver reads it as dimmed.
    """

    def test_kit_fades_once(self):
        dock = body(read("Chrome.swift"), "struct L11DockButton: View {")
        self.assertIn(".buttonStyle(CheinDockButtonStyle(.primary))", dock)
        self.assertIn(".disabled(!enabled)", dock)
        self.assertIn("guard enabled, !busy else { return }", dock)
        for gone in (".opacity(", ".compositingGroup()", "offOpacity", ".allowsHitTesting(", ".accessibilityRemoveTraits("):
            self.assertNotIn(gone, dock)
        kit = (ROOT / "CheinUI/Sources/CheinDesign/CheinPaper.swift").read_text(encoding="utf-8")
        style = kit[kit.index("public struct CheinDockButtonStyle"):kit.index("private struct CheinDockLines")]
        self.assertIn(".modifier(CheinDisabledLook())", style)


class LiveHeroDarkStandIn(unittest.TestCase):
    """A live event without a cover drew `Color.gray.opacity(0.2)` (CheinPicture of "") on the white stamp paper."""

    def test_cover_stand_in_is_the_dark_card(self):
        cover = body(read("L11LiveDetail.swift"), "struct L11LiveCover: View {")
        self.assertIn("CheinRemotePicture(url: Self.remote(url), fill: CheinPaper.card, ink: CheinPaper.ink2)", cover)
        self.assertNotIn("AsyncImage(", cover)
        hero = body(read("Chrome.swift"), "struct L11PaperHero<Kicker: View, Meta: View>: View {")
        self.assertIn("if picture.isEmpty || coverURL != nil {\n                            L11LiveCover(url: coverURL)", hero)
        self.assertEqual(hero.count("CheinPicture(picture)"), 1)
        for light in ("CheinColor.secondaryFill", "Color.gray", ".opacity(0.2)"):
            self.assertNotIn(light, hero + cover)


class LiveOfficialCountAndMeta(unittest.TestCase):
    """official-detail@live: 参与 is written 1,284 like the sample page; the date row has the approved gap above it."""

    def test_grouped_count(self):
        live = body(read("L11LiveDetail.swift"), "struct L11LiveOfficialBody: View {")
        self.assertIn('CheinPaperStat(t("参与", "Joined"), value: L11Count.grouped(joined))', live)
        self.assertNotIn('value: "\\(joined)"', live)
        count = body(read("Fixtures.swift"), "enum L11Count {")
        self.assertIn('.grouping(.automatic).locale(Locale(identifier: "en_US"))', count)
        self.assertIn('value: "1,284"', read("OfficialDetailView.swift"))

    def test_meta_row_gap(self):
        live = body(read("L11LiveDetail.swift"), "struct L11LiveOfficialBody: View {")
        meta = live[live.index("} meta: {"):live.index("if let recovery { recovery }")]
        self.assertIn(".padding(.top, 18)", meta)
        self.assertNotIn(".padding(.top, 10)", meta)


class InboxHandoverSentence(unittest.TestCase):
    """official-inbox `.r2ta-cardfoot`: 转交主办需先邀请对方接受 / To hand over, invite the new host first."""

    def test_sentence(self):
        ops = read("L11OfficialOps.swift")
        self.assertIn('CheinCopy(zh: "转交主办需先邀请对方接受", en: "To hand over, invite the new host first")', ops)
        sources = ROOT / "CheinUI/Sources"
        old = [p.relative_to(ROOT).as_posix() for p in sources.rglob("*.swift") if "要换主办" in p.read_text(encoding="utf-8")]
        self.assertEqual(old, [])


class OrganizerNoteTwoRows(unittest.TestCase):
    """official-organizer `.r2ta-ta.sm` (rows 2, 15 px / 1.5, padding 10): the 补充说明 field is 64 pt, and grows."""

    def test_note_is_two_rows(self):
        note = body(read("L11OfficialOps.swift"), "private struct L11OpsNote: View {")
        self.assertIn("static let minHeight: CGFloat = 64", note)
        self.assertIn(".lineLimit(2...6)", note)
        self.assertIn("minHeight: L11OpsNote.minHeight", note)
        self.assertNotIn(".frame(height", note)
        self.assertNotIn("lineLimit(1...", note)


class SweepSwitchedOffButtons(unittest.TestCase):
    """Sweep: the inbox 拒绝 / 接受职责 pills faded their label and fill one by one to 60 %; now once, at the kit value."""

    def test_inbox_pill_fades_once(self):
        ops = read("L11OfficialOps.swift")
        pill = ops[ops.index("private func pill("):ops.index("private enum Action")]
        self.assertIn(".compositingGroup()\n        .opacity(enabled ? 1 : CheinButton.disabledOpacity)", pill)
        self.assertEqual(pill.count(".opacity("), 1)
        self.assertNotIn("0.6)", pill)


class SweepErrorStates(unittest.TestCase):
    """Sweep: an error says what failed, then 检查网络后重试, then 重试 (R2.error)."""

    def test_live_official_error_says_what_failed(self):
        live = read("L11LiveDetail.swift")
        error = live[live.index('case "error":\n            L11Status('):live.index('case "empty" where isOfficial:')]
        self.assertIn('isOfficial ? t("活动详情加载失败", "Couldn’t load this event")', error)
        self.assertIn('detail: t("检查网络后重试", "Check your connection and try again")', error)
        self.assertIn('actionTitle: t("重试", "Try again")', error)

    def test_live_participant_error_has_the_line(self):
        pick = read("LiveParticipantPick.swift")
        failed = pick[pick.index("case .failed:"):pick.index("case .ready:")]
        self.assertIn('title: t("参与人加载失败"', failed)
        self.assertIn('detail: t("检查网络后重试", "Check your connection and try again")', failed)
        self.assertIn('actionTitle: t("重试", "Try again")', failed)


class ScriptedLiveCovers(unittest.TestCase):
    """ui-3 on #1104: the scripted live answers show a bundled cover the sample pages use; `live-nocover` keeps the
    missing-cover look. DEBUG only: Release reads https covers."""

    def test_samples_name_a_bundled_cover(self):
        sample = read("L11LiveSample.swift")
        self.assertTrue(sample.strip().startswith("#if DEBUG") and sample.strip().endswith("#endif"))
        self.assertIn('"live-nocover", "live-full", "live-waitlist"]', sample)
        self.assertIn('state == "live-nocover" ? nil : L11LiveSample.coverScheme + "fe-night.jpg"', sample)
        self.assertEqual(sample.count("coverURL: cover"), 2)
        self.assertNotIn("Self.picture(", sample)
        self.assertTrue((ROOT / "CheinUI/Sources/CheinAssets/assets/fe-night.jpg").exists())

    def test_cover_reads_the_sample_only_in_debug(self):
        cover = body(read("L11LiveDetail.swift"), "struct L11LiveCover: View {")
        self.assertIn("#if DEBUG\n        if let bundled = L11LiveSample.bundledCover(url) {", cover)
        self.assertIn("#else\n        network\n        #endif", cover)
        self.assertIn('guard text.lowercased().hasPrefix("https://")', cover)

    def test_host_states_list_the_cover_states(self):
        states = read("host-states.txt").split()
        for state in ("activity-detail@live-nocover", "official-detail@live-nocover"):
            self.assertIn(state, states)


class NoUnavailableCheckout(unittest.TestCase):
    """ui-3 on #1104 (found by ui-1): nothing leads to `L11UnavailableCheckout` any more; the view and its texts are
    gone and the lane's last `else` opens the activity list."""

    def test_view_and_texts_are_gone(self):
        catalog = read("Catalog.swift")
        self.assertIn("CheinRoutedPage(id: L11CheckoutRoot.fallbackPage)", catalog)
        self.assertIn('static let fallbackPage = "activity-list"', catalog)
        for gone in ("L11UnavailableCheckout", "暂时无法在此下单", "暂时无法确认订单状态", "暂时无法选择参与人",
                     "暂时无法查看此活动", "查看我的订单"):
            self.assertNotIn(gone, catalog)
        sources = ROOT / "CheinUI/Sources"
        users = [p.relative_to(ROOT).as_posix() for p in sources.rglob("*.swift")
                 if "L11UnavailableCheckout" in p.read_text(encoding="utf-8")]
        self.assertEqual(users, [])


if __name__ == "__main__":
    unittest.main()
