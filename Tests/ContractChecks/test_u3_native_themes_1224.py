"""ui-3 native behaviour, themes (batch 28): L17 themes, templates and guide pages.

Rows refer to handoff/review-1222/native-behaviour-ui3b-1224.md. One test per repaired row; each fails when
that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L17 = "CheinUI/Sources/L17Topics/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class PushedPageHasNoOwnEdgeStrip(unittest.TestCase):
    """1: a pushed L17 page leaves the left edge to the system back."""

    def test_strip_is_off_on_a_pushed_page(self):
        host = between(read(L17 + "Chrome.swift"), "struct L17Host<Content: View>: View {", "private func edgeSwipe(")
        self.assertIn("@Environment(\\.cheinPushedPage) private var pushed", host)
        strip = host.index(".gesture(edgeSwipe(")
        guard = host.rindex("if !pushed && (", 0, strip)
        self.assertLess(guard, strip)


# (page, file, struct start, next struct start)
REFRESH_PAGES = (
    ("info-guide", "Info.swift", "struct L17InfoGuide: View {", "struct L17InfoDocGroup: View {"),
    ("info-detail", "Info.swift", "struct L17InfoDetail: View {", "/// proto `ifd.nav`"),
    ("template-detail", "Templates.swift", "struct L17TemplateDetail: View {", "struct L17PreviewSheet: View {"),
    ("topic-preview", "TemplatesFidPreview.swift", "struct L17TopicPreview: View {", "/// proto zzz-r2-1219f-a.js topic-preview"),
    ("topic-template-detail", "Templates.swift", "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {"),
    ("topic-detail", "Topics.swift", "struct L17TopicDetail: View {", "struct L17BuySheet: View {"),
    ("topic-tickets", "Topics.swift", "struct L17TopicTickets: View {", "@ViewBuilder private var ticketContent: some View {"),
    ("my-templates", "MyTemplates.swift", "struct L17MyTemplates: View {", "private static func status("),
)

# ui-3 rule for every pull to refresh in the app (PR #1087 review): one wording, nothing after a refresh that worked.
REFRESH_FAILED = 'session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again"))'


class PullToRefresh(unittest.TestCase):
    """32: each live L17 server page re-reads on a pull, keeps what it shows, and says 刷新失败，请重试 when the read fails."""

    def page(self, rel, start, end):
        return between(read(L17 + rel), start, end)

    def test_every_page_awaits_its_read_on_a_pull(self):
        for name, rel, start, end in REFRESH_PAGES:
            with self.subTest(page=name):
                page = self.page(rel, start, end)
                pull = between(page, ".refreshable {", "\n        }")
                self.assertRegex(pull, r"await (load|loadLive|loadMine|refresh)\(")
                self.assertNotIn("已刷新", page)
                self.assertNotIn("isLoading = true", pull)

    def test_failed_pull_says_couldnt_refresh(self):
        for name, rel, start, end in REFRESH_PAGES:
            with self.subTest(page=name):
                page = self.page(rel, start, end)
                self.assertIn(REFRESH_FAILED, page)
                self.assertNotIn('session.report(L17Copy("加载失败"', page)

    def test_template_detail_reports_only_a_failed_read(self):
        page = self.page("Templates.swift", "struct L17TemplateDetail: View {", "struct L17PreviewSheet: View {")
        load = between(page, "@discardableResult\n    private func loadLive() async -> Bool {", "nonisolated static func failedPhase(")
        self.assertIn("if case .failed = answer { return false }", load)
        self.assertEqual(load.count("return false"), 1)
        self.assertIn("case .loading:\n            return true", load)
        pull = between(page, ".refreshable {", "\n        }")
        self.assertIn('if !(await loadLive()), !Task.isCancelled, livePhase == "normal" { ' + REFRESH_FAILED + ' }', pull)
        # #1072's read on every state change stays.
        self.assertIn(".task(id: session.pageState) { await loadLive() }", page)

    def test_sheets_do_not_inherit_the_pull(self):
        for name, rel, start, end in REFRESH_PAGES:
            page = self.page(rel, start, end)
            if name == "topic-detail":
                continue  # the pull is on the page's own scroll view, see test_chapter_cards_do_not_inherit_the_pull
            pull = page.index(".refreshable {")
            for chrome in (".l17Chrome($session)", ".sheet(item: $selfPlay", ".l17BottomBar("):
                if chrome in page:
                    with self.subTest(page=name, modifier=chrome):
                        self.assertLess(pull, page.index(chrome))

    def test_chapter_cards_do_not_inherit_the_pull(self):
        # topic-detail: on the ScrollView inside `content`, before the dock, the overlays (chapter card) and the sheets.
        detail = self.page("Topics.swift", "struct L17TopicDetail: View {", "struct L17BuySheet: View {")
        body = between(detail, "    var body: some View {", "    // MARK: content")
        self.assertNotIn(".refreshable", body)
        content = between(detail, "    private var content: some View {", "    private var tabBinding: Binding<Int> {")
        pull = content.index(".refreshable {")
        self.assertLess(content.index("ScrollView {"), pull)
        self.assertLess(pull, content.index(".l17BottomBar("))
        self.assertLess(pull, content.index(".overlay { overlays }"))
        # topic-template-detail and topic-preview: on the page inside the ZStack, never on the group around the card.
        for rel, start, end, view in (
            ("Templates.swift", "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {", "content"),
            ("TemplatesFidPreview.swift", "struct L17TopicPreview: View {", "private var page: some View {", "page"),
        ):
            with self.subTest(page=start):
                page = between(read(L17 + rel), start, end)
                self.assertEqual(page.count(".refreshable {"), 1)
                self.assertIn("ZStack {\n                    " + view + "\n", page)
                block = between(page, "ZStack {\n                    " + view + "\n", "L17TplFlipCard(")
                self.assertIn(".refreshable {", block)

    def test_a_cancelled_pull_says_nothing(self):
        for name, rel, start, end in REFRESH_PAGES:
            with self.subTest(page=name):
                page = self.page(rel, start, end)
                for m in re.finditer(re.escape(REFRESH_FAILED), page):
                    line = page[page.rindex("\n", 0, m.start()):m.start()]
                    self.assertIn("!Task.isCancelled", line)
        shelf = read(L17 + "TemplatesFidShelf.swift")
        self.assertIn("let cancelled = Task.isCancelled", shelf)
        self.assertIn("} else if !cancelled {", shelf)

    def test_a_pull_keeps_the_shown_rows(self):
        guide = self.page("Info.swift", "struct L17InfoGuide: View {", "struct L17InfoDocGroup: View {")
        self.assertIn('if !refresh { gamesPhase = "loading" }', guide)
        self.assertIn('if !refresh { docsPhase = "loading" }', guide)
        self.assertIn('if !refresh { gamesPhase = "error" }', guide)
        detail = self.page("Info.swift", "struct L17InfoDetail: View {", "/// proto `ifd.nav`")
        self.assertIn("if refresh || L17LiveCache.docs == nil {", detail)
        self.assertIn('if !refresh { livePhase = "error" }', detail)
        tickets = self.page("Topics.swift", "struct L17TopicTickets: View {", "@ViewBuilder private var ticketContent")
        self.assertIn('if !refresh && L17LiveCache.topicOrder.isEmpty { livePhase = "loading" }', tickets)
        theme = between(read(L17 + "L17TopicsData.swift"), "static func readTheme(", "static func month(")
        self.assertIn('return (L17LiveCache.themeDetails[key] == nil ? "error" : "normal", false)', theme)


class ReadingSizeNeverShrinksText(unittest.TestCase):
    """18: the lane's reading size only enlarges the system text size; at AX5 the page stays at AX5."""

    def test_no_page_sets_the_reading_size_alone(self):
        for name in sorted(os.listdir(os.path.join(ROOT, L17))):
            if not name.endswith(".swift"):
                continue
            with self.subTest(file=name):
                self.assertNotRegex(read(L17 + name), r"environment\(\\\.dynamicTypeSize,\s*reading\.size\)")

    def test_topic_template_and_text_size_sheet_take_the_larger(self):
        tpl = between(read(L17 + "Templates.swift"), "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {")
        self.assertIn(".environment(\\.dynamicTypeSize, max(typeSize, reading.size))", tpl)
        sheet = between(read(L17 + "Topics.swift"), "struct L17TextSizeSheet: View {", "struct L17CharacterCard: View {")
        self.assertIn(".environment(\\.dynamicTypeSize, max(typeSize, reading.size))", sheet)


def tickets_page():
    return between(read(L17 + "Topics.swift"), "struct L17TopicTickets: View {", "struct L17TicketCard: Identifiable {")


class TicketPlaceTagWraps(unittest.TestCase):
    """19: at accessibility sizes the topic-tickets place tag sits under the name and wraps."""

    def test_name_and_place_stack(self):
        page = tickets_page()
        head = between(page, "private var ticketHead: AnyLayout {", "\n    }")
        self.assertIn("typeSize.isAccessibilitySize", head)
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", head)
        self.assertIn("AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))", head)
        row = between(page, "ticketHead {", "`TTK` tickets without copy")
        self.assertIn("Text(topic.place.text(lang))", row)
        place = row[row.index("Text(topic.place.text(lang))"):]
        self.assertNotIn(".fixedSize()", place)
        self.assertIn(".fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)", place)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", place)


class KeyValueRowsStack(unittest.TestCase):
    """20: key/value rows and live session rows put the value under the label at accessibility sizes."""

    def test_template_kv_stacks(self):
        kv = between(read(L17 + "TemplatesFidKit.swift"), "struct L17TplKV: View {", "\n}\n")
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", kv)
        self.assertIn("typeSize.isAccessibilitySize", kv)
        self.assertIn("layout {", kv)
        self.assertNotIn("HStack(alignment: .firstTextBaseline, spacing: 16) {", kv)
        self.assertIn("if !typeSize.isAccessibilitySize { Spacer(minLength: 12) }", kv)
        self.assertNotIn("lineLimit", kv)

    def test_live_session_row_stacks(self):
        sheet = between(read(L17 + "Topics.swift"), "struct L17SessionSheet: View {", "    var body: some View {")
        self.assertIn("@Environment(\\.dynamicTypeSize) private var typeSize", sheet)
        row = between(sheet, "private func liveTicketRow(", ".accessibilityElement(children: .combine)")
        self.assertTrue(row.lstrip().split("\n")[1].strip().startswith("ticketRowLayout {"), row[:200])
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", sheet)
        self.assertNotIn("lineLimit", row)


class SegmentLabelsWrap(unittest.TestCase):
    """21: segment tab labels are one line at the usual sizes and wrap at accessibility sizes."""

    def test_segments_use_one_line_modifier(self):
        for rel, start in (("TemplatesFidKit.swift", "struct L17TplSegment"), ("Topics.swift", "struct L17TdSegment")):
            with self.subTest(segment=start):
                body = between(read(L17 + rel), start, "Capsule()")
                self.assertIn(".l17OneLine()", body)
                self.assertNotIn(".lineLimit(1)", body)


class TitlesWrapAtLargestText(unittest.TestCase):
    """22: shelf card titles, my-template titles and 沿途印章 stop names wrap at accessibility sizes."""

    def assertWraps(self, text, anchor):
        """Every text at `anchor` has its modifiers up to the next view free of `.lineLimit(1)`, and one uses `.l17OneLine()`."""
        starts = [m.start() for m in re.finditer(re.escape(anchor), text)]
        self.assertTrue(starts, anchor)
        wraps = False
        for i in starts:
            lines = text[i + len(anchor):].split("\n")[1:6]
            mods = []
            for line in lines:
                if not line.strip().startswith("."):
                    break
                mods.append(line.strip())
            self.assertNotIn(".lineLimit(1)", mods, anchor)
            wraps = wraps or ".l17OneLine()" in mods
        self.assertTrue(wraps, anchor)

    def test_shelf_titles(self):
        shelf = read(L17 + "TemplatesFidShelf.swift")
        self.assertWraps(shelf, "Text(title.text(lang))\n                    .font(.chein(.body, weight: .semibold))")
        self.assertWraps(shelf, "L17Text(theme.title, style: .subhead, weight: .semibold)")
        self.assertWraps(shelf, "L17Text(game.title, style: .subhead, weight: .semibold)")
        self.assertWraps(shelf, "L17Text(game.title, style: .subhead, weight: .medium)")

    def test_my_template_title(self):
        self.assertWraps(read(L17 + "MyTemplates.swift"), "Text(row.title.text(lang))")

    def test_stamp_stop_names(self):
        topics = read(L17 + "Topics.swift")
        self.assertWraps(topics, "Text(node.name.text(lang))\n                                .font(.chein(.caption))")


class HeroStatsStack(unittest.TestCase):
    """23: the topic-detail hero stats (站点 / 公里 / 时长) stack at accessibility sizes, uncut."""

    def test_stats_stack_and_wrap(self):
        stats = between(read(L17 + "Topics.swift"), "private var bigStats: some View {", "// MARK: club meetup")
        self.assertIn("let stacked = largeType", stats)
        self.assertIn("private var largeType: Bool { max(typeSize, reading.size).isAccessibilitySize }", read(L17 + "Topics.swift"))
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", stats)
        self.assertIn("let columns = stacked ? items.count : max(items.count, 3)", stats)
        self.assertIn("layout {", stats)
        self.assertNotIn("HStack(alignment: .top, spacing: 12) {", stats)
        self.assertNotIn(".lineLimit(1)", stats)
        self.assertIn(".lineLimit(stacked ? nil : 1)", stats)


class RefreshKeepsChoicesById(unittest.TestCase):
    """32 (review rule 2): what is chosen on a refreshed page is kept by id; a chosen id that is gone chooses nothing."""

    def test_open_ticket_is_an_id(self):
        page = tickets_page()
        self.assertIn("@State private var open: String?", page)
        self.assertNotIn("@State private var open: Int?", page)
        self.assertIn("open.map { $0 == topic.id }", page)
        self.assertIn("open = on ? nil : topic.id", page)
        self.assertIn("open = cards.indices.contains(at) ? cards[at].id : nil", page)

    def test_chapter_cards_are_ids(self):
        for rel, start, end in (
            ("Templates.swift", "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {"),
            ("TemplatesFidPreview.swift", "struct L17TopicPreview: View {", "private var page: some View {"),
        ):
            with self.subTest(page=start):
                page = between(read(L17 + rel), start, end)
                self.assertIn("@State private var flip: String?", page)
                self.assertIn("L17Data.chapters.firstIndex(where: { $0.id == id })", page)
                self.assertIn("index: flipIndex,", page)
                self.assertNotIn("flip = index", page)
        request = between(read(L17 + "TopicsFidKit.swift"), "struct L17TdFlipRequest", "\n}\n")
        self.assertIn("let chapterID: String", request)
        self.assertNotIn("let index: Int", request)
        detail = read(L17 + "Topics.swift")
        self.assertIn("L17Data.chapters.firstIndex(where: { $0.id == flip.chapterID })", detail)


if __name__ == "__main__":
    unittest.main()
