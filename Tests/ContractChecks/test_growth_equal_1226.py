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
        # Live shows only a case number the server named; the sample one stays in the preview.
        receipt = block(self.page, "private var receipt: CheinCopy?")
        self.assertIn("guard liveTarget != nil else", receipt)
        self.assertIn("return liveCase.map", receipt)
        self.assertEqual(self.page.count("RP20261211-0231"), 2)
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
        self.assertIn("quote(desc.text(lang), by: L16ReportDate.full(report.created).text(lang))", self.detail)
        self.assertIn("UnevenRoundedRectangle", block(self.detail, "private func quote("))

    def test_all_reports_is_a_row_and_nothing_follows_an_appeal(self) -> None:
        self.assertIn('zh: "我的全部举报"', self.detail)
        self.assertNotIn("复核结果会更新在这里", self.detail)

    def test_confirm_has_one_button_and_a_link(self) -> None:
        cover = block(self.detail, "private func appealCover(")
        self.assertIn('zh: "提交后不能修改"', cover)
        self.assertIn('L16Link(title: CheinCopy(zh: "修改说明"', cover)


class Growth(unittest.TestCase):
    """growth.js `growth` and `leaderboard`."""

    def setUp(self) -> None:
        self.page = read("GrowthPages.swift")

    def test_only_the_badge_figure_opens_something(self) -> None:
        self.assertIn('action: { _ in\n                bus.push(CheinLink.to("badges"), lang: lang)\n            }, opens: { stats[$0].0 == "徽章" })', self.page)
        kit = block(read("L16G6Kit.swift"), "struct L16StatGrid: View")
        self.assertLess(kit.index("var action: ((Int) -> Void)?"), kit.index("var opens: (Int) -> Bool"))
        self.assertIn("if let action, opens(i) {", read("L16G6Kit.swift"))
        self.assertNotIn("statSheet", self.page)
        self.assertNotIn("用于升级", self.page)

    def test_a_chip_is_34_points_in_a_44_point_target(self) -> None:
        chip = block(read("L16GrowKit.swift"), "struct L16GrowChip: View")
        fill = chip.index(".background(isOn ?")
        self.assertLess(chip.index("L16Metric.segHeight - L16Metric.segInset"), fill)
        self.assertGreater(chip.index(".frame(minHeight: CheinHit.minimum)"), fill)


class BadgeSheet(unittest.TestCase):
    """growth.js `badges` › sheet `badge`, opened from the growth page."""

    def test_a_part_without_a_value_has_no_row(self) -> None:
        sheet = block(read("BadgesPage.swift"), "struct L16BadgeDetail: View")
        self.assertIn("rows.filter { !$0.value.isEmpty }", sheet)
        self.assertIn("if !badge.about.zh.isEmpty {", sheet)
        self.assertIn('zh: "分享", en: "Share"', sheet)
        self.assertNotIn("L16Tag(", sheet)


class Character(unittest.TestCase):
    """growth.js `character`."""

    def setUp(self) -> None:
        self.page = read("CharacterPage.swift")

    def test_states_say_the_approved_words(self) -> None:
        blocked = block(self.page, "private var blockedStatus: L16CharStatus?")
        self.assertIn('zh: "主题已下架"', blocked)
        self.assertIn('zh: "请更新到最新版本"', blocked)

    def test_sheets_are_rows_not_sentences(self) -> None:
        self.assertIn('zh: "影响支线与结局"', block(self.page, "private var helpSheet: some View"))
        sheet = block(self.page, "private func attrSheet(")
        self.assertIn("L16KVCard(rows: rows)", sheet)
        self.assertIn('zh: "作用"', sheet)
        for gone in ("知道了", "角色卡是什么"):
            self.assertNotIn(gone, self.page)


class Complaint(unittest.TestCase):
    """trust.js `complaint`."""

    def setUp(self) -> None:
        self.page = read("ComplaintPage.swift")

    def test_success_lands_on_the_seal(self) -> None:
        self.assertIn("L16DoneSeal()", block(read("L16ComplKit.swift"), "struct L16ComplResult: View"))
        self.assertIn('zh: "3 个工作日内处理"', self.page)

    def test_the_banner_is_a_raised_strip(self) -> None:
        banner = block(self.page, "private var failedBanner: some View")
        self.assertIn(".background(CheinColor.raised", banner)
        self.assertNotIn("CheinColor.destructive", banner)

    def test_an_empty_history_says_so(self) -> None:
        self.assertRegex(block(self.page, "private var historyBlock: some View"),
                         r'\} else if history\.isEmpty \{\s*Text\(CheinCopy\(zh: "暂时还没有进度记录"')


class Appeal(unittest.TestCase):
    """trust.js `appeal`."""

    def test_reputation_words_and_restricted_mark(self) -> None:
        page = read("AppealPage.swift")
        self.assertIn('zh: "由举报结论、爽约和计分争议决定"', page)
        # The HTML is red here; the owner's later rule is that a state is never red.
        self.assertIn("tone: restricted ? CheinColor.warning : CheinColor.success", page)


class Invite(unittest.TestCase):
    """trust.js `invite`; the share of the bar stays (test_growth_live2_1226)."""

    def test_hero_sizes(self) -> None:
        page = read("InvitePage.swift")
        self.assertIn("size: L16StateMetric.tile)", page)
        self.assertIn("private var faceSize: CGFloat { CheinSpace.sectionTop }", page)
        self.assertIn("CheinShareNow(title: Self.shareTitle.text(lang)", page)


class LargestTextAndTargets(unittest.TestCase):
    def test_rows_stack_at_the_largest_text(self) -> None:
        for name, header in (("GrowthPages.swift", "private func rankLine("), ("InvitePage.swift", "private func personLine("),
                             ("AppealPage.swift", "private var reputation: some View"), ("ReportPages.swift", "    private var detail: some View")):
            with self.subTest(header):
                self.assertRegex(block(read(name), header), r"typeSize\.isAccessibilitySize\s*\? AnyLayout\(VStackLayout")

    def test_small_controls_have_44_point_targets(self) -> None:
        kit = read("L16G6Kit.swift")
        self.assertRegex(block(kit, "struct L16PillTabs: View"),
                         r"\.padding\(\.vertical, reach\)\s*\.contentShape\(Rectangle\(\)\)\s*\.padding\(\.vertical, -reach\)")
        self.assertIn("inset(by: -CheinRadius.s)", block(kit, "struct L16Kicker: View"))

    def test_rows_do_not_move_with_reduce_motion(self) -> None:
        self.assertIn("reduceMotion ? nil : CheinMotion.push", block(read("ReportPages.swift"), "private struct L16Settle: ViewModifier"))


if __name__ == "__main__":
    unittest.main()
