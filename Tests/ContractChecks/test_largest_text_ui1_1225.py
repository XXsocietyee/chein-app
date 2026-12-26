"""Largest text size, pictures of 31: nothing of ui-1 is cut or covered there (kit field, kit figures, eleven pages)."""
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"


def read(name):
    return (SOURCES / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class LargestText(unittest.TestCase):
    def test_kit_field_value_starts_below_the_grown_label(self):
        kit = read("CheinDesign/CheinFormKit.swift")
        self.assertIn("if typeSize.isAccessibilitySize { return CheinFormMetrics.labelTop + labelLine }", kit)
        self.assertIn(".padding(.top, valueStart)", kit)

    def test_city_stamp_scrolls_and_keeps_its_button(self):
        page = read("L04Passport/CityStampPage.swift")
        self.assertIn("if typeSize.isAccessibilitySize { tallComposer } else { dragComposer }", page)
        tall = part(page, "private var tallComposer", "private var composerTop")
        self.assertIn("ScrollView {", tall)
        self.assertIn("dropButton", part(tall, ".safeAreaInset(edge: .bottom", ".background(backdrop)"))
        self.assertEqual(page.count('guard mode == "normal", !typeSize.isAccessibilitySize else { return }'), 2)

    def test_roam_tools(self):
        self.assertIn("AnyLayout(VStackLayout(spacing: 10))", read("L04Passport/HistoryPage.swift"))
        tools = read("L04Passport/ToolsPages.swift")
        self.assertIn("if !typeSize.isAccessibilitySize { Spacer(minLength: CheinSpace.side) }", tools)
        chips = part(tools, "Text(L04Copy.timeRange.text(lang))", "L04RangeRow(title: L04Copy.start")
        self.assertIn("ScrollView(.horizontal, showsIndicators: false)", chips)

    def test_map_controls_stop_growing(self):
        nearby = read("L03RoamLive/RoamNearbyView.swift")
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", part(nearby, "private var navBar", "private var topRow"))
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.accessibility1)", part(nearby, "private var topRow", "private var activeFilter"))
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", part(nearby, "private func corner(", "private var stripHeader"))
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.large)", part(read("L03RoamLive/L03Map.swift"), "ForEach(L03Data.districts)", ".scaleEffect(fit.scale)"))
        walk = read("L01Frame/L01RoamMapScreen.swift")
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.accessibility1)", part(walk, "private var fogCard", "private func fogStat"))

    def test_place_card_count_stands_under_the_faces(self):
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", read("L03RoamLive/PlaceCardVisitors.swift"))

    def test_journey_pages(self):
        seats = read("L05Journey/JourneySeatsLive.swift")
        self.assertIn("if circle.kind == .me, typeSize.isAccessibilitySize { hostTag }", seats)
        self.assertIn("if circle.kind == .me, !typeSize.isAccessibilitySize {", seats)
        self.assertIn("? [GridItem(.flexible())]", read("L05Journey/JourneyXmas.swift"))
        wall = read("L05Journey/AlbumBadges.swift")
        self.assertIn("if typeSize.isAccessibilitySize { ringTotal }", wall)
        self.assertIn("if !typeSize.isAccessibilitySize { ringTotal }", wall)


if __name__ == "__main__":
    unittest.main()
