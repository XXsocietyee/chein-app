import CheinRoute
import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

// lead-group (带队): the rules behind the page.

private let people = [
    LeadGroupPerson(id: "a", name: "林然", selfCheckedIn: true),
    LeadGroupPerson(id: "b", name: "乔乔", selfCheckedIn: true),
    LeadGroupPerson(id: "c", name: "周也", selfCheckedIn: false),
    LeadGroupPerson(id: "d", name: "小满", selfCheckedIn: false),
    LeadGroupPerson(id: "e", name: "阿宁", selfCheckedIn: false),
]

// MARK: three independent counts

@Test func leadGroupCountsAreIndependent() {
    var roll = LeadGroupRoll(people: people)
    roll.toggle("c", in: .gather)
    roll.toggle("a", in: .stop)
    #expect(roll.present(.gather) == 3)
    #expect(roll.present(.stop) == 1)
    #expect(roll.present(.end) == 0)
    roll.reset(.stop)
    #expect(roll.present(.stop) == 0)
    #expect(roll.present(.gather) == 3)
    for p in people { roll.toggle(p.id, in: .end) }
    #expect(roll.allHere(.end))
    #expect(!roll.allHere(.gather))
}

@Test func leadGroupSelfCheckInsAreMarkedAndCanBeCorrected() {
    var roll = LeadGroupRoll(people: people)
    #expect(roll.isHere("a", in: .gather))
    #expect(roll.isMarkedSelf(people[0], in: .gather))
    // Self check-ins count for 集合 only.
    #expect(!roll.isHere("a", in: .stop))
    #expect(!roll.isMarkedSelf(people[0], in: .stop))
    // The leader can correct a self check-in.
    let now = roll.toggle("a", in: .gather)
    #expect(now == false)
    #expect(!roll.isHere("a", in: .gather))
    // 重新点 goes back to the self check-ins.
    roll.reset(.gather)
    #expect(roll.isHere("a", in: .gather) && roll.isHere("b", in: .gather) && !roll.isHere("c", in: .gather))
}

@Test func leadGroupServerStateIsKept() {
    let roll = LeadGroupRoll(people: people, here: [.gather: ["c"], .stop: ["a", "b"]])
    #expect(roll.present(.gather) == 1)
    #expect(roll.present(.stop) == 2)
    #expect(roll.present(.end) == 0)
}

@Test func leadGroupMissingLine() {
    var roll = LeadGroupRoll(people: people)
    #expect(roll.missingLine(.gather, lang: .zh) == "未到：周也、小满、阿宁")
    #expect(roll.missingLine(.stop, lang: .zh) == "未到：林然、乔乔、周也 等 5 人")
    roll.toggle("e", in: .gather)
    #expect(roll.missingLine(.gather, lang: .zh) == "未到：周也、小满")
    roll.toggle("c", in: .gather); roll.toggle("d", in: .gather)
    #expect(roll.missingLine(.gather, lang: .zh) == "已到齐")
    var many = LeadGroupRoll(people: people, here: [.gather: []])
    many.toggle("a", in: .gather)
    #expect(many.missingLine(.gather, lang: .zh) == "未到：乔乔、周也、小满 等 4 人")
}

@Test func leadGroupPendingChangesReapplyAfterReload() {
    var roll = LeadGroupRoll(people: people, here: [.gather: ["a"]])
    roll.apply(.mark(count: .gather, personID: "c", here: true))
    roll.apply(.mark(count: .gather, personID: "a", here: false))
    #expect(roll.isHere("c", in: .gather) && !roll.isHere("a", in: .gather))
}

// MARK: outbox: once and in order

@Test @MainActor func leadGroupOutboxSendsOnceInOrder() async {
    var box = LeadGroupOutbox()
    box.add(.mark(count: .gather, personID: "c", here: true), id: "1")
    box.add(.step(stepID: "s1", done: true), id: "2")
    box.add(.countDone(count: .gather, present: 5, total: 5, reason: nil), id: "3")
    #expect(box.pending.map(\.seq) == [1, 2, 3])

    // Offline after the first: only "1" leaves, the rest wait in order.
    var sent: [String] = []
    var (delivered, last) = await LeadGroupFlush.run(box) { item in
        sent.append(item.id)
        return sent.count == 1 ? .sent(recipients: nil) : .offline
    }
    for id in delivered { box.delivered(id) }
    #expect(last == .offline)
    #expect(box.pending.map(\.id) == ["2", "3"])

    // A change made while offline goes behind the waiting ones.
    box.add(.step(stepID: "s2", done: true), id: "4")

    // Back online: the rest, in order; nothing twice.
    var wire: [String] = []
    (delivered, last) = await LeadGroupFlush.run(box) { item in
        wire.append(item.id)
        return .sent(recipients: nil)
    }
    for id in delivered { box.delivered(id) }
    #expect(wire == ["2", "3", "4"])
    #expect(box.isEmpty)
    #expect(last == .sent(recipients: nil))
    // The ids the server saw across both rounds: each once.
    let all = sent.filter { $0 == "1" } + wire
    #expect(Set(all).count == all.count)
}

@Test func leadGroupOutboxIgnoresAStaleDelivery() {
    var box = LeadGroupOutbox()
    box.add(.stop, id: "x")
    box.add(.resume, id: "y")
    box.delivered("y")
    #expect(box.pending.map(\.id) == ["x", "y"])
    box.delivered("x")
    #expect(box.pending.map(\.id) == ["y"])
}

@Test func leadGroupOutboxSurvivesEncoding() throws {
    var box = LeadGroupOutbox()
    box.add(.countDone(count: .end, present: 11, total: 12, reason: .leftEarly), id: "1")
    let data = try JSONEncoder().encode(box)
    var back = try JSONDecoder().decode(LeadGroupOutbox.self, from: data)
    #expect(back == box)
    // The sequence continues after a restart.
    let next = back.add(.resume, id: "2")
    #expect(next.seq == 2)
    // Only ids and counts: no name is stored.
    let text = String(decoding: data, as: UTF8.self)
    #expect(!text.contains("林然"))
}

// MARK: the evening

@Test func leadGroupMinutesLeftAcrossMidnight() {
    let m = { (s: String) in LeadGroupClock.minutes(s)! }
    #expect(LeadGroupClock.minutesLeft(now: m("19:24"), at: m("19:30")) == 6)
    #expect(LeadGroupClock.minutesLeft(now: m("23:50"), at: m("00:10")) == 20)
    #expect(LeadGroupClock.minutesLeft(now: m("00:05"), at: m("23:55")) == 0)
    #expect(LeadGroupClock.minutesLeft(now: m("19:35"), at: m("19:30")) == 0)
    #expect(LeadGroupClock.minutesLeft(now: m("21:00"), at: m("21:00")) == 0)
    #expect(LeadGroupClock.minutesLeft(now: m("18:40"), at: m("19:00")) == 20)
    #expect(LeadGroupClock.minutes("24:00") == nil)
    #expect(LeadGroupClock.minutes("7") == nil)
}

@Test func leadGroupTapChecksOffAndUndoes() {
    #expect(LeadGroupClock.tap(2, done: 2) == 3)   // the current line
    #expect(LeadGroupClock.tap(4, done: 2) == 5)   // a later line takes the ones before it
    #expect(LeadGroupClock.tap(1, done: 3) == 1)   // tap a done line again: undone
    #expect(LeadGroupClock.tap(0, done: 1) == 0)
}

// MARK: emergency numbers

@Test func leadGroupEmergencyTable() {
    #expect(LeadGroupEmergency.numbers(region: "CN").map(\.digits) == ["120", "110"])
    #expect(LeadGroupEmergency.numbers(region: "cn").map(\.digits) == ["120", "110"])
    #expect(LeadGroupEmergency.numbers(region: "US").map(\.digits) == ["911"])
    #expect(LeadGroupEmergency.numbers(region: "HK").map(\.digits) == ["999"])
    #expect(LeadGroupEmergency.numbers(region: "JP").map(\.digits) == ["119", "110"])
    // Not in the table: 112 only where it is valid.
    #expect(LeadGroupEmergency.numbers(region: "DE").map(\.digits) == ["112"])
    #expect(LeadGroupEmergency.numbers(region: "FR").map(\.digits) == ["112"])
    // Otherwise nothing is guessed: the page shows only the duty phone.
    #expect(LeadGroupEmergency.numbers(region: "ZZ").isEmpty)
    #expect(LeadGroupEmergency.numbers(region: "BR").isEmpty)
    #expect(LeadGroupEmergency.numbers(region: nil).isEmpty)
    #expect(LeadGroupEmergency.numbers(region: "").isEmpty)
    // Every number in the table is digits only.
    for (_, list) in LeadGroupEmergency.table {
        for n in list { #expect(n.digits.allSatisfy { $0.isNumber }) }
    }
}

@Test func leadGroupNoEventRegionGivesNoNumber() {
    // The phone's region setting is never used: without the event's region there is no number, only the plain line.
    #expect(LeadGroupEmergency.numbers(region: nil).isEmpty)
    #expect(LeadGroupEmergency.needsLocalLine(region: nil))
    #expect(LeadGroupEmergency.needsLocalLine(region: "BR"))
    #expect(!LeadGroupEmergency.needsLocalLine(region: "CN"))
    #expect(LeadGroupEmergency.localLine.zh == "拨当地的急救电话")
    #expect(!LeadGroupEmergency.localLine.zh.contains { $0.isNumber })
}

@Test func leadGroupTelURLKeepsDigitsOnly() {
    #expect(LeadGroupEmergency.telURL("120")?.absoluteString == "tel:120")
    #expect(LeadGroupEmergency.telURL("+86 21-1234 5678")?.absoluteString == "tel:+862112345678")
    #expect(LeadGroupEmergency.telURL("—") == nil)
}

// MARK: page

@Test func leadGroupDeclaresThePrototypeStates() {
    #expect(LeadGroupScreen.states == [
        "normal", "all-here", "last-count", "plan", "plan-done", "before-start", "stop", "holding", "stopped",
        "stop-failed", "no-duty-phone", "offline", "no-permission", "signed-out", "loading", "error", "not-open",
    ])
}

// MARK: store: reads never cross a change on its way

/// A server whose sends wait until the test lets them through.
@MainActor private final class LeadGroupSlowSource: LeadGroupSource {
    var serverHere: Set<String> = []
    var reads = 0
    var readsWhileSending = 0
    var sending = 0
    var gates: [CheckedContinuation<Void, Never>] = []
    var sentIDs: [String] = []
    var stoppedAt: Date?
    var account: String?
    var leadGroupAccountID: String? { account }
    /// Sends wait for `open()` only while this is true.
    var holds = true
    /// Ids the server refuses.
    var refuse: Set<String> = []
    /// The next N sends find no network.
    var offlineSends = 0

    func leadGroupEvening(eventID: Int) async -> CheinLoad<LeadGroupEvening> {
        reads += 1
        if sending > 0 { readsWhileSending += 1 }
        return .loaded(LeadGroupEvening(eventID: eventID, people: people, steps: [], stopNumber: 3,
                                        here: [.gather: serverHere], done: 0, dutyName: nil, dutyPhone: nil, region: "CN",
                                        stoppedAt: stoppedAt))
    }

    func leadGroupSend(eventID: Int, _ item: LeadGroupEnvelope) async -> LeadGroupSendResult {
        sending += 1
        if holds { await withCheckedContinuation { gates.append($0) } }
        if refuse.contains(item.id) { sending -= 1; return .refused }
        if offlineSends > 0 { offlineSends -= 1; sending -= 1; sentIDs.append("offline:" + item.id); return .offline }
        if case .mark(_, let id, let isHere) = item.change {
            if isHere { serverHere.insert(id) } else { serverHere.remove(id) }
        }
        sentIDs.append(item.id)
        sending -= 1
        return .sent(recipients: nil)
    }

    func open() { let g = gates; gates = []; g.forEach { $0.resume() } }
}

@MainActor private func settle(_ until: () -> Bool) async {
    for _ in 0..<2000 where !until() { await Task.yield() }
}

@Test @MainActor func leadGroupReloadWaitsForTheFlush() async {
    let source = LeadGroupSlowSource()
    source.serverHere = ["a", "b"]
    let store = LeadGroupStore(source: source, eventID: 7, fixedNow: 0)
    await store.load()
    #expect(source.reads == 1)
    #expect(!store.roll.isHere("c", in: .gather))

    // Mark 周也; the send is on its way and held.
    store.toggle(people[2])
    await settle { !source.gates.isEmpty }
    #expect(store.isFlushing)

    // Coming back to the page does not read again.
    await store.load()
    #expect(source.reads == 1)

    // 重试 while the send is held: no read now, one read after the send.
    await store.reload()
    #expect(source.reads == 1)
    source.open()
    await settle { !store.isFlushing }
    #expect(source.readsWhileSending == 0)
    #expect(source.reads == 2)
    #expect(store.roll.isHere("c", in: .gather))
    #expect(store.outbox.isEmpty)
}

@Test func leadGroupScreenStaysOnAcrossItsScreens() {
    var awake = LeadGroupAwakeCount()
    awake.hold()                 // the evening
    awake.hold()                 // the roll call is pushed …
    awake.release()              // … and the evening disappears under it
    #expect(awake.isOn)
    awake.hold()                 // back on the evening
    awake.release()              // the roll call is gone
    awake.hold()                 // the stop screen covers it
    awake.release()
    #expect(awake.isOn)
    awake.release()              // the stop screen closes …
    awake.hold(); awake.release() // … the evening appears, then the page is left
    #expect(!awake.isOn)
    awake.release()              // an extra release never goes below zero
    #expect(awake.holders == 0)
}

@Test @MainActor func leadGroupAStopThatIsOnSurvivesReopening() async {
    let source = LeadGroupSlowSource()
    source.stoppedAt = Date(timeIntervalSince1970: 0)
    let store = LeadGroupStore(source: source, eventID: 7, fixedNow: 0)
    await store.load()
    #expect(store.isStopped)

    let calm = LeadGroupSlowSource()
    let other = LeadGroupStore(source: calm, eventID: 7, fixedNow: 0)
    await other.load()
    #expect(!other.isStopped)
}

@Test @MainActor func leadGroupGoesOnAfterARefusedChange() async {
    let source = LeadGroupSlowSource()
    source.holds = false
    let store = LeadGroupStore(source: source, eventID: 7, fixedNow: 0)
    await store.load()
    // Three changes made offline-style: queue them first, then flush once.
    store.toggle(people[2])
    store.toggle(people[3])
    store.toggle(people[4])
    await settle { !store.isFlushing && store.outbox.isEmpty }
    let ids = source.sentIDs
    #expect(ids.count == 3)

    // Now the server refuses the first of the next three: it is dropped, the page reads once, the other two still go.
    let before = source.reads
    store.toggle(people[2])
    store.toggle(people[3])
    store.toggle(people[4])
    if let first = store.outbox.head?.id { source.refuse = [first] }
    await settle { !store.isFlushing && store.outbox.isEmpty }
    #expect(store.outbox.isEmpty)
    #expect(source.sentIDs.count == ids.count + 2)
    #expect(source.reads == before + 1)
}

@Test @MainActor func leadGroupSendAgainIsTheSameMessage() async {
    let source = LeadGroupSlowSource()
    source.holds = false
    let store = LeadGroupStore(source: source, eventID: 7, fixedNow: 0)
    await store.load()
    source.offlineSends = 1
    await store.sendStop()
    #expect(store.stop == .failed)
    await store.sendStop()          // 重试
    #expect(store.isStopped)
    #expect(source.sentIDs.count == 2)
    let first = source.sentIDs[0].replacingOccurrences(of: "offline:", with: "")
    #expect(source.sentIDs[1] == first)

    // A new stop after 继续走 is a new message.
    let resumed = await store.resume()
    #expect(resumed)
    await store.sendStop()
    #expect(source.sentIDs.last != first)
}

@Test func leadGroupCountAgainAsksWhenSomebodyIsCounted() {
    var roll = LeadGroupRoll(people: people)
    #expect(roll.resetNeedsConfirm(.gather))       // the self check-ins are counted
    #expect(!roll.resetNeedsConfirm(.stop))        // nobody yet: no question
    roll.toggle("a", in: .stop)
    #expect(roll.resetNeedsConfirm(.stop))
}

@Test func leadGroupOutboxIsKeptPerAccountAndClearedAtSignOut() throws {
    let suite = "lead-group-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var box = LeadGroupOutbox()
    box.add(.mark(count: .gather, personID: "c", here: true), id: "1")

    LeadGroupOutboxStore.write(box, account: "41", eventID: 7, defaults: defaults)
    #expect(LeadGroupOutboxStore.read(account: "41", eventID: 7, defaults: defaults) == box)
    // The next person on this phone does not get them.
    #expect(LeadGroupOutboxStore.read(account: "42", eventID: 7, defaults: defaults).isEmpty)
    // Without an account nothing is stored.
    LeadGroupOutboxStore.write(box, account: nil, eventID: 8, defaults: defaults)
    #expect(!defaults.dictionaryRepresentation().keys.contains { $0.hasSuffix(".8") && $0.hasPrefix(LeadGroupOutboxStore.prefix) })

    // Sign-out: everything under the prefix is gone; other keys stay.
    defaults.set("keep", forKey: "other.key")
    LeadGroupOutboxStore.clearAll(defaults: defaults)
    #expect(LeadGroupOutboxStore.read(account: "41", eventID: 7, defaults: defaults).isEmpty)
    #expect(defaults.string(forKey: "other.key") == "keep")
    // App/AppSession.swift clears by this exact prefix.
    #expect(LeadGroupOutboxStore.prefix == "lead-group.outbox.")
}

@Test @MainActor func leadGroupOutboxSurvivesAnExpiredSession() async {
    // A real (not sample) store, so the outbox goes to UserDefaults under the account.
    let eventID = Int.random(in: 1_000_000...9_000_000)
    defer { UserDefaults.standard.removeObject(forKey: LeadGroupOutboxStore.key(account: "41", eventID: eventID)) }
    let before = LeadGroupSlowSource()
    before.account = "41"
    before.holds = false
    before.offlineSends = 100
    let store = LeadGroupStore(source: before, eventID: eventID, fixedNow: nil)
    await store.load()
    store.toggle(people[2])
    await settle { !store.isFlushing && store.offline }
    #expect(store.outbox.count == 1)

    // The session expires: nothing is cleared (only sign-out clears). The same account signs in again.
    let after = LeadGroupSlowSource()
    after.account = "41"
    after.holds = false
    after.offlineSends = 100
    let again = LeadGroupStore(source: after, eventID: eventID, fixedNow: nil)
    await again.load()
    #expect(again.outbox.count == 1)
    #expect(again.roll.isHere("c", in: .gather))

    // Another account on the same phone sees nothing.
    let other = LeadGroupSlowSource()
    other.account = "42"
    other.holds = false
    other.offlineSends = 100
    let stranger = LeadGroupStore(source: other, eventID: eventID, fixedNow: nil)
    await stranger.load()
    #expect(stranger.outbox.isEmpty)
}

@Test @MainActor func leadGroupChangesStayWithTheAccountThePageLoadedWith() async {
    let eventID = Int.random(in: 1_000_000...9_000_000)
    defer {
        UserDefaults.standard.removeObject(forKey: LeadGroupOutboxStore.key(account: "41", eventID: eventID))
        UserDefaults.standard.removeObject(forKey: LeadGroupOutboxStore.key(account: "42", eventID: eventID))
    }
    let source = LeadGroupSlowSource()
    source.account = "41"
    source.holds = false
    source.offlineSends = 100
    let store = LeadGroupStore(source: source, eventID: eventID, fixedNow: nil)
    await store.load()
    store.toggle(people[2])
    await settle { !store.isFlushing && store.offline }
    #expect(LeadGroupOutboxStore.read(account: "41", eventID: eventID).count == 1)

    // Another account signs in while the page is still open.
    source.account = "42"
    let sendsBefore = source.sentIDs.count
    store.toggle(people[3])
    await settle { !store.isFlushing }
    #expect(!store.accountUnchanged)
    // Not filed under the new account, and the first account's file is not overwritten.
    #expect(LeadGroupOutboxStore.read(account: "42", eventID: eventID).isEmpty)
    #expect(LeadGroupOutboxStore.read(account: "41", eventID: eventID).count == 1)
    // Nor sent under the new account.
    #expect(source.sentIDs.count == sendsBefore)
}
