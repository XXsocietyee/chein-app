"""ui-3 native passes (batch 28): passes, points, invoices, withdrawals.

Rows of handoff/review-1222/native-behaviour-ui3b-1224.md. One test per repaired row;
each fails when that fault comes back.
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


L12 = "CheinUI/Sources/L12Passes/"
L14 = "CheinUI/Sources/L14Wallet/"


class Row02WithdrawSupportIsOneSheet(unittest.TestCase):
    """2: 提现详情 › 对提现有疑问 closes the detail before 联系客服 opens (no sheet on a sheet)."""

    def test_question_button_replaces_the_detail(self):
        sheets = read(L14 + "L14Sheets.swift")
        withdrawal = between(sheets, "private func withdrawal(", "private func supportRow(")
        self.assertIn("session.replaceSheets(with: .support)", withdrawal)
        self.assertNotIn("session.present(.support)", withdrawal)

    def test_replace_closes_before_presenting(self):
        model = read(L14 + "L14Model.swift")
        body = between(model, "func replaceSheets(with next: L14Sheet) {", "func closeSheet(")
        self.assertLess(body.index("dismissSheets()"), body.index("self.present(next)"))
        self.assertIn("self.sheet == nil, self.sheetBehind.isEmpty", body)
        self.assertNotIn("sheetBehind.append", body)


class Row27PassPagesPullToRefresh(unittest.TestCase):
    """27: market, order, membership, library and participation detail refresh on a pull and keep what is shown."""

    PAGES = {
        "MarketScreen.swift": "loadLive(quiet: true)",
        "OrderScreen.swift": "loadLive(quiet: true)",
        "MembershipScreen.swift": "loadLive(quiet: true)",
        "LibraryScreen.swift": "loadLive(quiet: true)",
        "ParticipationDetailScreen.swift": "loadLive()",
    }

    def test_each_page_awaits_its_read_on_a_pull(self):
        for name, call in self.PAGES.items():
            text = read(L12 + name)
            self.assertIn(".refreshable { await pull() }", text, name)
            pull = between(text, "private func pull() async {", "\n    }\n")
            self.assertIn("let read = await " + call, pull, name)
            self.assertIn("if !read, live != \"error\" { session.report(L12Copy.refreshFailed, lang: lang, haptic: .error) }", pull, name)

    def test_a_failed_quiet_read_keeps_the_page(self):
        for name in ("MarketScreen.swift", "MembershipScreen.swift", "LibraryScreen.swift"):
            text = read(L12 + name)
            # The library keeps the server's refusal sentence, so its case binds the message.
            start = "case .failed(let message):" if "case .failed(let message):" in text else "case .failed:"
            failed = between(text, start, "case .loading:")
            self.assertIn("if !(quiet && feed != nil) {", failed, name)
            self.assertIn("live = \"error\"", failed, name)
            self.assertIn("return false", failed, name)
        library = read(L12 + "LibraryScreen.swift")
        self.assertIn("if !quiet { live = \"loading\" }", library)

    def test_refresh_is_on_the_scroll_view_not_in_a_lazy_stack(self):
        for name in self.PAGES:
            text = read(L12 + name)
            i = text.index(".refreshable { await pull() }")
            self.assertNotIn("Lazy", text[max(0, i - 200):i], name)

    def test_a_stale_or_cancelled_read_says_nothing(self):
        library = read(L12 + "LibraryScreen.swift")
        load = between(library, "private func loadLive(quiet: Bool = false) async -> Bool {", "private func pull() async {")
        self.assertIn("let kind = libraryKind", load)
        after = load[load.index("await data.library(kind: kind)"):]
        self.assertLess(after.index("guard kind == libraryKind else { return true }"), after.index("switch result {"))
        for name, call in (("MarketScreen.swift", "await data.market()"), ("MembershipScreen.swift", "await data.membership()")):
            load = read(L12 + name)
            after = load[load.index(call):]
            self.assertLess(after.index("guard !Task.isCancelled else { return true }"), after.index("switch result {"), name)


class Row31WalletPullToRefresh(unittest.TestCase):
    """31: the live wallet server pages refresh on a pull; a failed pull keeps the rows and says 加载失败."""

    def setUp(self):
        self.live = read(L14 + "L14Live.swift")
        self.chrome = read(L14 + "L14Chrome.swift")

    def test_page_scroll_view_refreshes(self):
        page = between(self.chrome, "struct L14Page<Content: View, Footer: View>: View {", "struct L14PullToRefresh")
        self.assertIn(".modifier(L14PullToRefresh(session: session))", page)
        pull = between(self.chrome, "struct L14PullToRefresh: ViewModifier {", "struct L14Footer")
        self.assertIn("if session.l14Pulls {", pull)
        self.assertIn("content.refreshable { await session.livePull() }", pull)

    def test_the_six_server_pages_and_no_form(self):
        pages = between(self.live, "static let l14PullPages: Set<String> = [", "]")
        for page in ("invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "points-history", "withdraw-history"):
            self.assertIn('"%s"' % page, pages)
        self.assertNotIn("invoice-title-edit", pages)
        self.assertIn("live != nil && !isPeek && Self.l14PullPages.contains(route.pageID)", self.live)
        pull = between(self.live, "func livePull() async {", "\n    }\n")
        self.assertIn("await liveLoad(pulled: true)", pull)
        self.assertNotIn("manual: true", pull)

    def test_failed_pull_keeps_rows(self):
        load = between(self.live, "func liveLoad(manual: Bool = false, pulled: Bool = false) async {", "private func l14QuietOverview")
        self.assertNotIn("l14Settle(l14FailureState(message))", load)
        self.assertEqual(load.count("l14Failed(message, pulled: pulled)"), 4)
        failed = between(self.live, "private func l14Failed(_ message: String, pulled: Bool) {", "\n    }\n")
        self.assertIn('if pulled, state != "signed-out", Self.l14ShownStates.contains(route.state) {', failed)
        self.assertLess(failed.index("say(L14Copy.refreshFailed, .error)"), failed.index("l14Settle(state)"))
        self.assertIn('Self.l14ShownStates', failed)


class Row26TitleEditKeyboard(unittest.TestCase):
    """26: invoice-title-edit drops the keyboard on a drag; return moves 名称 › 税号; the last live field says Done."""

    def setUp(self):
        self.page = read(L14 + "L14Invoices.swift")

    def test_drag_drops_the_keyboard(self):
        page = between(read(L14 + "L14Chrome.swift"), "struct L14Page<Content: View, Footer: View>: View {", "struct L14PullToRefresh")
        self.assertIn(".scrollDismissesKeyboard(.interactively)", page)

    def test_name_return_moves_to_tax(self):
        form = between(self.page, "struct L14TitleEdit", "private func setTax(") if "struct L14TitleEdit" in self.page else self.page
        name = between(form, "session.t(company ? L14Copy.name : L14Copy.personName),", "CheinTextField(")
        self.assertIn("submitLabel: nameIsLast ? .done : .next,", name)
        self.assertIn("focus: $nameFocus,", name)
        self.assertIn("taxFocus = true", name)
        self.assertIn("private var nameIsLast: Bool { !company && session.isLive }", self.page)

    def test_tax_is_done_when_email_is_hidden(self):
        tax = between(self.page, "session.t(L14Copy.taxID),\n", ".transition(")
        self.assertIn("submitLabel: session.isLive ? .done : .next,", tax)
        self.assertIn("focus: $taxFocus,", tax)
        self.assertIn("@FocusState private var taxFocus: Bool", self.page)


class Row05SegmentWholeLabels(unittest.TestCase):
    """5: at accessibility sizes the pass segments show whole labels, in a sideways scroller when needed."""

    def test_accessibility_sizes_use_whole_labels(self):
        seg = between(read(L12 + "Chrome.swift"), "struct L12Segment: View {", "struct L12Cell: View {")
        body = between(seg, "var body: some View {", "private func track(whole: Bool)")
        self.assertIn("if typeSize.isAccessibilitySize {", body)
        self.assertIn("ViewThatFits(in: .horizontal) {", body)
        self.assertIn("ScrollView(.horizontal, showsIndicators: false) { track(whole: true) }", body)
        self.assertIn("track(whole: false)", body)
        track = seg[seg.index("private func track(whole: Bool)"):]
        self.assertIn(".minimumScaleFactor(whole ? 1 : 0.75)", track)
        self.assertIn(".fixedSize(horizontal: whole, vertical: false)", track)


class Row06TintedPillWraps(unittest.TestCase):
    """6: the tinted pill under empty, error and signed-out states wraps whole at accessibility sizes."""

    def test_pill_has_no_line_limit_at_accessibility_sizes(self):
        paper = read(L12 + "L12Paper.swift")
        style = between(paper, "struct L12TintedPillStyle: ButtonStyle {", "\n}\n")
        self.assertIn(".modifier(L12TintedPillLines())", style)
        self.assertNotIn(".lineLimit(1)", style)
        lines = between(paper, "private struct L12TintedPillLines: ViewModifier {", "\n}\n")
        self.assertIn("if typeSize.isAccessibilitySize {", lines)
        self.assertIn(".lineLimit(nil)", lines)
        self.assertIn(".multilineTextAlignment(.center)", lines)
        self.assertIn("content.lineLimit(1)", lines)


class Row07StatTilesStack(unittest.TestCase):
    """7: the market stat tiles stack at accessibility sizes and show the whole value."""

    def test_tiles_stack_and_values_are_whole(self):
        stats = between(read(L12 + "L12Paper.swift"), "struct L12PaperStats: View {", "\n}\n")
        self.assertIn("private var stacked: Bool { typeSize.isAccessibilitySize }", stats)
        self.assertIn("stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))", stats)
        self.assertIn(".lineLimit(stacked ? nil : 1)", stats)
        self.assertIn(".minimumScaleFactor(stacked ? 1 : 0.7)", stats)
        self.assertNotIn("HStack(alignment: .top, spacing: 12) {", stats)


class Row08RecordRowsWhole(unittest.TestCase):
    """8: participation-list rows show the whole name and `type · date` at accessibility sizes."""

    def test_row_limits_drop_at_accessibility_sizes(self):
        page = read(L12 + "ParticipationListScreen.swift")
        row = between(page, "private func row(_ record: L12Record, divider: Bool) -> some View {", "CheinStatusDot(")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)", row)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", row)
        self.assertEqual(row.count(".fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)"), 2)
        self.assertNotIn(".lineLimit(2)", row)
        self.assertNotIn(".lineLimit(1)", row)


class Row09PlanPriceUnderName(unittest.TestCase):
    """9: the Apple plan row puts the price under the name at accessibility sizes."""

    def test_price_moves_under_the_name(self):
        picker = between(read(L12 + "PassShop.swift"), "struct L12PassPlanPicker: View {", "struct L12PassShopDock: View {")
        row = between(picker, "private func row(_ plan: L12PassPlan, divider: Bool) -> some View {", ".buttonStyle(")
        self.assertIn("if typeSize.isAccessibilitySize { price(plan) }", row)
        self.assertIn("if !typeSize.isAccessibilitySize {", row)
        self.assertLess(row.index("if typeSize.isAccessibilitySize { price(plan) }"), row.index(".multilineTextAlignment(.leading)"))
        self.assertEqual(row.count("Text(verbatim: plan.price)"), 0)
        self.assertIn("Text(verbatim: plan.price)", picker)


class Row10LibraryOneColumn(unittest.TestCase):
    """10: the theme grid is one column at accessibility sizes, with whole titles and detail."""

    def test_one_column_and_whole_text(self):
        page = read(L12 + "LibraryScreen.swift")
        self.assertIn("count: typeSize.isAccessibilitySize ? 1 : 2)", page)
        card = between(page, "private func card(_ theme: L12Theme) -> some View {", "enum L12PassMetric {")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)", card)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", card)
        self.assertNotIn(".lineLimit(2)", card)
        self.assertNotIn(".lineLimit(1)", card)


class Row16KeyValueStacks(unittest.TestCase):
    """16: wallet label / value rows stack at accessibility sizes (开票金额, 积分详情, 提现详情)."""

    def test_kv_row_switches_layout(self):
        kv = between(read(L14 + "L14Chrome.swift"), "struct L14KV: View {", "struct L14EndNote: View {")
        self.assertIn("let stacked = typeSize.isAccessibilitySize", kv)
        self.assertIn("? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))", kv)
        self.assertIn(": AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))", kv)
        self.assertIn(".multilineTextAlignment(stacked ? .leading : .trailing)", kv)
        self.assertIn(".frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)", kv)
        self.assertNotIn("lineLimit", kv)


class Row17WalletRowsStack(unittest.TestCase):
    """17: wallet list rows put the amount / status under the title at accessibility sizes."""

    def test_l14_row_stacks(self):
        rows = read(L14 + "L14Rows.swift")
        row = between(rows, "private var row: some View {", "extension L14Row where Value == EmptyView {")
        self.assertIn("let stacked = typeSize.isAccessibilitySize", row)
        self.assertIn("? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))", row)
        self.assertIn(": AnyLayout(HStackLayout(alignment: .center, spacing: 14))", row)
        inner = between(row, "text {", "if chevron, action != nil {")
        self.assertIn("value", inner)
        column = between(rows, "struct L14ValueColumn: View {", "extension L14Tone {")
        self.assertIn("VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4)", column)

    def test_invoice_apply_order_rows_stack(self):
        page = read(L14 + "L14Invoices.swift")
        self.assertIn("private var orderText: AnyLayout {", page)
        block = between(page, "private func groupBlock(_ group: L14ApplyGroup) -> some View {", "private func selectAll(")
        inner = between(block, "orderText {", ".opacity(group.blocked ? 0.45 : 1)")
        self.assertIn("Text(session.t(row.name))", inner)
        self.assertIn("Text(L14Money.trim(row.amount))", inner)


class RefreshFailedWording(unittest.TestCase):
    """Owner rule (PR #1085): a failed refresh says 刷新失败，请重试 / Couldn't refresh. Try again, on every page."""

    WORDS = 'CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")'

    def test_both_lanes_use_the_one_line(self):
        self.assertIn("static let refreshFailed = " + self.WORDS, read(L12 + "Copy.swift"))
        self.assertIn("static let refreshFailed = " + self.WORDS, read(L14 + "L14Copy.swift"))
        self.assertNotIn("显示的是上次结果", read(L14 + "L14Copy.swift"))
        self.assertNotIn("l14NotLoaded", read(L14 + "L14Live.swift"))


if __name__ == "__main__":
    unittest.main()
