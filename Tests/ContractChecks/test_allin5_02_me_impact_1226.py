"""主页, 个人主页, 关注与粉丝 and 本月足迹 against the approved HTML (ui-1, all-in 5 / 02, 12-26).

Each test pins one difference that was repaired; every one fails on a7b27ec8f. The numbers are the ones the rendered HTML
has at 402 pt width.
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L01 = ROOT / "CheinUI" / "Sources" / "L01Frame"
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class OtherPlayer(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L15 / "UserProfileScreen.swift")

    def test_every_count_is_the_same_cell(self) -> None:
        cell = between(self.page, "private func statCell(", "private var stats: some View")
        self.assertIn(".font(.chein(.footnote))", cell)
        self.assertIn(".minimumScaleFactor(0.5)", cell)
        self.assertEqual(self.page.count("statLayout {"), 1)
        self.assertEqual(self.page.count("HStackLayout(alignment: .top, spacing: 12)"), 2)

    def test_the_bio_is_a_bubble_over_the_facts(self) -> None:
        for name in ("@ViewBuilder private var memberAbout", "@ViewBuilder private var paneBody"):
            with self.subTest(name):
                part = between(self.page, name, "\n    }\n")
                self.assertIn("AboutQuote(text:", part)
                self.assertIn("AboutFacts {", part)
        about = between(self.page, "@ViewBuilder private var memberAbout", "\n    }\n")
        self.assertRegex(about, r"Button \{ bioMenu\(intro\) \}[^\n]*\n[^\n]*\n\s*\.cheinMenuSource\(\)")

    def test_a_long_name_stays_centred(self) -> None:
        head = between(self.page, "private func header(dimmed: Bool)", "private var avatarPath")
        self.assertEqual(head.count(".multilineTextAlignment(.center)"), 2)


class FollowList(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L15 / "FollowListScreen.swift")

    def test_the_name_is_15_points(self) -> None:
        row = between(self.page, "private func row(", "private func followButton(")
        self.assertRegex(row, r"Text\(hub\.text\(person\.name\)\)\s*\.font\(\.chein\(\.subhead, weight: \.semibold\)\)")

    def test_a_closed_list_has_a_way_back(self) -> None:
        closed = between(self.page, 'phase == "unavailable" {', 'phase == "empty" {')
        self.assertIn(") { hub.back() }", closed)


class Me(unittest.TestCase):
    def setUp(self) -> None:
        self.live = read(L01 / "L01MeLive.swift")

    def test_numbers_are_grouped(self) -> None:
        self.assertIn("value.map { $0.formatted() }", between(self.live, "private func number(", "\n    }\n"))

    def test_the_own_profile_can_be_shared(self) -> None:
        about = between(self.live, "private var about: some View", "enum L01MeFormat")
        self.assertIn("if let link { shareRow(link, divider: codeOpen) }", about)
        self.assertIn('CheinShareLink.link("pages/userinfo/userinfo?userId=\\(id)")', self.live)
        # The same page and query as another player's link, which the app reads back.
        core = read(ROOT / "Core" / "PublicContentShareLink.swift")
        self.assertIn('reviewedPage("pages/userinfo/userinfo", items: [URLQueryItem(name: "userId"', core)
        # No card is drawn live, so none is promised.
        self.assertNotIn("生成主页卡片", self.live)

    def test_the_player_code_box_is_200_points(self) -> None:
        sheet = read(L01 / "L01MePlayerCode.swift")
        self.assertRegex(sheet, r"width: 168, height: 168\)\s*\.padding\(CheinSpace\.cardGap\)")
        self.assertIn("CheinRadius.continuous(22)", sheet)


class ImpactMonth(unittest.TestCase):
    def test_cards_have_the_rendered_corners(self) -> None:
        self.assertNotIn("CheinRadius.continuous(CheinRadius.l)", read(L01 / "G1BImpactKit.swift"))

    def test_the_hairline_starts_under_the_title_on_every_system(self) -> None:
        kit = read(L01 / "G1BImpactKit.swift")
        self.assertNotIn("#available(iOS 18", kit)
        row = between(kit, "struct G1BRow<Lead: View>", "extension G1BRow")
        self.assertIn("Lead.self == EmptyView.self ? G1BMetrics.hairlineInset : G1BMetrics.hairlineMediaInset", row)

    def test_an_empty_month_as_drawn(self) -> None:
        empty = between(read(L01 / "ImpactSafety.swift"), "private var emptyBody: some View", "// MARK: filled")
        self.assertIn('CheinSeal("足", size: 64, off: true)', empty)
        self.assertIn("kind: .secondary, tall: false", empty)

    def test_no_day_count_from_a_part_of_the_month(self) -> None:
        body = read(L01 / "L01ImpactMonthLive.swift")
        self.assertRegex(body, r"if Self\.showsDays\(month\) \{\s*G1BDailyChart\(")
        self.assertIn("{ !month.partial }", body)

    def test_a_route_opens_the_history(self) -> None:
        routes = between(read(L01 / "L01ImpactMonthLive.swift"), "private var routes: some View", "static func monthName")
        self.assertIn('action: { session.open(CheinLink.to("roam-history")) }', routes)


if __name__ == "__main__":
    unittest.main()
