"""UI-3 native behaviour, orders lane (12-24): audit B numbers 3, 30, 28, 29, 24, 25, 11-15.

Source guards for CheinUI/Sources/L13Orders: each fails when its fault comes back.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L13 = 'CheinUI/Sources/L13Orders/'


def read(name):
    return (ROOT / (L13 + name)).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class SupportSheetClosesBeforePushTests(unittest.TestCase):
    """No. 3: 投诉建议 / 在线客服 close the 联系客服 sheet before the page is pushed."""

    def test_each_pushing_service_row_closes_the_sheet_first(self):
        rows = body(read('Screen.swift'), 'private var serviceRows: some View', 'private func ruleLine')
        for page in ('session.go("channel-chat"', 'session.go("complaint")'):
            at = rows.index(page)
            opened = rows.rfind('service(L13Copy.', 0, at)
            self.assertIn('session.sheet = nil', rows[opened:at], page)


class ComingBackKeepsTheShownListTests(unittest.TestCase):
    """No. 30: a re-read on coming back never swaps a shown list or order for the skeleton."""

    PAGES = (
        ('OrderListView.swift', 'let shown: Bool = isLive && !session.orders.isEmpty'),
        ('OrderDetailView.swift', 'let shown: Bool = !L13OrderDetailStates.covers(live)'),
        ('TicketViews.swift', 'let shown: Bool = live == "normal" && session.liveTickets != nil'),
        ('CouponViews.swift', 'let shown: Bool = live == "normal" && session.liveCoupons != nil'),
    )

    def test_the_skeleton_only_when_nothing_is_shown(self):
        for name, guard in self.PAGES:
            reload = body(read(name), 'private func reloadLive() async {', '\n    }\n')
            self.assertIn(guard, reload, name)
            for line in reload.splitlines():
                if re.search(r'live = (focus == nil \? )?"loading"', line):
                    self.assertTrue(line.strip().startswith('if !shown') or 'focus' in line, (name, line))
            self.assertNotRegex(reload, r'\n        live = "loading"\n', name)

    def test_a_failed_read_keeps_what_is_shown(self):
        # order-list keeps its own pull behaviour (`partial`, 订单刷新失败); it had pull to refresh before this branch.
        self.assertIn('live = (next == "error" && shown) ? "partial" : next', read('OrderListView.swift'))
        for name in ('OrderDetailView.swift', 'TicketViews.swift', 'CouponViews.swift'):
            reload = body(read(name), 'private func reloadLive() async {', '\n    }\n')
            self.assertIn('if next == "error" && shown {' if name == 'OrderDetailView.swift' else 'if shown && next == "error" {', reload, name)
            self.assertIn('session.toast(L13Copy.refreshFailedRetry, haptic: .error)\n            return', reload, name)
            self.assertNotIn('"stale"', reload, name)


class PullToRefreshServerPagesTests(unittest.TestCase):
    """No. 28: order-detail, ticket-wallet and coupon-wallet pull to refresh; the pull awaits the real read."""

    PAGES = (
        ('OrderDetailView.swift', 'session.l13LoadOrder(data, id: order.id)', 'L13Copy.refreshFailedRetry', 1),
        ('TicketViews.swift', 'session.l13LoadTickets(data)', 'L13Copy.refreshFailedRetry', 2),
        ('CouponViews.swift', 'session.l13LoadCoupons(data)', 'L13Copy.refreshFailedRetry', 1),
    )

    def test_each_page_awaits_its_read_and_keeps_what_is_shown(self):
        for name, load, failed, scrolls in self.PAGES:
            source = read(name)
            self.assertGreaterEqual(source.count('.refreshable { await pullRefresh() }'), scrolls, name)
            pull = body(source, 'private func pullRefresh() async {', '\n    }\n')
            self.assertIn('let next: String = await ' + load, pull, name)
            self.assertNotIn('"loading"', pull, name)
            self.assertIn('session.toast(' + failed, pull, name)
            self.assertLess(pull.index('session.toast('), pull.index('live = next'), name)


class PullToRefreshDetailPagesTests(unittest.TestCase):
    """No. 29: ticket-detail and coupon-detail pull to refresh without the loading reset."""

    def detail(self, name, start, end):
        return body(read(name), start, end)

    def test_ticket_detail_gets_a_new_code_and_reads_the_order_facts(self):
        page = self.detail('TicketViews.swift', 'struct L13TicketDetailView: View', 'private func readOrder() async')
        present = body(read('TicketViews.swift'), '    private var present: some View {', '\n    }\n')
        self.assertIn('.refreshable { await pullRefresh() }', present)
        pull = body(page, 'private func pullRefresh() async {', '\n    }\n')
        self.assertLess(pull.index('await pullCode(data)'), pull.index('await session.l13LoadOrder(data, id: ticket.orderID)'))
        self.assertIn('session.toast(L13Copy.refreshFailedRetry', pull)
        self.assertNotIn('"loading"', pull)

    def test_coupon_detail_reads_the_coupon_and_keeps_the_page(self):
        source = read('CouponViews.swift')
        card = body(source, 'private func presentCard(_ coupon: L13Coupon) -> some View {', '\n    }\n')
        self.assertIn('.refreshable { await pullRefresh() }', card)
        detail = source[source.index('struct L13CouponDetailView: View'):]
        pull = body(detail, 'private func pullRefresh() async {', '\n    }\n')
        self.assertIn('let next: String = await session.l13LoadCoupon(data, id: id)', pull)
        self.assertNotIn('"loading"', pull)
        self.assertLess(pull.index('session.toast(L13Copy.refreshFailedRetry'), pull.index('live = next'))
        self.assertIn('await running.retry()', pull)


class RefundOrderCardIsAButtonTests(unittest.TestCase):
    """No. 24: refund's order card is a Button (trait, double-tap) with a system context menu, no drag gesture."""

    def test_the_card_is_a_button_with_a_context_menu(self):
        refund = read('RefundView.swift')
        card = body(refund, '    private var summary: some View {', '.scaleEffect(settle)')
        self.assertNotIn('L13Hold', card)
        self.assertNotIn('DragGesture', card)
        self.assertTrue(card.lstrip().split('\n', 1)[1].lstrip().startswith(('// ', 'Button {')))
        self.assertIn('.buttonStyle(L13RowPressStyle())', card)
        self.assertIn('.contextMenu { summaryMenu }', card)
        menu = body(refund, 'private var summaryMenu: some View {', '\n    }\n')
        self.assertIn('Label(L13Copy.preview.text(lang), systemImage: "eye")', menu)
        self.assertEqual(menu.count('if session.data == nil && CheinData.samplesAllowed {'), 2)


class BannerSymbolHiddenTests(unittest.TestCase):
    """No. 25: VoiceOver reads the banner's message, never its symbol on its own."""

    def test_both_banner_symbols_are_hidden(self):
        for name, start in (('Components.swift', 'struct L13Banner: View {'), ('TicketViews.swift', 'struct L13ErrBanner: View {')):
            banner = body(read(name), start, '\n}\n')
            image = banner.index('Image(systemName:')
            text = min(i for i in (banner.find('L13Text(copy:', image), banner.find('Text(copy.text', image)) if i > 0)
            self.assertIn('.accessibilityHidden(true)', banner[image:text], name)


class RowTrailingStacksAtLargestTextTests(unittest.TestCase):
    """No. 11: at accessibility sizes the row's trailing price / status sits under the text, no line limit."""

    def test_the_row_moves_trailing_under_the_subtitle(self):
        rows = read('L13Rows.swift')
        row = body(rows, 'struct L13RowLabel<Trailing: View>: View {', 'private var leadView: some View')
        self.assertIn('private var stacked: Bool { typeSize.isAccessibilitySize && stacksTrailing }', row)
        text = body(row, 'VStack(alignment: .leading, spacing: 3) {', '.frame(maxWidth: .infinity, alignment: .leading)')
        self.assertIn('if stacked {\n                    trailing', text)
        self.assertNotIn('lineLimit(typeSize.isAccessibilitySize ? 3', text)
        self.assertEqual(text.count('.lineLimit(typeSize.isAccessibilitySize ? nil : 1)'), 2)
        self.assertIn('if !stacked {\n                trailing', row)

    def test_the_value_column_and_dot_wrap_at_largest_text(self):
        rows = read('L13Rows.swift')
        column = body(rows, 'struct L13ValueColumn: View {', '\n}\n')
        self.assertIn('.fixedSize(horizontal: !ax, vertical: true)', column)
        self.assertIn('.lineLimit(ax ? nil : 1)', column)
        dot = body(rows, 'struct L13StatusDot: View {', '\n}\n')
        self.assertIn('.fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)', dot)


class OrderDetailRowsStackAtLargestTextTests(unittest.TestCase):
    """No. 12: order-detail key/value rows and timeline steps stack with an AnyLayout switch at accessibility sizes."""

    def test_key_value_rows_switch_layout(self):
        parts = read('OrderDetailParts.swift')
        row = body(parts, 'struct L13ODRow: View {', 'private var trailing: some View')
        self.assertIn('let stacked = typeSize.isAccessibilitySize', row)
        self.assertIn('? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))', row)
        self.assertIn(': AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))', row)
        self.assertIn('if !stacked {\n                Spacer(minLength: CheinRadius.s)', row)
        self.assertNotIn('lineLimit', row)

    def test_timeline_steps_switch_layout(self):
        timeline = body(read('OrderDetailParts.swift'), 'struct L13ODTimeline: View {', 'private func mark(')
        self.assertIn('? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))', timeline)
        self.assertIn('stepLayout {', timeline)
        self.assertIn('if !typeSize.isAccessibilitySize {\n                            Spacer(minLength: CheinRadius.s)', timeline)
        self.assertNotIn('lineLimit', timeline)


class SegmentBarStacksAtLargestTextTests(unittest.TestCase):
    """No. 13: the four filter segments stack with whole labels at accessibility sizes (order-list, coupon-wallet)."""

    def test_segments_switch_layout_and_drop_the_line_limit(self):
        bar = body(read('L13Rows.swift'), 'struct L13SegmentBar: View {', '\n}\n')
        self.assertIn('private var stacked: Bool { typeSize.isAccessibilitySize }', bar)
        self.assertIn('let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))', bar)
        self.assertIn('.lineLimit(stacked ? nil : 1)', bar)
        self.assertNotIn('.lineLimit(1)', bar)
        self.assertIn('.background(CheinColor.surface, in: track)', bar)
        for page in ('OrderListView.swift', 'CouponViews.swift'):
            self.assertIn('L13SegmentBar(tabs: tabs', read(page), page)


class RefundTicketLineWrapsTests(unittest.TestCase):
    """No. 14: refund's ticket line is whole at accessibility sizes, one line below them."""

    def test_the_ticket_line_has_no_limit_at_largest_text(self):
        card = body(read('RefundView.swift'), '    private var summary: some View {', '.scaleEffect(settle)')
        line = body(card, 'Text(L13Copy.ticketLine(', 'Text(L13Copy.paidLine(')
        self.assertIn('.lineLimit(typeSize.isAccessibilitySize ? nil : 1)', line)
        self.assertIn('.fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)', line)
        self.assertNotIn('.lineLimit(1)', line)


class CouponFactsStackAtLargestTextTests(unittest.TestCase):
    """No. 15: coupon-detail 有效期 / 券号 stack and show the whole value at accessibility sizes."""

    def test_facts_switch_layout_and_keep_the_whole_value(self):
        coupons = read('CouponViews.swift')
        ticket = body(coupons, 'private func couponTicket(_ coupon: L13Coupon) -> some View {', 'private var codeStub')
        self.assertIn('? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))', ticket)
        self.assertIn(': AnyLayout(HStackLayout(alignment: .top, spacing: 12))', ticket)
        fact = body(coupons, 'private func couponFact(_ label: CheinCopy, _ value: String) -> some View {', '\n    }\n')
        self.assertIn('.lineLimit(typeSize.isAccessibilitySize ? nil : 1)', fact)
        self.assertIn('.minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)', fact)
        self.assertNotIn('.lineLimit(1)', fact)


class FailedRefreshWordingTests(unittest.TestCase):
    """PR #1088 review: every failed refresh on these pages says 刷新失败，请重试, nothing else; no text on success."""

    def test_the_one_line(self):
        self.assertIn('static let refreshFailedRetry = CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")', read('Copy.swift'))

    def test_no_other_wording_in_a_refresh(self):
        for name in ('OrderDetailView.swift', 'TicketViews.swift', 'CouponViews.swift'):
            source = read(name)
            at = 0
            while True:
                at = source.find('private func pullRefresh() async {', at)
                if at < 0:
                    break
                pull = source[at:source.index('\n    }\n', at)]
                toasts = re.findall(r'session\.toast\(([^,)]+)', pull)
                self.assertTrue(toasts, name)
                self.assertEqual(set(toasts), {'L13Copy.refreshFailedRetry'}, name)
                at += 1
        self.assertNotIn('failure ??', read('TicketViews.swift'))


class RefreshKeepsTheChoiceByIdTests(unittest.TestCase):
    """PR #1088 review: after a refresh the ticket deck keeps its card by id, never by position; gone means unchosen."""

    def test_both_reads_keep_the_card_by_id(self):
        wallet = body(read('TicketViews.swift'), 'struct L13TicketWalletView: View {', 'static func offersFullScreen')
        for start in ('private func reloadLive() async {', 'private func pullRefresh() async {'):
            reload = body(wallet, start, '\n    }\n')
            self.assertRegex(reload, r'let keep: String\? = .*current\?\.id', start)
            self.assertLess(reload.index('let keep'), reload.index('await session.l13LoadTickets(data)'), start)
            self.assertIn('keepTicket(keep)', reload, start)
        keep = body(wallet, 'private func keepTicket(_ id: String?) {', '\n    }\n')
        self.assertIn('tickets.firstIndex(where: { $0.id == id })', keep)
        gone = keep[keep.index('} else {'):]
        for line in ('index = 0', 'flipped = false', 'qr = "idle"'):
            self.assertIn(line, gone)


class StatusTonesAreNeverRedTests(unittest.TestCase):
    """PR #1088 review: 已失效 is a state, not an error; status tones and the voided page draw no red."""

    def test_no_destructive_in_the_status_tones(self):
        tones = body(read('L13Rows.swift'), 'enum L13DotTone', '\n}\n')
        self.assertNotIn('destructive', tones)
        self.assertIn('case .used, .expired, .voided: return CheinColor.textTertiary', tones)
        published = body(read('L13PublishedCoupons.swift'), 'coupon.status.zh == L13Copy.batchInProgress.zh', 'private func row(')
        self.assertNotIn('destructive', published)

    def test_the_voided_coupon_page_uses_the_expired_ring(self):
        page = body(read('CouponViews.swift'), 'case "unavailable":', 'case "normal", "error", "poll-error", "landscape":')
        self.assertIn('tint: CheinColor.textSecondary,', page)
        self.assertIn('fill: CheinColor.surface,', page)
        self.assertNotIn('destructive', page)


class OrderListTitleHeightTests(unittest.TestCase):
    """PR #1088 review: 我的订单 stands at the same height as 票夹, 优惠券 and 发布的优惠券 (no -16 pt lift)."""

    def test_no_negative_top_padding(self):
        self.assertNotIn('.padding(.top, -16)', read('OrderListView.swift'))


class TicketPullKeepsAValidCodeTests(unittest.TestCase):
    """PR #1088 review 1: a pull keeps the shown entry code until the new one arrives, and after a connection
    failure while time is left; the code goes only when it ran out or the server refuses the ticket."""

    def pull_code(self):
        return body(read('TicketViews.swift'), 'private func pullCode(_ data: L13OrdersData) async -> Bool {', '\n    }\n')

    def test_the_code_is_not_cleared_before_the_answer(self):
        pull = self.pull_code()
        self.assertNotIn('liveCode = nil', pull[:pull.index('await data.entryCode(ticketID: ticket.id)')])
        self.assertIn('let validUntil = Date().addingTimeInterval(TimeInterval(max(left, 0)))', pull)

    def test_a_connection_failure_keeps_a_code_with_time_left(self):
        pull = self.pull_code()
        unreachable = body(pull, 'case .unreachable:', 'case .chooseSeat:')
        self.assertIn('if liveCode == nil || Date() >= validUntil {', unreachable)
        self.assertLess(unreachable.index('if liveCode == nil'), unreachable.index('live = "error"'))
        self.assertIn('session.toast(L13Copy.refreshFailedRetry, haptic: .error)', unreachable)
        for refusal in ('case .alreadyUsed:', 'case .needsSignIn:', 'case .failed(let message):'):
            case = pull[pull.index(refusal):]
            self.assertIn('liveCode = nil', case.split('return true', 1)[0], refusal)

    def test_the_refresh_button_keeps_its_path(self):
        source = read('TicketViews.swift')
        self.assertIn('private func issueLive(announce: Bool = false) async {', source)
        page = body(source, 'struct L13TicketDetailView: View', 'private func readOrder() async')
        self.assertIn('.refreshable { await pullRefresh() }', source)
        self.assertNotIn('issueLive(', body(source, '    private func pullRefresh() async {\n        guard let data = session.data else { return }\n        let told', '\n    }\n'))


class ServerSentenceIsShownTests(unittest.TestCase):
    """PR #1088 review 2: a reason the server states is shown as it is; 刷新失败，请重试 only without an answer."""

    def test_failed_shows_the_message_everywhere(self):
        tickets = read('TicketViews.swift')
        self.assertNotIn('failure ??', tickets)
        self.assertEqual(tickets.count('session.toast(CheinCopy(zh: message, en: message), haptic: .error)'), 3)

    def test_no_answer_is_its_own_case(self):
        data = read('L13OrdersData.swift')
        entry = body(data, 'public enum L13EntryCode: Sendable {', '\n}\n')
        self.assertIn('case unreachable', entry)
        self.assertIn('case failed(message: String)', entry)
        self.assertEqual(read('TicketViews.swift').count('case .unreachable:'), 3)


class LeavingDuringAReadChangesNothingTests(unittest.TestCase):
    """PR #1088 review 3: after each await in the pulls and re-reads, a cancelled task returns without a word."""

    READS = (
        ('OrderDetailView.swift', 'private func reloadLive() async {', 'await session.l13LoadOrder(data, id: order.id)'),
        ('OrderDetailView.swift', 'private func pullRefresh() async {', 'await session.l13LoadOrder(data, id: order.id)'),
        ('TicketViews.swift', 'private func reloadLive() async {', 'await session.l13LoadTickets(data)'),
        ('TicketViews.swift', 'private func pullCode(_ data: L13OrdersData) async -> Bool {', 'await data.entryCode(ticketID: ticket.id)'),
        ('CouponViews.swift', 'private func reloadLive() async {', 'await session.l13LoadCoupons(data)'),
    )

    def after(self, block, call):
        rest = block[block.index(call) + len(call):]
        nxt = [line.strip() for line in rest.splitlines()[1:] if line.strip() and not line.strip().startswith('//')][0]
        return nxt

    def test_each_read_checks_for_cancel_first(self):
        for name, start, call in self.READS:
            block = body(read(name), start, '\n    }\n')
            self.assertTrue(self.after(block, call).startswith('guard !Task.isCancelled else { return'), (name, start))

    def test_every_pull_checks_after_every_await(self):
        for name in ('OrderDetailView.swift', 'TicketViews.swift', 'CouponViews.swift'):
            source = read(name)
            at = 0
            while True:
                at = source.find('private func pullRefresh() async {', at)
                if at < 0:
                    break
                pull = source[at:source.index('\n    }\n', at)]
                for line in pull.splitlines():
                    if 'await ' in line and 'func ' not in line:
                        self.assertTrue(self.after(pull, line.strip()).startswith('guard !Task.isCancelled'), (name, line))
                at += 1

    def test_coupon_detail_reads_check_too(self):
        detail = read('CouponViews.swift')
        detail = detail[detail.index('struct L13CouponDetailView: View'):]
        reload = body(detail, 'private func reloadLive() async {', '\n    }\n')
        self.assertTrue(self.after(reload, 'await session.l13LoadCoupon(data, id: id)').startswith('guard !Task.isCancelled'))
        self.assertTrue(self.after(reload, 'await made.start()').startswith('guard !Task.isCancelled'))


class LiveAdapterReturnsUnreachableTests(unittest.TestCase):
    """PR #1088 review: the live adapter answers `.unreachable` for a failure without a server sentence, before the
    refusal is classified; a stated reason stays `.failed` with it. App tests cover no connection, HTTP 500 and a refusal."""

    def test_the_live_adapter_maps_the_case(self):
        live = (ROOT / 'App/CheinDataL13OrdersLive.swift').read_text(encoding='utf-8')
        self.assertIn('return Self.entryCode(from: coordinator)', live)
        mapping = body(live, 'static func entryCode(from coordinator: VerificationCodeCoordinator) -> L13EntryCode {', '\n    }\n')
        unreachable = mapping.index('case .failed where !coordinator.seatVerified\n'
                                    '            && (coordinator.serverMessage ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:\n'
                                    '            return .unreachable')
        self.assertLess(unreachable, mapping.index('TicketEntryRefusal.classify('))
        # u3 all-in 2 orderpages 12-26 (ui-3 rule): a stated reason keeps only a Chinese sentence for people.
        self.assertIn('case .retryable(let message): return .failed(message: L13LiveText.reason(message) ?? L13LiveText.codeFailed)', mapping)

    def test_app_tests_cover_the_three_answers(self):
        tests = (ROOT / 'Tests/AppUnitTests/VerificationPresentationAppTests.swift').read_text(encoding='utf-8')
        for name in ('func testTicketCodeWithoutConnectionIsUnreachable()', 'func testTicketCodeAfterHTTP500IsUnreachable()',
                     'func testTicketCodeRefusedByTheServerKeepsItsSentence()', 'func testTicketCodeForAnAlreadyUsedTicketIsAlreadyUsed()'):
            self.assertIn(name, tests)
        self.assertIn('URLError(.notConnectedToInternet)', tests)
        self.assertIn('issueStatus: 500', tests)


if __name__ == '__main__':
    unittest.main()
