"""ui-3 batch 29 (12-24): companion seats (同伴席位) in the native wallet.

The live wallet reads the claimed seats with the old wallet's `WalletSeatInvitationSource` beside the own tickets,
both at once; a seat card has no order, no entry code and no refund; 开始游戏 opens its play by `activityId` /
`topicId` only; own tickets and orders pass `registrationId`. The seat pictures are DEBUG only.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L13 = ROOT / 'CheinUI/Sources/L13Orders'
LIVE = ROOT / 'App/CheinDataL13OrdersLive.swift'


def code(path):
    return path.read_text(encoding='utf-8')


def body(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i + len(start))]


class SeatReadTests(unittest.TestCase):
    def test_live_reads_seats_and_tickets_apart(self):
        live = code(LIVE)
        own = body(live, 'func walletOwn() async -> L13WalletOwn {', 'func walletSeats() async')
        self.assertIn('try await session.ticketWalletReader.ticketWallet().tickets', own)
        self.assertIn('guard !Task.isCancelled else', own)
        seats = body(live, 'func walletSeats() async -> [L13Ticket] {', 'private nonisolated static func readSeats')
        self.assertIn('await Self.readSeats(source)', seats)
        self.assertIn('guard !Task.isCancelled else { return [] }', seats)
        self.assertIn('WalletSeatInvitationSource(configuration: configuration, transport: session.runtimeHTTPTransport)', live)
        self.assertIn('AuthRequestBuilder.isValidToken(token)', body(live, 'private func seatSource', 'MARK: Coupons'))

    def test_tickets_never_wait_for_seats(self):
        """Review f033f39f4: own tickets show as soon as they are read; seats join; a failed read keeps the deck."""
        load = body(code(L13 / 'L13OrdersData.swift'), 'func l13LoadTickets(', 'func l13LoadCoupons(')
        # The seat read starts before the own read is awaited, and is awaited only without own tickets.
        self.assertLess(load.index('let seatRead = Task'), load.index('await data.walletOwn()'))
        self.assertLess(load.index('if own.holdsTickets {'), load.index('let seats = await seatRead.value'))
        held = body(load, 'if own.holdsTickets {', 'return "normal"')
        self.assertIn('liveTickets = own.usable + shownSeats + own.upcoming', held)
        self.assertIn('seatJoin = Task', held)
        self.assertIn('self.seatGeneration == generation', held)
        # Own tickets on screen and the own read failed: nothing stored, the caller says 刷新失败 once.
        kept = body(load, 'if own.failure != nil, (liveTickets ?? []).contains(where: { !$0.seat }) {', 'if own.holdsTickets {')
        self.assertIn('return "error"', kept)
        self.assertNotIn('liveTickets =', kept)
        self.assertIn('seatJoinCount += 1', held)
        self.assertNotIn('liveTickets', held[held.index('seatJoin = Task'):])

    def test_seats_join_the_deck_in_one_place(self):
        """Review 93a0a397a: the shown card's id, the new list and keepTicket in one step; no second move."""
        views = code(L13 / 'TicketViews.swift')
        self.assertNotIn('.onChange(of: session.liveTickets', views)
        self.assertIn('.task(id: session.seatJoinCount) { await joinSeats() }', views)
        join = body(views, 'private func joinSeats() async {', '\n    }\n')
        self.assertLess(join.index('let shown: String? ='), join.index('session.liveTickets = rows'))
        self.assertLess(join.index('session.liveTickets = rows'), join.index('keepTicket(shown)'))
        self.assertEqual(views.count('session.liveTickets = rows'), 1)

    def test_merge_order(self):
        merge = body(code(L13 / 'L13OrdersData.swift'), 'public enum L13WalletMerge', '\n}\n')
        self.assertIn('let rows = usable + seats + upcoming', merge)
        self.assertIn('return L13WalletRead(load: .loaded(seats), ownFailed: true)', merge)

    def test_failure_behind_seats_is_said_once(self):
        load = body(code(L13 / 'L13OrdersData.swift'), 'func l13LoadTickets(', 'func l13LoadCoupons(')
        self.assertIn('guard !Task.isCancelled else { return "cancelled" }', load)
        self.assertEqual(load.count('L13Copy.refreshFailedRetry'), 1)
        self.assertIn('if self.liveTicketsOwnFailed { return }', code(L13 / 'Session.swift'))


class SeatCardTests(unittest.TestCase):
    def test_card_words_only_the_approved_ones(self):
        seat = code(L13 / 'L13CompanionSeat.swift')
        self.assertIn('public static let idPrefix = "seat-"', seat)
        self.assertIn('CheinCopy(zh: "同伴席位", en: "Companion seat")', seat)
        self.assertIn('" · 剩 \\(days) 天"', seat)
        self.assertIn('"\\(days) days left"', seat)
        self.assertIn('days == 1 ? "1 day left"', seat)
        self.assertIn('" · 今天过期", en: line.en + " · Expires today"', seat)
        self.assertNotIn('剩 0 天', seat)
        # No giver's name: the server sends none, and the sample's 赠送 stays a sample.
        self.assertNotIn('赠送', seat)
        self.assertNotIn('"registrationId"', body(seat, 'public enum L13CompanionSeat', 'public enum L13PlayRegistration'))

    def test_seat_never_reaches_code_or_order(self):
        views = code(L13 / 'TicketViews.swift')
        self.assertIn('if current.seat { return }', body(views, 'private func flip() {', 'private func regenerate()'))
        self.assertIn('guard let current, !current.seat else {', body(views, 'private func resolveLiveCode(', 'private func finishLaunch()'))
        self.assertIn('guard !ticket.seat, !ticket.orderID.isEmpty else { return }', body(views, 'private func openOrder(', 'private func openCode('))
        self.assertIn('guard !ticket.seat else { return }', body(views, 'private func openCode(', 'private func start()'))
        self.assertIn('!ticket.locked && !ticket.seat && (', views)
        self.assertIn('guard let data = session.data, !issuing, !ticket.seat else { return }', views)
        self.assertIn('guard !issuing, !ticket.seat else { return false }', body(views, 'private func pullCode(', 'issuing = true'))
        # Every entry-code read in the module sits behind a seat guard.
        self.assertEqual(views.count('await data.entryCode(ticketID:'), 3)
        session = code(L13 / 'Session.swift')
        self.assertIn('if ticket.seat { return L13Copy.focusMissing }', body(session, 'func codeBlockReason(', 'var coupons:'))
        params = body(session, 'static func playParams(_ ticket: L13Ticket)', 'func opensRecord(')
        self.assertIn('$0.key == "activityId" || $0.key == "topicId"', params)

    def test_own_tickets_pass_their_registration(self):
        live = code(LIVE)
        self.assertIn('L13PlayRegistration.adding(row.id, to: fields)', live)
        self.assertIn('return L13PlayRegistration.adding(row.id, to: scope.fields)', live)
        self.assertIn('public static let key = "registrationId"', code(L13 / 'L13CompanionSeat.swift'))


class SeatPictureTests(unittest.TestCase):
    def test_pictures_are_debug_only_and_listed(self):
        sample = code(L13 / 'L13LiveSample.swift').strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertIn('case "live-seat": self = .seat', sample)
        self.assertIn('case "live-seat-only": self = .seatOnly', sample)
        states = code(L13 / 'host-states.txt').split()
        self.assertEqual(states, ['ticket-wallet@live-seat', 'ticket-wallet@live-seat-only'])
        root = body(code(L13 / 'Screen.swift'), 'public init(pageID: String', 'public var body')
        self.assertIn('#if DEBUG\n        if let variant = L13LiveSample.Variant(state: state) {', root)

    def test_sample_only_pills_stay_sample_only(self):
        pills = body(code(L13 / 'TicketViews.swift'), 'private var pills: some View {', 'private func deckPill(')
        self.assertLess(pills.index('if session.data == nil {'), pills.index('L13Copy.companionSeats'))
        self.assertLess(pills.index('if session.data == nil {'), pills.index('L13Copy.inviteCompanion'))

    def test_no_new_app_file(self):
        seat_files = [p.name for p in (ROOT / 'App').glob('*Seat*L13*.swift')]
        self.assertEqual(seat_files, [])
        self.assertFalse(re.search(r'L13CompanionSeat', code(ROOT / 'Core/TicketWalletService.swift')))


if __name__ == '__main__':
    unittest.main()
