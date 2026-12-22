import Foundation
import Testing
@testable import L06Messages

// chat-photos: grouping by day, the drawing's mosaic, and paging (server list later, loaded messages today).

private func shanghai() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return calendar
}

private func utc() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}

private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
    shanghai().date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
}

private func photo(_ id: String, _ when: Date, sender: String = "u3-zhou", moderation: U3ChatPhotosModeration = .visible) -> U3ChatPhotosItem {
    U3ChatPhotosItem(id: id, messageID: "m-" + id, senderID: sender, senderName: "老周", isMine: false,
                     picture: .asset("fe-night.jpg"), sentAt: when, moderation: moderation)
}

// MARK: - Grouping by day

@Test func photosGroupByLocalDayNewestFirst() {
    let a = photo("a", date(12, 19, 20, 14))
    let b = photo("b", date(12, 19, 0, 5))
    let c = photo("c", date(12, 18, 23, 55))
    let d = photo("d", date(12, 12, 10, 0))
    let days = U3ChatPhotosGrouping.days([c, a, d, b], calendar: shanghai())
    #expect(days.map(\.id) == ["2026-12-19", "2026-12-18", "2026-12-12"])
    #expect(days[0].items.map(\.id) == ["a", "b"])
    #expect(days[1].items.map(\.id) == ["c"])
    #expect(days[2].items.map(\.id) == ["d"])
    #expect(days[0].date == shanghai().startOfDay(for: a.sentAt))
}

@Test func theDayBoundaryFollowsTheCalendarTimeZone() {
    // 00:05 in Shanghai is still the evening before in UTC: it joins 23:55 there.
    let b = photo("b", date(12, 19, 0, 5))
    let c = photo("c", date(12, 18, 23, 55))
    #expect(U3ChatPhotosGrouping.days([b, c], calendar: shanghai()).count == 2)
    let inUTC = U3ChatPhotosGrouping.days([b, c], calendar: utc())
    #expect(inUTC.map(\.id) == ["2026-12-18"])
    #expect(inUTC[0].items.map(\.id) == ["b", "c"])
}

@Test func sameTimeKeepsAStableOrder() {
    let when = date(12, 19, 20, 14)
    let days = U3ChatPhotosGrouping.days([photo("x1", when), photo("x3", when), photo("x2", when)], calendar: shanghai())
    #expect(days.first?.items.map(\.id) == ["x3", "x2", "x1"])
}

@Test func noPicturesMeansNoDays() {
    #expect(U3ChatPhotosGrouping.days([], calendar: shanghai()).isEmpty)
}

#if DEBUG
@Test func theDrawnChatHasFortyEightPicturesOverFiveSaturdays() async throws {
    var pager = U3ChatPhotosPager(blocked: U3ChatPhotosSamples.blocked)
    pager.apply(try await U3ChatPhotosSamples.mediaSource().page(before: nil, limit: 100))
    #expect(pager.total == 48)
    let days = U3ChatPhotosGrouping.days(pager.items, calendar: U3ChatPhotosSamples.calendar)
    #expect(days.map(\.items.count) == [14, 9, 11, 8, 6])
    #expect(days.map(\.id) == ["2026-12-19", "2026-12-12", "2026-12-05", "2026-11-28", "2026-11-21"])
    for day in days {
        #expect(U3ChatPhotosSamples.calendar.component(.weekday, from: day.date) == 7) // 周六
    }
    #expect(days[0].items.first?.senderName == "老周")
}
#endif

// MARK: - Mosaic (three columns, 2 pt gaps, first picture 2 × 2)

@Test func mosaicPlacesTheBigPictureThenTwoBesideThenRowsOfThree() {
    let width: CGFloat = 304 // cell 100, big 202
    #expect(U3ChatPhotosMosaic.frames(width: width, count: 0, side: .leading).isEmpty)
    #expect(U3ChatPhotosMosaic.height(width: width, count: 0) == 0)

    #expect(U3ChatPhotosMosaic.frames(width: width, count: 1, side: .leading) == [CGRect(x: 0, y: 0, width: 202, height: 202)])
    #expect(U3ChatPhotosMosaic.height(width: width, count: 1) == 202)

    let leading = U3ChatPhotosMosaic.frames(width: width, count: 3, side: .leading)
    #expect(leading == [CGRect(x: 0, y: 0, width: 202, height: 202),
                        CGRect(x: 204, y: 0, width: 100, height: 100),
                        CGRect(x: 204, y: 102, width: 100, height: 100)])

    let trailing = U3ChatPhotosMosaic.frames(width: width, count: 3, side: .trailing)
    #expect(trailing == [CGRect(x: 102, y: 0, width: 202, height: 202),
                         CGRect(x: 0, y: 0, width: 100, height: 100),
                         CGRect(x: 0, y: 102, width: 100, height: 100)])

    let seven = U3ChatPhotosMosaic.frames(width: width, count: 7, side: .leading)
    #expect(seven.count == 7)
    #expect(Array(seven[3...]) == [CGRect(x: 0, y: 204, width: 100, height: 100),
                                   CGRect(x: 102, y: 204, width: 100, height: 100),
                                   CGRect(x: 204, y: 204, width: 100, height: 100),
                                   CGRect(x: 0, y: 306, width: 100, height: 100)])
    #expect(U3ChatPhotosMosaic.height(width: width, count: 7) == 406)
    #expect(U3ChatPhotosMosaic.height(width: width, count: 6) == 304)
}

@Test func theBigPictureAlternatesSidesByDay() {
    #expect(U3ChatPhotosSide(dayIndex: 0) == .leading)
    #expect(U3ChatPhotosSide(dayIndex: 1) == .trailing)
    #expect(U3ChatPhotosSide(dayIndex: 2) == .leading)
}

// MARK: - Paging

@Test func pagerDropsHiddenAndDuplicatePicturesAndKeepsNewestFirst() {
    var pager = U3ChatPhotosPager(blocked: ["u3-blocked"])
    let page = U3ChatPhotosPage(items: [
        photo("old", date(12, 12, 9, 0)),
        photo("new", date(12, 19, 20, 0)),
        photo("review", date(12, 19, 19, 0), moderation: .underReview),
        photo("removed", date(12, 19, 18, 0), moderation: .removed),
        photo("blocked", date(12, 19, 17, 0), sender: "u3-blocked")
    ], nextCursor: "old", total: 5)
    pager.apply(page)
    #expect(pager.items.map(\.id) == ["new", "old"])
    #expect(pager.total == 2)
    #expect(pager.canLoadMore)

    pager.apply(U3ChatPhotosPage(items: [photo("new", date(12, 19, 20, 0)), photo("older", date(12, 5, 9, 0))], nextCursor: nil, total: 5))
    #expect(pager.items.map(\.id) == ["new", "old", "older"])
    #expect(pager.reachedEnd)
    #expect(!pager.canLoadMore)
}

@Test func pagerWithoutServerListHasNoTotal() {
    var pager = U3ChatPhotosPager()
    pager.apply(U3ChatPhotosPage(items: [photo("a", date(12, 19, 20, 0))], nextCursor: "a", total: nil))
    #expect(pager.total == nil)
    #expect(pager.canLoadMore)
}

@Test func pagerPrefetchesNearTheEndOnly() {
    var pager = U3ChatPhotosPager()
    #expect(!pager.shouldPrefetch(at: "p0"))
    let items = (0..<30).map { photo("p\($0)", date(12, 19, 20, 0).addingTimeInterval(TimeInterval(-60 * $0))) }
    pager.apply(U3ChatPhotosPage(items: items, nextCursor: "p29", total: 90))
    #expect(pager.items.first?.id == "p0")
    #expect(!pager.shouldPrefetch(at: "p17"))
    #expect(pager.shouldPrefetch(at: "p18"))
    #expect(pager.shouldPrefetch(at: "p29"))
    #expect(!pager.shouldPrefetch(at: "missing"))
    pager.apply(U3ChatPhotosPage(items: [], nextCursor: nil, total: 90))
    #expect(!pager.shouldPrefetch(at: "p29"))
}

@Test func recallAndBlockTakePicturesOutAtOnce() {
    var pager = U3ChatPhotosPager()
    pager.apply(U3ChatPhotosPage(items: [
        photo("a", date(12, 19, 20, 0)),
        photo("b", date(12, 19, 19, 0), sender: "u3-lin"),
        photo("c", date(12, 19, 18, 0), sender: "u3-lin")
    ], nextCursor: nil, total: 3))
    pager.remove(id: "a")
    #expect(pager.items.map(\.id) == ["b", "c"])
    #expect(pager.total == 2)
    pager.remove(id: "missing")
    #expect(pager.total == 2)
    pager.block(senderID: "u3-lin")
    #expect(pager.items.isEmpty)
    #expect(pager.total == 0)
    #expect(pager.blocked.contains("u3-lin"))
}

#if DEBUG
@Test func serverListPagesUntilTheEnd() async throws {
    let source = U3ChatPhotosSamples.mediaSource()
    var pager = U3ChatPhotosPager(blocked: U3ChatPhotosSamples.blocked)
    pager.apply(try await source.page(before: nil, limit: 20))
    #expect(pager.items.count == 20)
    #expect(pager.total == 48)
    var rounds = 0
    while pager.canLoadMore && rounds < 10 {
        pager.apply(try await source.page(before: pager.cursor, limit: 20))
        rounds += 1
    }
    #expect(rounds == 2)
    #expect(pager.items.count == 48)
    #expect(Set(pager.items.map(\.id)).count == 48)
    #expect(pager.items == pager.items.sorted(by: U3ChatPhotosItem.newestFirst))
}

@Test func loadedMessagesListEveryShownPictureWithoutATotal() async throws {
    let source = U3ChatPhotosSamples.messagesSource()
    var pager = U3ChatPhotosPager(blocked: U3ChatPhotosSamples.blocked)
    pager.apply(try await source.page(before: nil, limit: U3ChatPhotosPager.pageSize))
    var rounds = 0
    while pager.canLoadMore && rounds < 10 {
        pager.apply(try await source.page(before: pager.cursor, limit: U3ChatPhotosPager.pageSize))
        rounds += 1
    }
    #expect(pager.total == nil)
    #expect(pager.items.count == 48)
    #expect(!pager.items.contains { $0.moderation != .visible || $0.senderID == "u3-blocked" })
}
#endif

// MARK: - Building the list from messages

private func messages(_ count: Int) -> [U3ChatPhotosMessage] {
    (0..<count).map { index in
        U3ChatPhotosMessage(id: "m\(index)", senderID: "u3-zhou", senderName: "老周", isMine: false,
                            sentAt: date(12, 19, 10, 0).addingTimeInterval(TimeInterval(60 * index)),
                            content: index.isMultiple(of: 2) ? .picture(.asset("fe-night.jpg"), width: 1080, height: 1440) : .other)
    }
}

private actor Calls {
    private(set) var count = 0
    func bump() { count += 1 }
}

/// Older messages before `before` (oldest first), `limit` at a time; nil cursor once the start is reached.
private func olderFetch(_ older: [U3ChatPhotosMessage], calls: Calls) -> U3ChatPhotosMessagesSource.FetchOlder {
    { before, limit in
        await calls.bump()
        let end = before.flatMap { id in older.firstIndex { $0.id == id } } ?? older.count
        let start = max(0, end - limit)
        let batch = Array(older[start..<end])
        return U3ChatPhotosMessageBatch(messages: batch, olderCursor: start > 0 ? batch.first?.id : nil)
    }
}

@Test func onlyLoadedMessagesWhenOlderCannotBeRead() async throws {
    let all = messages(10)
    let source = U3ChatPhotosMessagesSource(loaded: Array(all.suffix(4)), fetchOlder: nil)
    let page = try await source.page(before: nil, limit: 60)
    #expect(page.items.map(\.messageID) == ["m8", "m6"])
    #expect(page.items.first?.id == "msg-m8")
    #expect(page.nextCursor == nil)
    #expect(page.total == nil)
}

@Test func olderMessagesAreReadUntilAPageIsFull() async throws {
    let all = messages(10)
    let calls = Calls()
    let source = U3ChatPhotosMessagesSource(loaded: Array(all.suffix(4)), messagesPerFetch: 2,
                                            fetchOlder: olderFetch(Array(all.prefix(6)), calls: calls))
    let first = try await source.page(before: nil, limit: 3)
    #expect(first.items.map(\.messageID) == ["m8", "m6", "m4"])
    #expect(first.nextCursor == "m4")
    #expect(await calls.count == 1)

    let second = try await source.page(before: first.nextCursor, limit: 3)
    #expect(second.items.map(\.messageID) == ["m2", "m0"])
    #expect(second.nextCursor == nil)
    #expect(await calls.count == 3)
}

@Test func aFullLoadedPageDoesNotReadOlderMessages() async throws {
    let all = messages(10)
    let calls = Calls()
    let source = U3ChatPhotosMessagesSource(loaded: Array(all.suffix(6)), fetchOlder: olderFetch(Array(all.prefix(4)), calls: calls))
    let page = try await source.page(before: nil, limit: 2)
    #expect(page.items.map(\.messageID) == ["m8", "m6", "m4"])
    #expect(page.nextCursor == "m4")
    #expect(await calls.count == 0)
}

@Test func aChatOfTextStopsAfterTheFetchLimit() async throws {
    let text = (0..<400).map { index in
        U3ChatPhotosMessage(id: "t\(index)", senderID: "u3-lin", senderName: "林野", isMine: false,
                            sentAt: date(12, 19, 8, 0).addingTimeInterval(TimeInterval(index)), content: .other)
    }
    let calls = Calls()
    let source = U3ChatPhotosMessagesSource(loaded: [], messagesPerFetch: 50, maxFetchesPerPage: 2,
                                            fetchOlder: olderFetch(text, calls: calls))
    let page = try await source.page(before: nil, limit: 10)
    #expect(page.items.isEmpty)
    #expect(page.nextCursor == "t300")
    #expect(await calls.count == 2)
}

@Test func aFailedReadReachesThePage() async {
    struct Offline: Error {}
    let source = U3ChatPhotosMessagesSource(loaded: [], fetchOlder: { _, _ in throw Offline() })
    await #expect(throws: Offline.self) {
        _ = try await source.page(before: nil, limit: 10)
    }
}

// MARK: - Blocks of 12 (a big day loads block by block)

@Test func aDayIsSplitIntoBlocksOfTwelve() {
    let ids = (0..<30).map { "p\($0)" }
    let blocks = U3ChatPhotosMosaic.blocks(ids)
    #expect(blocks.map(\.count) == [12, 12, 6])
    #expect(blocks.flatMap { $0 } == ids)
    #expect(U3ChatPhotosMosaic.blocks([String]()).isEmpty)
    #expect(U3ChatPhotosMosaic.blocks(["a"]).map(\.count) == [1])
    // The first block of 12: the 2 × 2 picture with two beside it, then three rows (five cell rows).
    #expect(U3ChatPhotosMosaic.height(width: 304, count: 12) == 508)
    #expect(U3ChatPhotosMosaic.rowsHeight(width: 304, count: 12) == 406)
}

@Test func laterBlocksAreRowsOfThree() {
    let frames = U3ChatPhotosMosaic.rowFrames(width: 304, count: 4)
    #expect(frames == [CGRect(x: 0, y: 0, width: 100, height: 100),
                       CGRect(x: 102, y: 0, width: 100, height: 100),
                       CGRect(x: 204, y: 0, width: 100, height: 100),
                       CGRect(x: 0, y: 102, width: 100, height: 100)])
    #expect(U3ChatPhotosMosaic.rowsHeight(width: 304, count: 4) == 202)
    #expect(U3ChatPhotosMosaic.rowsHeight(width: 304, count: 3) == 100)
    #expect(U3ChatPhotosMosaic.rowsHeight(width: 304, count: 0) == 0)
    #expect(U3ChatPhotosMosaic.rowFrames(width: 304, count: 0).isEmpty)
}

// MARK: - Store: reading on, offline and 重试

@MainActor
@Test func readsWithoutANewPictureStopAndOfferToLookFurther() async {
    let calls = Calls()
    let source = U3ChatPhotosMediaSource { _, _ in
        await calls.bump()
        let n = await calls.count
        return U3ChatPhotosPage(items: [], nextCursor: "c\(n)", total: nil)
    }
    let store = U3ChatPhotosStore(source: source, blocked: [])
    await store.start()
    #expect(await calls.count == U3ChatPhotosStore.readOnLimit)
    #expect(store.phase == .loaded) // not 还没有照片: older messages exist
    #expect(store.stalled)
    #expect(store.items.isEmpty)
    await store.loadMore() // 继续找更早的照片
    #expect(await calls.count == 2 * U3ChatPhotosStore.readOnLimit)
    #expect(store.stalled)
}

@MainActor
@Test func aReadThatFindsAPictureAfterTextClearsTheStall() async {
    let calls = Calls()
    let source = U3ChatPhotosMediaSource { _, _ in
        await calls.bump()
        let n = await calls.count
        if n < 3 { return U3ChatPhotosPage(items: [], nextCursor: "c\(n)", total: nil) }
        return U3ChatPhotosPage(items: [photo("a", date(12, 1, 9, 0))], nextCursor: nil, total: nil)
    }
    let store = U3ChatPhotosStore(source: source, blocked: [])
    await store.start()
    #expect(store.items.map(\.id) == ["a"])
    #expect(!store.stalled)
    #expect(store.phase == .loaded)
}

@MainActor
@Test func afterALostConnectionTryAgainLoadsOlderPictures() async {
    let calls = Calls()
    let source = U3ChatPhotosMediaSource { before, _ in
        await calls.bump()
        if await calls.count == 2 { throw URLError(.notConnectedToInternet) }
        if before == nil { return U3ChatPhotosPage(items: [photo("a", date(12, 19, 20, 0))], nextCursor: "a", total: nil) }
        return U3ChatPhotosPage(items: [photo("b", date(12, 12, 20, 0))], nextCursor: nil, total: nil)
    }
    let store = U3ChatPhotosStore(source: source, blocked: [])
    await store.start()
    #expect(store.items.map(\.id) == ["a"])
    await store.loadMore()
    #expect(store.offline)
    #expect(store.items.map(\.id) == ["a"])
    await store.loadMore() // the footer's 重试
    #expect(!store.offline)
    #expect(!store.moreFailed)
    #expect(store.items.map(\.id) == ["a", "b"])
    #expect(!store.pager.canLoadMore)
}

@MainActor
@Test func anEmptyChatSaysSo() async {
    let store = U3ChatPhotosStore(source: U3ChatPhotosMediaSource { _, _ in U3ChatPhotosPage(items: [], nextCursor: nil, total: 0) }, blocked: [])
    await store.start()
    #expect(store.phase == .empty)
    #expect(!store.stalled)
}
