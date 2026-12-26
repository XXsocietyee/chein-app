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
        quote = between(self.page, "private struct AboutQuote: View", "private struct AboutFacts")
        self.assertIn(".textSelection(.enabled)", quote)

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


if __name__ == "__main__":
    unittest.main()
