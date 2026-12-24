import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L13Orders

/// Batch 29: claimed companion seats (同伴席位) in the native wallet.
@MainActor private final class SeatWallet: L13OrdersData {
    var own: L13WalletOwn
    var seats: [L13Ticket]
    /// Seats wait for the test (`gate`), as a slow `claim-phone` + `mine` would.
    var holdSeats = false
    var gate: CheckedContinuation<[L13Ticket], Never>?
    var orderReads: [String] = []
    var codeReads: [String] = []

    init(own: L13WalletOwn = L13WalletOwn(usable: [], upcoming: []), seats: [L13Ticket] = []) {
        self.own = own
        self.seats = seats
    }

    var access: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> {
        orderReads.append(id)
        return .empty
    }
    func tickets() async -> CheinLoad<[L13Ticket]> { .empty }
    func walletOwn() async -> L13WalletOwn { own }
    func walletSeats() async -> [L13Ticket] {
        guard holdSeats else { return seats }
        return await withCheckedContinuation { gate = $0 }
    }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .unknown }
    func refundOrder(id: String) async -> L13WriteResult { .unknown }
    func entryCode(ticketID: String) async -> L13EntryCode {
        codeReads.append(ticketID)
        return .needsSignIn
    }

    /// Lets the seat read start (it runs beside the own read) and hands it its answer.
    func answerSeats(_ rows: [L13Ticket]) async {
        while gate == nil { await Task.yield() }
        gate?.resume(returning: rows)
        gate = nil
    }
}

private let now = Date(timeIntervalSince1970: 1_798_000_000)  // 2026-12-23, Beijing afternoon

private func own(_ id: String, play: [String: String] = [:]) -> L13Ticket {
    L13Ticket(id: id, title: CheinCopy(zh: "票 \(id)", en: "Ticket \(id)"), subtitle: CheinCopy(zh: "城市定向", en: "City Orienteering"),
              tag: nil, expiry: nil, tone: .warn, team: nil, orderID: id, locked: false, completed: false, noGame: false, play: play)
}

private func seat(_ invitation: String, owner: String = "31", type: Int = 1, title: String = "城市相机漫步",
                  until: String = "2026-12-26 23:59:59") -> L13Ticket? {
    L13CompanionSeat.ticket(invitationID: invitation, ownerID: owner, ownerType: type, title: title, coverURL: "",
                            usableUntil: until, now: now)
}

private func ids(_ read: L13WalletRead) -> [String]? {
    guard case .loaded(let rows) = read.load else { return nil }
    return rows.map(\.id)
}

// MARK: Read and merge

@Test func seatsComeAfterTheUsableTicketsAndBeforeTheUpcomingOnes() throws {
    let a = try #require(seat("7")), b = try #require(seat("3"))
    let read = L13WalletMerge.merge(usable: [own("11"), own("12")], upcoming: [own("13")], ownFailure: nil, seats: [a, b])
    // The server's order of the seats is kept.
    #expect(ids(read) == ["11", "12", "seat-7", "seat-3", "13"])
    #expect(read.ownFailed == false)
}

@Test func seatsOnlyShowTheSeatsNotTheEmptyWallet() throws {
    let read = L13WalletMerge.merge(usable: [], upcoming: [], ownFailure: nil, seats: [try #require(seat("7"))])
    #expect(ids(read) == ["seat-7"])
    guard case .empty = L13WalletMerge.merge(usable: [], upcoming: [], ownFailure: nil, seats: []).load else {
        Issue.record("no tickets and no seats is the empty wallet"); return
    }
}

@Test func failedSeatsLeaveTheTicketsAsToday() {
    // The seat source answers a failure with no seats.
    let read = L13WalletMerge.merge(usable: [own("11")], upcoming: [own("13")], ownFailure: nil, seats: [])
    #expect(ids(read) == ["11", "13"])
    #expect(read.ownFailed == false)
}

@Test func failedTicketsWithSeatsShowTheSeatsAndSayItOnce() throws {
    let read = L13WalletMerge.merge(usable: [own("11")], upcoming: [], ownFailure: "x", seats: [try #require(seat("7"))])
    #expect(ids(read) == ["seat-7"])
    #expect(read.ownFailed)
    guard case .failed(let message) = L13WalletMerge.merge(usable: [], upcoming: [], ownFailure: "x", seats: []).load else {
        Issue.record("no seats: the page's error"); return
    }
    #expect(message == "x")
}

@MainActor @Test func theSessionShowsSeatsOverAFailedReadAndToastsOnce() async throws {
    let data = SeatWallet(own: L13WalletOwn(usable: [], upcoming: [], failure: "x"), seats: [try #require(seat("7"))])
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(session.data!) == "normal")
    #expect(session.tickets.map(\.id) == ["seat-7"])
    #expect(session.liveTicketsOwnFailed)
    #expect(session.toastText == L13Copy.refreshFailedRetry.text(session.lang))
}

// MARK: Card

@Test func aSeatIdIsPrefixedAndNeverAnOrderId() throws {
    let card = try #require(seat("12"))
    #expect(card.id == "seat-12")
    #expect(L13CompanionSeat.isSeat(id: card.id))
    #expect(card.orderID.isEmpty)
    #expect(card.id != own("12").id)
    #expect(card.seat)
    #expect(card.team == nil && !card.locked && !card.completed)
    #expect(seat("") == nil)
}

@Test func theCardSaysCompanionSeatAndDaysLeftOnlyFromADate() throws {
    let card = try #require(seat("1"))
    #expect(card.subtitle.zh == "同伴席位 · 剩 3 天")
    #expect(card.subtitle.en == "Companion seat · 3 days left")
    // ui-3 review: 2 days, 1 day (singular in English), the last day (the mini-program's 今天过期).
    let two = try #require(seat("21", until: "2026-12-25 23:59:59"))
    #expect(two.subtitle.zh == "同伴席位 · 剩 2 天")
    #expect(two.subtitle.en == "Companion seat · 2 days left")
    let one = try #require(seat("22", until: "2026-12-24 23:59:59"))
    #expect(one.subtitle.zh == "同伴席位 · 剩 1 天")
    #expect(one.subtitle.en == "Companion seat · 1 day left")
    let last = try #require(seat("23", until: "2026-12-23 23:59:59"))
    #expect(last.subtitle.zh == "同伴席位 · 今天过期")
    #expect(last.subtitle.en == "Companion seat · Expires today")
    // An end at midnight is the day before's last moment: still the last day, never 0 or a negative number.
    let midnight = try #require(seat("24", until: "2026-12-24"))
    #expect(midnight.subtitle.zh == "同伴席位 · 剩 1 天")
    let atMidnight = try #require(seat("25", until: "2026-12-24 00:00:00"))
    #expect(atMidnight.subtitle.zh == "同伴席位 · 今天过期")
    for days in [-3, -1, 0] {
        #expect(L13CompanionSeat.subline(daysLeft: days).zh == "同伴席位 · 今天过期")
        #expect(!L13CompanionSeat.subline(daysLeft: days).en.contains("-"))
    }
    let undated = try #require(seat("2", until: "soon"))
    #expect(undated.subtitle.zh == "同伴席位")
    #expect(undated.subtitle.en == "Companion seat")
    #expect(undated.expiry == nil)
    // Expired seats leave the wallet, as expired tickets do.
    #expect(seat("3", until: "2026-12-01 00:00:00") == nil)
    // An empty title reads as the other live tickets read it.
    let untitled = try #require(seat("4", title: "  "))
    #expect(untitled.title.zh == "—")
}

// MARK: Play

@Test func ownerTypeTwoOpensTheActivity() throws {
    let card = try #require(seat("1", owner: "88", type: 2))
    #expect(card.play == ["activityId": "88"])
}

@Test func otherOwnerTypesOpenTheTopic() throws {
    let topic = try #require(seat("1", owner: "31", type: 1))
    #expect(topic.play == ["topicId": "31"])
    let unknown = try #require(seat("1", owner: "31", type: 0))
    #expect(unknown.play == ["topicId": "31"])
}

@MainActor @Test func lettersInTheOwnerOpenNothing() throws {
    for owner in ["abc", "12a", " 12", "+12", "012", "0", "", "-5"] {
        let card = try #require(seat("1", owner: owner))
        #expect(card.play.isEmpty, "\(owner)")
        #expect(L13Session(data: SeatWallet()).opensRecord(card) == false)
    }
}

@MainActor @Test func aSeatOpensItsPlayWithoutARegistration() throws {
    let session = L13Session(data: SeatWallet())
    let card = try #require(seat("5", owner: "88", type: 2))
    #expect(session.opensRecord(card))
    session.openPlay(card)
    let hop = session.path.last
    #expect(hop?.id == "play-session")
    #expect(hop?.params["activityId"] == "88")
    #expect(hop?.params["registrationId"] == nil)
    #expect(hop?.params["id"] == nil)
}

@Test func ownTicketsCarryTheirRegistration() {
    #expect(L13PlayRegistration.adding(41, to: ["topicId": "77"]) == ["topicId": "77", "registrationId": "41"])
    #expect(L13PlayRegistration.adding(41, to: [:]).isEmpty)
    #expect(L13PlayRegistration.adding(0, to: ["topicId": "77"]) == ["topicId": "77"])
}

// MARK: No code, no order

@MainActor @Test func aSeatNeverAsksForACodeOrAnOrder() async throws {
    let card = try #require(seat("9"))
    let data = SeatWallet(seats: [card])
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    // ticket-detail opens on 没找到这张票, never on a code page.
    #expect(session.codeBlockReason(for: card.id) == L13Copy.focusMissing)
    #expect(session.order(id: card.orderID) == nil)
    #expect(data.codeReads.isEmpty)
    #expect(data.orderReads.isEmpty)
}

// MARK: Count and keep

@MainActor @Test func aSeatCountsAndKeepsItsPlaceById() async throws {
    // The deck keeps its card by id (#1088 `keepTicket`); a seat's id is unique beside the tickets' ids.
    let a = try #require(seat("11"))
    let data = SeatWallet(own: L13WalletOwn(usable: [own("11")], upcoming: [own("12")]), seats: [a])
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    await session.seatJoin?.value
    #expect(session.tickets.map(\.id) == ["11", "seat-11", "12"])
    #expect(Set(session.tickets.map(\.id)).count == 3)
    // A re-read with a new ticket in front: the seat that is shown stays shown while its read runs.
    data.own = L13WalletOwn(usable: [own("10"), own("11")], upcoming: [own("12")])
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.tickets.firstIndex(where: { $0.id == "seat-11" }) == 2)
    await session.seatJoin?.value
    #expect(session.tickets.map(\.id) == ["10", "11", "seat-11", "12"])
}

// MARK: Review (f033f39f4): a failed read keeps the tickets; tickets never wait for the seats

@MainActor @Test func aFailedOwnReadKeepsTheShownTicketsEvenWhenSeatsComeBack() async throws {
    let data = SeatWallet(own: L13WalletOwn(usable: [own("11"), own("12")], upcoming: []))
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    await session.seatJoin?.value
    let shown = session.tickets.map(\.id)
    #expect(shown == ["11", "12"])
    // The own read fails, the seats come back: the deck and its cards stay; the page says 刷新失败 (the caller).
    data.own = L13WalletOwn(usable: [], upcoming: [], failure: "x")
    data.seats = [try #require(seat("7"))]
    #expect(await session.l13LoadTickets(data) == "error")
    await session.seatJoin?.value
    #expect(session.tickets.map(\.id) == shown)
    #expect(session.liveTicketsOwnFailed == false)
    #expect(session.toastText == nil)
}

@MainActor @Test func aSeatReadThatNeverComesBackLeavesTheTicketsOnScreen() async {
    let data = SeatWallet(own: L13WalletOwn(usable: [own("11")], upcoming: [own("12")]))
    data.holdSeats = true
    let session = L13Session(data: data)
    // The own tickets are on screen while the seat read still waits.
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.tickets.map(\.id) == ["11", "12"])
    await data.answerSeats([])
    await session.seatJoin?.value
    #expect(session.tickets.map(\.id) == ["11", "12"])
}

@MainActor @Test func seatsJoinTheShownTicketsWhenTheyCome() async throws {
    let data = SeatWallet(own: L13WalletOwn(usable: [own("11")], upcoming: [own("12")]))
    data.holdSeats = true
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.tickets.map(\.id) == ["11", "12"])
    await data.answerSeats([try #require(seat("7"))])
    await session.seatJoin?.value
    #expect(session.tickets.map(\.id) == ["11", "seat-7", "12"])
}

@MainActor @Test func withoutAnOwnTicketTheWalletWaitsForTheSeats() async throws {
    let data = SeatWallet()
    data.holdSeats = true
    let session = L13Session(data: data)
    let load = Task { await session.l13LoadTickets(data) }
    await data.answerSeats([try #require(seat("7"))])
    // Never the empty wallet first: the seat-only guest's wallet opens on the seat.
    #expect(await load.value == "normal")
    #expect(session.tickets.map(\.id) == ["seat-7"])
}

#if DEBUG
@MainActor @Test func seatPicturesReadTheScriptedSeat() async {
    let both = L13LiveSample(variant: .seat)
    #expect(await both.walletOwn().usable.map(\.id) == ["w2"])
    #expect(await both.walletSeats().map(\.id) == ["seat-9005"])
    #expect(L13LiveSample.params(for: "ticket-wallet", [:], variant: .seat)["focusId"] == "seat-9005")
    let only = L13LiveSample(variant: .seatOnly)
    #expect(await only.walletOwn().usable.isEmpty)
    #expect(await only.walletSeats().map(\.id) == ["seat-9005"])
    #expect(await L13LiveSample(variant: .tickets).walletSeats().isEmpty)
    #expect(L13LiveSample.Variant(state: "live-seat") == .seat)
    #expect(L13LiveSample.Variant(state: "normal") == nil)
}
#endif
