"""ui-3, pictures of batch 28, parts 4 to 2: small faults found on the pictures, and what keeps them repaired.

official events: a live page has no ⋯, so the bar draws no empty disc. Search results: the chips stand clear of the
field on the page's own black. My templates and a template: a state is never red. A theme: 已截止 / 本期已售罄 keep the
row height of the states with a link, and the jump to 路线 leaves no gap over 我的门票.
"""
import re
import unittest
from pathlib import Path

SRC = Path(__file__).resolve().parents[2] / "CheinUI" / "Sources"


def read(path):
    return (SRC / path).read_text(encoding="utf-8")


def between(text, start, end):
    head = text.index(start)
    return text[head:text.index(end, head)]


class EmptyDiscTests(unittest.TestCase):
    def test_bar_adds_no_item_without_an_action(self):
        bar = between(read("L02Discover/L02SNKit.swift"), "struct L02SNBar<", "extension View {")
        self.assertEqual(bar.count("if showsTrailing && Trailing.self != EmptyView.self"), 2)

    def test_official_events_say_when_they_have_a_menu(self):
        page = read("L02Discover/TopicActivity.swift")
        body = between(page, 'title: CheinCopy(zh: "官方活动"', "content: {")
        self.assertIn("showsTrailing: L02Live.data == nil", body)
        menu = between(page, "private var moreMenu: some View {", "Menu {")
        # allin7 organizer (3): a live list draws the menu once it has loaded (邀约; 我发布的 only with can-publish).
        self.assertIn("if L02Live.data == nil || liveMenuShown {", menu)
        self.assertIn("private var liveMenuShown: Bool { L02Live.data != nil && liveEvents != nil && liveState == \"normal\" }", page)


class SearchChipsTests(unittest.TestCase):
    def test_strip_is_the_page_colour_and_clear_of_the_field(self):
        strip = between(read("L02Discover/Search.swift"), "private var tabBar: some View {", "// MARK: body")
        self.assertIn(".background(CheinPaper.ground)", strip)
        self.assertNotIn("Material", re.sub(r"//.*", "", strip))
        self.assertIn(".padding(.top, 12)", strip)


class TemplateStateTests(unittest.TestCase):
    def test_no_state_is_red(self):
        rows = read("L17Topics/MyTemplates.swift")
        states = between(rows, "var tone: CheinStatusDot.Tone {", "struct L17MyTplRow")
        self.assertNotIn("destructive", states)
        self.assertIn("CheinStatusDot(status.label.text(lang), tone: status.tone)", rows)
        line = between(read("L17Topics/Templates.swift"), "private var statusLine: some View {", "signedOut")
        self.assertNotIn("CheinColor.destructive", line)
        self.assertIn("diamond: true", line)


class ThemePageTests(unittest.TestCase):
    def setUp(self):
        self.page = read("L17Topics/Topics.swift")

    def test_status_without_a_link_keeps_the_row_height(self):
        line = between(self.page, "} else if let status {", "private struct L17TdStatus {")
        self.assertRegex(line, r"\}\n(\s*//[^\n]*\n)?\s*\.frame\(minHeight: CheinHit\.minimum\)\n\s*\.font\(")

    def test_route_jump_takes_no_height(self):
        jump = between(self.page, 'if state == "route" {', ".allowsHitTesting(false)")
        self.assertIn('.id("route-start")\n', jump)
        self.assertLess(jump.index('.id("route-start")'), jump.index(".frame(height: 0, alignment: .bottom)"))


if __name__ == "__main__":
    unittest.main()
