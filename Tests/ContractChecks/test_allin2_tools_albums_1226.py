"""Roam tools and albums at the largest text and with VoiceOver (allin2-11, 12-26)."""
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"


def read(name: str) -> str:
    return (SOURCES / name).read_text(encoding="utf-8")


def read_page(name: str) -> str:
    return read(f"L05Journey/{name}.swift")


def part(text: str, start: str, end: str) -> str:
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class RoamTools(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read("L04Passport/ToolsPages.swift")

    def test_two_columns_become_one(self) -> None:
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", part(self.page, "enum L04Pair", "struct MonthlyPage"))
        for start, end in (
            ("private var hero", "private func sideStat"),
            ("private func detail(", "private var form"),
            ("private func goalCard(", "private var fab"),
            ("private func rangeRow(", "private var exportDateLayer"),
            ("private var progressCard", "private var fileCard"),
            ("private var fileCard", "private var actions"),
        ):
            with self.subTest(start):
                self.assertIn("L04Pair.layout(typeSize", part(self.page, start, end))

    def test_the_weeks_are_rows(self) -> None:
        chart = part(self.page, "private var chart: some View", "private var bars: some View")
        self.assertIn("if typeSize.isAccessibilitySize { weekRows } else { bars }", chart)

    def test_the_file_tile_has_no_fixed_width(self) -> None:
        card = part(self.page, "private var fileCard", "private var actions")
        self.assertIn(".frame(width: typeSize.isAccessibilitySize ? nil :", card)

    def test_voiceover_values_and_states(self) -> None:
        self.assertEqual(self.page.count(".accessibilityAddTraits(selectedWeek == index ? .isSelected : [])"), 2)
        self.assertIn('.accessibilityValue(Text("\\(target)"))', part(self.page, "private func step(", "private var header"))
        wheel = part(self.page, "private struct L04Wheel: View", "private struct L04WheelOffset")
        self.assertIn(".accessibilityLabel(Text(name.text(lang)))", wheel)
        self.assertIn(".accessibilityValue(Text(label(selection)))", wheel)
        memory = part(self.page, "private func memory(", "private func yearsLabel(")
        self.assertIn('Text("\\(L04Copy.viewRoute.text(lang)), \\(title.text(lang))")', memory)


class AlbumReads(unittest.TestCase):
    def test_the_wall_and_the_pile_follow_the_account(self) -> None:
        for name, read in (("AlbumBadges", "await data.l05Badges()"), ("AlbumObjects", "await data.l05Objects(category: filter)")):
            with self.subTest(name):
                page = read_page(name)
                self.assertIn(".onChange(of: accountEpoch) { _, _ in\n            forget()\n            Task { await load() }", page)
                after = page.split(read, 1)[1]
                fence = after.index("epoch == accountEpoch, !Task.isCancelled else { return }")
                self.assertLess(fence, after.index("case .loaded("))
                self.assertIn("load(refreshing: L05AlbRead.keeps(state, read:", page)

    def test_a_rename_is_not_cut_off_by_closing_the_sheet(self) -> None:
        sheet = part(read_page("AlbumObjects"), "struct RenameSheet: View", "fileprivate enum ObjectSheet")
        self.assertIn("if L05JourneyLive.data == nil { saveTask?.cancel() }", sheet)
        self.assertEqual(sheet.count("if run.onScreen {"), 3)
        self.assertIn("onLate: onToast)", read_page("AlbumObjects"))


if __name__ == "__main__":
    unittest.main()
