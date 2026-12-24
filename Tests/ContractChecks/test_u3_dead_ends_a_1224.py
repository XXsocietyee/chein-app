"""ui-3 dead ends A (batch 28): live template and pass pages show only what the server sent.

One test per repaired row; each fails when that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


L17 = "CheinUI/Sources/L17Topics/"
L12 = "CheinUI/Sources/L12Passes/"


class TemplateDetailLiveSections(unittest.TestCase):
    """L17-2: a live template draws no sections generated from its title, and no 节点预览."""

    def setUp(self):
        full = read(L17 + "Templates.swift")
        self.page = between(full, "struct L17TemplateDetail: View {", "struct L17PreviewSheet: View {")

    def test_live_detail_is_the_server_read(self):
        self.assertIn("guard L17Live.isLive else { return L17Data.detail(of: game) }", self.page)
        self.assertIn("L17LiveCache.gameDetails[gameID] = L17Live.detail(value)", self.page)
        live = between(read(L17 + "L17TopicsData.swift"), "nonisolated static func detail(_ live: L17LiveGame)", "nonisolated static func game(")
        self.assertNotIn("L17Data.", live)
        self.assertIn("clean(live.rules)", live)

    def test_empty_sections_are_not_drawn(self):
        self.assertIn("if !verifyRows.isEmpty {", self.page)
        self.assertIn("if !supplies.isEmpty {", self.page)
        self.assertIn("if !detail.rules.isEmpty {", self.page)
        self.assertIn("if !detail.scenes.isEmpty {", self.page)
        self.assertIn("if !detail.methodName.zh.isEmpty { rows.append((L17Copy(\"核验方式\"", self.page)

    def test_preview_row_is_sample_only(self):
        caps = between(self.page, "private var capabilities: some View {", "private func shareLine")
        gate = caps.index("if !L17Live.isLive {")
        self.assertLess(gate, caps.index("L17Copy(\"节点预览\""))
        self.assertIn("if showsCapabilities {", self.page)

    def test_adapter_maps_the_server_fields(self):
        adapter = read("App/CheinDataL17TopicsLive.swift")
        for field in ("row.ruleInstructions", "row.verification", "row.questionName", "row.usageLocation", "row.requiredMaterials"):
            self.assertIn(field, adapter)
        self.assertIn('marks.formUnion(["\\r\\n", "\\r"])', adapter)


class TopicTemplateStopRows(unittest.TestCase):
    """L17-1: a stop without a game id is a plain row; it never opens template-detail with an empty id."""

    def test_stop_without_game_id_opens_nothing(self):
        full = read(L17 + "Templates.swift")
        page = between(full, "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {")
        row = between(page, "L17TplSection(L17Copy(\"站点\", \"Stops\"))", "CheinPaperSeal(")
        self.assertIn("chevron: !stop.gameID.isEmpty", row)
        self.assertIn("action: stop.gameID.isEmpty ? nil : {", row)


if __name__ == "__main__":
    unittest.main()
