"""UI-3 all-in 5, orders2 (12-26): the functions the order pages missed, each guarded by the shape of its repair.

Source guards for CheinUI/Sources/L13Orders, L14Wallet and the L13 / L14 live adapters.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


DETAIL = 'CheinUI/Sources/L13Orders/OrderDetailView.swift'
PARTS = 'CheinUI/Sources/L13Orders/OrderDetailParts.swift'
DATA = 'CheinUI/Sources/L13Orders/L13OrdersData.swift'
LIVE13 = 'App/CheinDataL13OrdersLive.swift'


class ExploreCompletionOnOrderDetailTests(unittest.TestCase):
    """(2) FN rows 47 and 114: stamps, rewards and the next edition of a finished explore order come from
    `api/registration/explore-completion`, never from the samples."""

    def test_the_data_protocol_has_a_completion_read_with_a_nil_default(self):
        data = read(DATA)
        self.assertIn('func completion(id: String) async -> L13Completion?\n}', data)
        self.assertIn('func completion(id: String) async -> L13Completion? { nil }', data)

    def test_the_live_adapter_reads_through_the_reviewed_provider_and_the_order_facts(self):
        live = read(LIVE13)
        read_fn = body(live, 'func completion(id: String) async -> L13Completion? {', '\n    }\n')
        self.assertIn('session.exploreCompletionProvider', read_fn)
        self.assertIn('ExploreCompletionTarget(order: row', read_fn)
        self.assertIn('readOrders[id]', read_fn)
        self.assertIn('return nil', read_fn)
        self.assertIn('readOrders[id] = row', live)

    def test_the_mapping_drops_a_shell_and_uncredited_awards(self):
        mapping = body(read(LIVE13), 'static func completion(_ value: ExploreCompletionSnapshot) -> L13Completion? {', '\n    }\n')
        self.assertIn('guard value.hasTopic else { return nil }', mapping)
        self.assertIn('if value.awards.credited {', mapping)

    def test_live_blocks_replace_the_samples_and_the_next_edition_opens_its_theme(self):
        detail = read(DETAIL)
        self.assertIn('} else if let completion {\n                    L13LiveCompletionBlocks(completion: completion)', detail)
        self.assertIn('session.go("topic-detail", params: ["id": topic])', detail)
        self.assertIn('kv(L13LiveCompletionCopy.noNextEdition, "")', detail)
        load = body(detail, 'private func loadCompletion() async {', '\n    }\n')
        self.assertIn('guard let data = session.data, paid else { return }', load)
        self.assertIn('guard !Task.isCancelled', load)

    def test_live_blocks_have_no_sample_text_or_buttons(self):
        parts = read(PARTS)
        blocks = parts[parts.index('struct L13LiveCompletionBlocks: View'):]
        for sample in ('L13Fixtures', 'pointsPlus', 'collectedCount', 'Button'):
            self.assertNotIn(sample, blocks)
        self.assertIn('typeSize.isAccessibilitySize ? 1 : 3', blocks)


class CancelUnpaidOrderTests(unittest.TestCase):
    """(3) FN row 146: 取消订单 of an unpaid order, on order-detail and order-list, sends `cancelOrder` once."""

    def test_detail_footer_offers_cancel_for_an_unpaid_order(self):
        detail = read(DETAIL)
        footer = body(detail, 'private var footer: some View {', '\n    }\n')
        unpaid = footer[footer.index('case .pendingPayment:'):footer.index('case .inProgress, .nonRefundable:')]
        self.assertIn('if canCancelUnpaid {', unpaid)
        self.assertIn('cancelUnpaid()', unpaid)
        self.assertIn('L13Copy.processingShort', unpaid)
        self.assertIn('case .pendingPayment: canCancelUnpaid', detail)
        rule = body(detail, 'private var canCancelUnpaid: Bool {', '\n    }\n')
        self.assertIn('session.data != nil', rule)
        self.assertIn('!isPaying', rule)

    def test_detail_cancel_asks_first_and_sends_one_request(self):
        fn = body(read(DETAIL), 'private func cancelUnpaid() {', '\n    }\n')
        self.assertIn('L13Copy.cancelOrderTitle', fn)
        self.assertIn('guard !cancelling else { return }', fn)
        self.assertEqual(fn.count('data.cancelOrder(id: id)'), 1)
        self.assertIn('session.l13Finish(', fn)
        self.assertNotIn('refundOrder', fn)

    def test_list_menu_offers_cancel_once_per_order(self):
        source = read('CheinUI/Sources/L13Orders/OrderListView.swift')
        self.assertIn('if canCancelUnpaid(order) {', source)
        fn = body(source, 'private func cancelUnpaid(_ order: L13Order) {', '\n    }\n')
        self.assertIn('guard !cancelling.contains(id) else { return }', fn)
        self.assertIn('cancelling.insert(id)', fn)
        self.assertEqual(fn.count('data.cancelOrder(id: id)'), 1)
        rule = body(source, 'private func canCancelUnpaid(_ order: L13Order) -> Bool {', '\n    }\n')
        self.assertIn('order.status == .pendingPayment', rule)


class UnknownOrderStateTests(unittest.TestCase):
    """(6) An order state the app cannot place is not called 进行中 and offers no write."""

    def test_the_live_map_keeps_unknown_apart(self):
        mapping = body(read(LIVE13), 'static func status(_ state: OrderLifecycleState) -> L13OrderStatus {', '\n    }\n')
        self.assertIn('case .unknown: return .unknown', mapping)
        self.assertNotIn('.inProgress, .unknown', mapping)

    def test_the_page_draws_no_footer_and_no_invented_step(self):
        detail = read(DETAIL)
        footer = body(detail, 'private var footer: some View {', '\n    }\n')
        self.assertNotIn('.unknown', footer)
        self.assertIn('default:\n            EmptyView()', footer)
        timeline = body(detail, 'private var liveTimeline: [L13TimelineStep] {', '\n    }\n')
        self.assertIn('case .unknown:', timeline)
        fixtures = read('CheinUI/Sources/L13Orders/Fixtures.swift')
        self.assertIn('case .unknown: L13Copy.statusUnknown', fixtures)


class LateAnswersTests(unittest.TestCase):
    """(7) LATE L13-1 and L14-1."""

    def test_entry_code_read_checks_for_cancel_before_any_toast(self):
        source = read('CheinUI/Sources/L13Orders/TicketViews.swift')
        issue = body(source, 'private func issueLive(announce: Bool = false) async {', '\n    }\n')
        after = issue[issue.index('let result = await data.entryCode(ticketID: ticket.id)'):]
        self.assertTrue(after.split('\n', 2)[2].strip().startswith('guard !Task.isCancelled else { return }'))
        self.assertLess(after.index('guard !Task.isCancelled'), after.index('session.toast'))

    def test_load_more_during_a_page_read_is_no_failure(self):
        live = read('App/CheinDataL14WalletLive.swift')
        fn = body(live, 'func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> {', '\n    }\n')
        more = fn[fn.index('if more {'):fn.index('} else {')]
        self.assertEqual(more.count('if coordinator.phase == .loading { return .loading }'), 2)
        self.assertLess(more.index('return .loading'), more.index('await coordinator.loadMore()'))
        page = read('CheinUI/Sources/L14Wallet/L14Live.swift')
        load_more = body(page, 'private func l14LoadMoreWithdrawals() async {', '\n    }\n')
        self.assertIn('case .loading:\n            break', load_more)


class EnglishCountsTests(unittest.TestCase):
    """(8) English counts agree with the number: 1 order, 1 ticket."""

    def test_order_counts(self):
        model = read('CheinUI/Sources/L14Wallet/L14Model.swift')
        long = body(model, 'func ordersLong(_ count: Int) -> String {', '\n    }\n')
        self.assertIn('count == 1 ? "1 order"', long)
        success = body(model, 'func successMessage() -> String {', '\n    }\n')
        self.assertIn('ordersLong(successCount)', success)
        self.assertNotIn('successCount) orders', success)

    def test_ticket_counts(self):
        copy = read('CheinUI/Sources/L13Orders/Copy.swift')
        self.assertIn('en: count == 1 ? "1 ticket" :', copy)
        self.assertIn('en: count == 1 ? "Companion seats · 1 ticket" :', copy)


class SignupResultOpensNativeOrderTests(unittest.TestCase):
    """(9) QA-557: 查看订单 after an event sign-up opened the old ProfileOrderDetailView; it opens the native
    order-detail, the old one only where no lane owns the page."""

    def test_result_links_route_to_the_native_page(self):
        sheet = read('App/RegistrationSheetView.swift')
        self.assertEqual(sheet.count('CheinRoutedPage(id: "order-detail", params: ["id": String('), 2)
        # allin11 signuplinks: 查看订单 is pushed from the sheet's state (so 返回 keeps the result); the push is the
        # same native order-detail with the old page only as fallback.
        link = body(sheet, '// QA-557: 查看订单 opens the native order-detail', '.accessibilityIdentifier("registration.result.viewOrder")')
        self.assertIn('Button { ownPage = .order(result.registrationID) }', link)
        page = body(sheet, 'case .order(let id):', '/// 选择票种')
        self.assertIn('CheinRoutedPage(id: "order-detail", params: ["id": String(id)])', page)
        self.assertIn('ProfileOrderDetailView(id: id, reader: orderReader)', page)
        self.assertIn('.environment(\\.cheinPushedPage, true)', page)
        uncertain = body(sheet, '.navigationDestination(item: $uncertainOrderID) { id in', '.onChange(of: flow.identity)')
        self.assertIn('CheinRoutedPage(id: "order-detail"', uncertain)

    def test_the_native_page_is_native_when_signed_in(self):
        route = read('CheinUI/Sources/CheinRoute/CheinRoute.swift')
        native = body(route, 'public static let nativeWhenLive: Set<String> = [', ']')
        self.assertIn('"order-detail"', native)


class CompanionSeatIdsTests(unittest.TestCase):
    """(5) An event seat opens its play with `activityId` and its theme's `topicId` (MP signup `_ticketTarget`);
    the hand-over by phone stays mainland only: the server's `SeatPhoneTransferCodec.normalize` takes no +1."""

    def test_event_seat_keeps_the_theme_id(self):
        seat = read('CheinUI/Sources/L13Orders/L13CompanionSeat.swift')
        play = body(seat, 'public static func play(ownerID: String, ownerType: Int, topicID: String? = nil) -> [String: String] {', '\n    }\n')
        self.assertIn('if let topicID, plain(topicID) { params["topicId"] = topicID }', play)
        self.assertIn('play: play(ownerID: ownerID, ownerType: ownerType, topicID: topicID)', seat)
        live = read(LIVE13)
        self.assertIn('topicID: row.topicID)', body(live, 'static func seat(_ row: WalletSeatInvitation, now: Date) -> L13Ticket? {', '\n    }\n'))


if __name__ == '__main__':
    unittest.main()
