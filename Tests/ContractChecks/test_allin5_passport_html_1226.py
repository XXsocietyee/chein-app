"""Passport lane against the approved HTML (all-in 5, 07): sizes, words and states a view-less Swift test cannot see."""
import pathlib
import unittest

LANE = pathlib.Path(__file__).resolve().parents[2] / "CheinUI/Sources/L04Passport"


def read(name):
    return (LANE / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class PassportHTML1226(unittest.TestCase):
    def test_passport_loading_names_its_three_figures(self):
        loading = part(read("PassportPage.swift"), "private var loading: some View", "private func tapRiddle(")
        for label in ("L04Copy.roam.", "L04Copy.km.", "L04Copy.shopsShort."):
            self.assertIn(f'CheinPaperStat({label}text(lang), value: "—")', loading)
        self.assertIn("size: 30, columns: 3", loading)

    def test_seal_lists_have_the_html_corner(self):
        kit = part(read("L04SealKit.swift"), "struct L04SealList", "struct L04SealNote")
        self.assertIn("CheinPaperList(radius: CheinPaperMetric.a1Radius)", kit)

    def test_history_says_the_words_of_the_html(self):
        copy = read("L04Copy.swift")
        self.assertIn('"部分记录加载失败 · 轻点重试"', copy)
        self.assertIn('cityRoam = c("城市漫游", "City roam")', copy)
        page = read("HistoryPage.swift")
        self.assertIn("title = L04Copy.cityRoam", page)
        walking = part(page, "private var walkingState", "private func historyState(")
        self.assertIn('session.open(CheinLink.to("roam-session"))', walking)
        self.assertIn("frame(width: 56, height: 56)", walking)

    def test_record_states_of_the_html(self):
        page = read("L04RecordLive.swift")
        self.assertIn("L04RecordLoading()", part(page, "case nil:", "case .notFound?:"))
        loading = part(page, "struct L04RecordLoading", "struct RecordMissingPage")
        self.assertIn(".font(.chein(.footnote))", loading)
        self.assertIn("frame(height: 48)", loading)
        body = part(page, "private func recordBody(", "private func placeRow(")
        self.assertEqual(body.count("L04SealNote(text:"), 2)
        for name in ("L04RecordLive.swift", "RecordPage.swift", "L04Chrome.swift"):
            for box in read(name).split("L04StateBox(")[1:]:
                if "title: L04Copy.missingRoam" in box[:200]:
                    self.assertIn("style: .halo", box[:260], name)

    def test_monthly_values_of_the_html(self):
        page = part(read("ToolsPages.swift"), "struct MonthlyPage", "struct GoalsPage")
        self.assertIn(".cheinNumber(95, relativeTo: .largeTitle, weight: .black).italic()", page)
        self.assertIn(".minimumScaleFactor(", part(page, "private var hero", "private func sideStat"))
        self.assertIn(".font(.chein(.footnote))", part(page, "L04Copy.readingMonth", "}"))
        self.assertIn("static let barMax: CGFloat = 106", read("ToolsPages.swift"))

    def test_chips_and_banner_pills_keep_their_44_pt_target(self):
        chrome = read("L04Chrome.swift")
        chip = part(chrome, "struct L04Chip: View", "extension View")
        self.assertIn(".frame(minHeight: 34)", chip)
        self.assertIn(".frame(minHeight: CheinHit.minimum)", chip)
        banner = part(chrome, "struct L04Banner: View", "private func tap(")
        self.assertLess(banner.index("in: Capsule())"), banner.index(".frame(minHeight: CheinHit.minimum)"))

    def test_goal_form_and_goal_follow_the_html(self):
        page = part(read("ToolsPages.swift"), "struct GoalsPage: View", "struct AnniversaryPage")
        tab = part(page, "private func metricTab(", "private func span(")
        self.assertIn(".fill(CheinColor.strong)", tab)
        # 38 pt block in a 44 pt target.
        self.assertIn("minHeight: 38)", tab)
        self.assertLess(tab.index(".padding(.vertical, 3)"), tab.index(".contentShape(Rectangle())"))
        self.assertEqual(page.count("L04RangeRow(title:"), 2)
        self.assertIn(".cheinNumber(56, relativeTo: .largeTitle, weight: .black).italic()", part(page, "private func detail(", "private var form"))

    def test_export_and_city_code_follow_the_html(self):
        tools = read("ToolsPages.swift")
        card = part(tools, "private var progressCard", "private var fileCard")
        self.assertIn(".cheinNumber(44, relativeTo: .largeTitle, weight: .black).italic()", card)
        code = part(read("L04CityCodeData.swift"), "struct CityCodeLivePage: View", "struct L04CityCodeQR")
        self.assertIn("title: L04Copy.loginToView, detail: L04Copy.loginSync", code)
        self.assertLess(code.index("if !failed {"), code.index("L04Copy.showMerchant"))

    def test_city_stamp_values_of_the_html(self):
        page = read("CityStampPage.swift")
        slip = part(page, "private var paperTicket", "private func labeled(")
        self.assertIn(".frame(height: 140)", slip)
        self.assertIn(".font(.chein(.body, weight: .bold))", part(slip, "Text(placeLine)", ".l04Wrap()"))
        self.assertIn("static let radius: CGFloat = 20", part(page, "private enum L04CityCam {", "}"))


if __name__ == "__main__":
    unittest.main()
