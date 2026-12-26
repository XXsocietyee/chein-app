"""Growth, trust and invitation pages against the approved HTML: words and parts that differed (ui-1, 12-26)."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"


def read(name: str) -> str:
    return (L16 / name).read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class Kit(unittest.TestCase):
    def test_one_card_radius(self) -> None:
        self.assertIn("static let listRadius: CGFloat = CheinRadius.card", read("L16G6Kit.swift"))


class Report(unittest.TestCase):
    """trust.js `report`."""

    def setUp(self) -> None:
        self.page = read("ReportPages.swift")

    def test_the_form_has_the_reason_row_and_one_button(self) -> None:
        form = block(self.page, "private var form: some View")
        self.assertIn("reasonCell(current.0)", form)
        self.assertNotIn("exclamationmark.triangle", form)
        self.assertIn('go("normal")', block(self.page, "private func reasonCell("))
        self.assertNotIn("换个原因", self.page)

    def test_results_land_on_the_seal_and_claim_no_more(self) -> None:
        self.assertIn('lang == .en ? "✓" : "讫"', block(self.page, "struct L16DoneSeal: View"))
        self.assertIn("L16DoneSeal()", block(self.page, "private var badge: some View"))
        self.assertIn("detail: liveTarget != nil ? nil :", self.page)
        for gone in ("网络中断，暂时无法确认", "处理进度会通过系统消息通知你", "结果会更新在"):
            self.assertNotIn(gone, self.page)
        self.assertEqual(self.page.count('zh: "再试一次不会重复提交"'), 2)


class ReportDetail(unittest.TestCase):
    """trust.js `report-detail`."""

    def setUp(self) -> None:
        page = read("ReportPages.swift")
        self.page = page
        self.detail = page[page.index("struct ReportDetailPage: View"):]

    def test_the_running_step_is_no_seal(self) -> None:
        self.assertIn("if current && running {", block(self.page, "private func mark(_ i: Int"))
        self.assertIn("running: !report.decided && !appealing", self.detail)

    def test_the_words_of_the_reporter_are_a_quote(self) -> None:
        self.assertIn("quote(desc.text(lang), by: report.created)", self.detail)
        self.assertIn("UnevenRoundedRectangle", block(self.detail, "private func quote("))

    def test_all_reports_is_a_row_and_nothing_follows_an_appeal(self) -> None:
        self.assertIn('zh: "我的全部举报"', self.detail)
        self.assertNotIn("复核结果会更新在这里", self.detail)

    def test_confirm_has_one_button_and_a_link(self) -> None:
        cover = block(self.detail, "private func appealCover(")
        self.assertIn('zh: "提交后不能修改"', cover)
        self.assertIn('L16Link(title: CheinCopy(zh: "修改说明"', cover)


if __name__ == "__main__":
    unittest.main()
