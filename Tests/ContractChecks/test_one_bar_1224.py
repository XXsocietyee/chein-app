"""One bar per page (batch 29: the title and a control stood on a second row under the system bar).

A page opened from a tab or a lane is a system push: the bar shows the back. A row that a page draws itself (back,
title, control) goes through `CheinPageRow`, stands in the toolbar, or is drawn only without a push. This walks every
drawn back button in CheinUI; a new one outside those three ways fails here.
"""
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI" / "Sources"
BACK = re.compile(r"(?<!struct )\bCheinBackButton\s*(\{|\()")
GUARD = re.compile(r"if [^\n]*![\w.]*([pP]ushed|[sS]ystemBack|hasSystemBack)\b|ToolbarItem\(|CheinPageRow\b|\} row: \{")
ROW_VIA = {"navRow", "drawn", "row", "hud", "nav"}  # rows a page hands to CheinPageRow or guards at the call

# Rows still drawn without one of the three ways: a page that is never pushed, floats its back alone over a picture or a
# map, or hides the back by `cheinSystemBack` with nothing else in the row. Lower only.
ALLOWED = {
    "L01Frame/ImpactSafety.swift": 2,
    "L01Frame/L01Login.swift": 3,
    "L01Frame/L01LoginForms.swift": 1,
    "L01Frame/Onboarding.swift": 1,
    "L03RoamLive/L03Chrome.swift": 1,
    "L03RoamLive/RoamMapView.swift": 1,
    "L03RoamLive/RoamNearbyView.swift": 1,
    "L03RoamLive/RoamWalkLiveView.swift": 2,
    "L04Passport/L04Chrome.swift": 1,
    "L05Journey/Flow.swift": 1,
    "L07Discord/Catalog.swift": 1,
    "L10Teams/L10PickupTeams.swift": 1,
    "L10Teams/MyTeamsView.swift": 1,
    "L10Teams/Support.swift": 1,
    "L19Games/L19Chrome.swift": 2,
    "L19Games/L19FinishRecord.swift": 1,
    "L19Games/L19LivePlayGate.swift": 1,
    "L20Play/Arrive.swift": 1,
    "L20Play/Explore.swift": 1,
}


def loose():
    found = Counter()
    for path in sorted(SOURCES.rglob("*.swift")):
        lines = path.read_text(encoding="utf-8").split("\n")
        for index, line in enumerate(lines):
            if not BACK.search(line) or line.strip().startswith(("//", "///")):
                continue
            before = "\n".join(lines[max(0, index - 8):index + 1])
            owner = next((m.group(1) for back in range(index, -1, -1)
                          if (m := re.search(r"\bvar (\w+): some View|\bfunc (\w+)\(", lines[back]))), None)
            if GUARD.search(before) or owner in ROW_VIA:
                continue
            found[str(path.relative_to(SOURCES))] += 1
    return dict(found)


def source(name):
    return (SOURCES / name).read_text(encoding="utf-8")


class OneBar(unittest.TestCase):
    def test_no_new_row_under_the_system_bar(self):
        found = loose()
        more = {name: count for name, count in found.items() if count > ALLOWED.get(name, 0)}
        self.assertEqual(more, {}, "Draw the row with CheinPageRow (CheinDesign/CheinSystemBar.swift)")

    def test_every_use_of_a_drawn_nav_is_guarded(self):
        # `nav` always draws its back in these files, so each place that shows it asks for the system back first.
        for name in ("L18Publish/ARModelImportScreen.swift", "L18Publish/PublishTemplateScreen.swift"):
            uses = [line.strip() for line in source(name).split("\n")
                    if re.search(r"(?<![.\w])nav(?![\w:(])", line) and not line.strip().startswith("//")]
            self.assertTrue(uses, name)
            for line in uses:
                self.assertTrue(line.startswith("if !hasSystemBack { nav"), f"{name}: {line}")

    def test_the_row_moves_into_the_bar_on_a_push(self):
        kit = source("CheinDesign/CheinSystemBar.swift")
        self.assertIn("if pushed || inBar { bar } else { row() }", kit)
        self.assertIn("if showsTrailing, Trailing.self != EmptyView.self", kit)

    def test_the_pages_of_batch_29_use_it(self):
        for name in ("L14Wallet/L14Sheets.swift", "L19Games/L19ThemePicker.swift", "L19Games/L19ThemeEditor.swift",
                     "L19Games/L19Xmas.swift", "L19Games/L19Chrome.swift", "L19Games/L19LivePlayParts.swift",
                     "L19Games/L19FinishRecord.swift", "L06Messages/PostViews.swift"):
            self.assertIn("CheinPageRow", source(name), name)

    def test_search_results_draws_no_second_back(self):
        self.assertIn("if !pushed && !hostPushed {", source("L02Discover/L02SRParts.swift").split("struct L02SRNavBar", 1)[1][:400])

    def test_the_chapter_cover_owns_the_stack_not_the_page(self):
        page, cover = source("L19Games/L19ChapterPage.swift").split("struct L19ChapterCover", 1)
        self.assertNotIn(".cheinOwnsNavigation()", page)
        self.assertIn(".cheinOwnsNavigation()", cover)


class OneWayOutTests(unittest.TestCase):
    """Pictures of 29, part 5: the system back AND the page's own close on the code page and the stamp camera."""

    def test_the_close_steps_aside_for_the_system_back(self):
        for name in ("L04Passport/CityCodePage.swift", "L04Passport/L04CityCodeData.swift"):
            text = (SOURCES / name).read_text(encoding="utf-8")
            self.assertIn("{ if !hasSystemBack { close } }", text, name)
            self.assertNotIn("{ close }\n", text, name)
        camera = (SOURCES / "L05Journey/AlbumStamps.swift").read_text(encoding="utf-8").split("struct StampCameraPage")[1]
        self.assertRegex(camera, r"if !hasSystemBack \{\s+CheinGlassClose")
        self.assertEqual(camera.count("CheinGlassClose"), 1)


class WholeLineTests(unittest.TestCase):
    """QA-473: words in the bar stand on one line (城瘾小助手 stood in three, 完成 in two)."""

    def test_bar_words_ask_for_their_whole_line(self):
        whole = ".fixedSize(horizontal: true, vertical: false)"
        chat = (SOURCES / "L06Messages/ChatView.swift").read_text(encoding="utf-8")
        self.assertIn(whole, chat.split("var barTitle: some View {")[1].split("else if kind == .room")[0])
        # Pictures of 30, part 2: the room's name was cut to one character for the same reason.
        self.assertIn("{ roomTitle }", chat.split("var barTitle: some View {")[1].split("\n    }\n")[0].split("L06ChatBarLine(limit:")[1])
        admin = (SOURCES / "L06Messages/ChannelAdmin.swift").read_text(encoding="utf-8")
        self.assertIn(whole, admin.split("var navCreate: some View {")[1].split(".background(")[0])
        publish = (SOURCES / "L18Publish/Chrome.swift").read_text(encoding="utf-8")
        self.assertIn(whole, publish.split("struct L18ConfirmLabel: View {")[1].split("\n}\n")[0])
        kit = (SOURCES / "CheinDesign/CheinSystemBar.swift").read_text(encoding="utf-8")
        self.assertIn(".lineLimit(1)", kit.split("placement: .principal")[1].split(".accessibilityElement")[0])


if __name__ == "__main__":
    unittest.main()
