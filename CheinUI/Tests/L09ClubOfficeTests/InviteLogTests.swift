import Foundation
import Testing
@testable import L09ClubOffice

// invite-log (ui2-1222): grouping into stations and attempts, entry order, what can be withdrawn,
// 再提醒一次 once a day across midnight in the event's time zone, and the count in the title.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, in zone: TimeZone = shanghai) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func rec(_ id: Int, station: Int?, _ name: String, _ status: InviteLogRecord.Status, sent: Date,
                 handled: Date? = nil, reason: String? = nil, expires: Date? = nil) -> InviteLogRecord {
    InviteLogRecord(id: id, stationID: station, merchantName: name, status: status, sentAt: sent, sentBy: "林然",
                    handledAt: handled, reason: reason, expiresAt: expires)
}

private func snap(_ records: [InviteLogRecord], stations: Int = 4, reminders: [InviteLogReminder] = [],
                  canDirect: Bool = true, zone: TimeZone = shanghai) -> InviteLogSnapshot {
    InviteLogSnapshot(sessionText: "12月25日 周五", timeZone: zone,
                      stations: (1...stations).reversed().map { InviteLogStationRef(id: 100 + $0, number: $0) },
                      records: records, reminders: reminders, canDirect: canDirect)
}

/// The drawing: 1 taken, 2 taken after a decline, 3 waiting after an expiry and a withdrawal, 4 untouched.
private let drawing: [InviteLogRecord] = [
    rec(6, station: 103, "街角酒馆", .pending, sent: at(22, 10, 12)),
    rec(1, station: 101, "拾光咖啡", .accepted, sent: at(15, 10), handled: at(15, 18, 20)),
    rec(3, station: 102, "苏河面馆", .accepted, sent: at(15, 11), handled: at(16, 9, 40)),
    rec(2, station: 102, "幸福里花店", .declined, sent: at(14, 9, 30), handled: at(14, 20, 5), reason: "那天店里有包场"),
    rec(5, station: 103, "夜泊小馆", .withdrawn, sent: at(19, 15, 20), handled: at(21, 10, 30)),
    rec(4, station: 103, "渡口书店", .expired, sent: at(16, 10), handled: nil, expires: at(19, 10))
]

// MARK: Grouping

@Test func groupsIntoStationsInRouteOrderWithAttemptsOldestFirst() {
    let stations = InviteLogGrouping.stations(snap(drawing))
    #expect(stations.map(\.number) == [1, 2, 3, 4])
    #expect(stations[1].attempts.map(\.id) == [2, 3])
    #expect(stations[2].attempts.map(\.id) == [4, 5, 6])
    #expect(stations[3].attempts.isEmpty)
}

@Test func theCurrentOneIsLastAndEarlierOnesAreStruck() {
    let stations = InviteLogGrouping.stations(snap(drawing))
    #expect(stations[0].current?.id == 1 && stations[0].isTaken)
    #expect(stations[1].current?.id == 3 && stations[1].earlier.map(\.id) == [2])
    #expect(stations[2].current?.id == 6 && stations[2].isWaiting)
    #expect(stations[2].earlier.map(\.id) == [4, 5])
    #expect(stations[3].current == nil && stations[3].isUntouched)
}

@Test func anAcceptedInvitationStaysCurrentEvenIfALaterOneLapsed() {
    let records = [
        rec(1, station: 101, "A", .accepted, sent: at(10, 9), handled: at(10, 12)),
        rec(2, station: 101, "B", .superseded, sent: at(11, 9), handled: at(10, 12))
    ]
    let station = InviteLogGrouping.stations(snap(records, stations: 1))[0]
    #expect(station.current?.id == 1)
    #expect(station.earlier.map(\.id) == [2])
    #expect(station.word == .accepted)
}

@Test func aStationWhoseLastInvitationFailedHasNoCurrentAndSaysWhatHappened() {
    let records = drawing.map { $0.id == 6 ? rec(6, station: 103, "街角酒馆", .withdrawn, sent: at(22, 10, 12), handled: at(22, 11, 30)) : $0 }
    let station = InviteLogGrouping.stations(snap(records))[2]
    #expect(station.current == nil)
    #expect(station.earlier.map(\.id) == [4, 5, 6])
    #expect(station.word == .withdrawn)
    #expect(InviteLogGrouping.stations(snap(drawing))[3].word == .none)
}

@Test func statusWordsAreTheDirectorDeskWords() {
    #expect(InviteLogWord.invited.copy.zh == "已邀请")
    #expect(InviteLogWord.accepted.copy.zh == "已接受")
    #expect(InviteLogWord.declined.copy.zh == "已拒绝")
    #expect(InviteLogWord.withdrawn.copy.zh == "已撤回")
    #expect(InviteLogWord.expired.copy.zh == "已过期")
    #expect(InviteLogWord.none.copy.zh == "未邀请")
    #expect(InviteLogWord.invited.rowCopy.zh == "待回复")
}

@Test func recordsWithoutAStationOrForAnotherStationAreLeftOut() {
    let records = drawing + [rec(9, station: nil, "老店", .pending, sent: at(20, 9)), rec(10, station: 999, "别处", .pending, sent: at(20, 9))]
    let ids = InviteLogGrouping.stations(snap(records)).flatMap { $0.attempts.map(\.id) }
    #expect(!ids.contains(9) && !ids.contains(10))
}

@Test func serverStatusMapsOntoTheDeskInvitationModel() {
    #expect(rec(1, station: 1, "A", .pending, sent: at(1, 1)).deskStatus == .pending)
    #expect(rec(1, station: 1, "A", .withdrawn, sent: at(1, 1)).deskStatus == .revoked)
    #expect(rec(1, station: 1, "A", .superseded, sent: at(1, 1)).deskStatus == .expired)
}

// MARK: Title

@Test func titleCountsTheStationsNobodyHasTakenYet() {
    let stations = InviteLogGrouping.stations(snap(drawing))
    #expect(InviteLogGrouping.openCount(stations) == 2)
    #expect(InviteLogGrouping.title(stations).zh == "2 站待承接")
    #expect(InviteLogGrouping.title(InviteLogGrouping.stations(snap([]))).zh == "4 站待承接")
    let all = drawing.map { $0.id == 6 ? rec(6, station: 103, "街角酒馆", .accepted, sent: at(22, 10, 12), handled: at(22, 11)) : $0 }
        + [rec(7, station: 104, "老码头茶室", .accepted, sent: at(20, 9), handled: at(20, 13))]
    #expect(InviteLogGrouping.openCount(InviteLogGrouping.stations(snap(all))) == 0)
    #expect(InviteLogGrouping.title(InviteLogGrouping.stations(snap(all))).zh == "全部已承接")
}

// MARK: Entries

@Test func entriesAreNewestFirstAndAnExpiryIsASystemEntry() {
    let station = InviteLogGrouping.stations(snap(drawing))[2]
    let entries = InviteLogTimeline.entries(station, reminders: [])
    #expect(entries.map(\.kind) == [.invite, .withdraw, .invite, .expire, .invite])
    #expect(entries.map(\.record.id) == [6, 5, 5, 4, 4])
    #expect(entries[3].actor == .system)
    #expect(entries[3].at == at(19, 10))
    #expect(entries[3].word.zh == "已过期" && entries[3].record.merchantName == "渡口书店")
    #expect(entries[1].word.zh == "已撤回" && entries[1].record.merchantName == "夜泊小馆")
}

@Test func aDeclineCarriesItsReasonAndTheMerchantAsActor() {
    let station = InviteLogGrouping.stations(snap(drawing))[1]
    let entries = InviteLogTimeline.entries(station, reminders: [])
    let decline = entries.first { $0.kind == .decline }
    #expect(decline?.reason == "那天店里有包场")
    #expect(decline?.actor == .merchant)
    #expect(entries.map(\.kind) == [.accept, .invite, .decline, .invite])
}

@Test func sameMinuteKeepsTheLaterStepOfAnInvitationOnTop() {
    let records = [rec(1, station: 101, "A", .accepted, sent: at(22, 10), handled: at(22, 10))]
    let entries = InviteLogTimeline.entries(InviteLogGrouping.stations(snap(records, stations: 1))[0], reminders: [])
    #expect(entries.map(\.kind) == [.accept, .invite])
}

@Test func anEntryWithoutAServerTimeSitsRightAboveItsInvitation() {
    let records = [
        rec(1, station: 101, "A", .declined, sent: at(10, 9), handled: nil),
        rec(2, station: 101, "B", .pending, sent: at(12, 9))
    ]
    let entries = InviteLogTimeline.entries(InviteLogGrouping.stations(snap(records, stations: 1))[0], reminders: [])
    #expect(entries.map(\.kind) == [.invite, .decline, .invite])
    #expect(entries[1].at == nil)
}

@Test func remindersAreEntriesOfTheirInvitation() {
    let reminders = [InviteLogReminder(inviteID: 6, at: at(22, 11, 40), by: "林然")]
    let entries = InviteLogTimeline.entries(InviteLogGrouping.stations(snap(drawing))[2], reminders: reminders)
    #expect(entries.first?.kind == .remind)
    #expect(entries.first?.word.zh == "已提醒" && entries.first?.record.merchantName == "街角酒馆")
}

// MARK: Withdraw

@Test func onlyAWaitingInvitationCanBeWithdrawnByADirector() {
    for status: InviteLogRecord.Status in [.accepted, .declined, .withdrawn, .superseded, .expired] {
        #expect(InviteLogRules.canWithdraw(rec(1, station: 101, "A", status, sent: at(1, 1)), canDirect: true) == false)
    }
    #expect(InviteLogRules.canWithdraw(rec(1, station: 101, "A", .pending, sent: at(1, 1)), canDirect: true))
    #expect(InviteLogRules.canWithdraw(rec(1, station: 101, "A", .pending, sent: at(1, 1)), canDirect: false) == false)
}

@Test func theWithdrawButtonSitsOnTheNewestEntryOfTheWaitingInvitation() {
    let stations = InviteLogGrouping.stations(snap(drawing))
    let waiting = InviteLogTimeline.entries(stations[2], reminders: [])
    #expect(InviteLogRules.withdrawEntryID(waiting, station: stations[2], canDirect: true) == waiting[0].id)
    #expect(InviteLogRules.withdrawEntryID(waiting, station: stations[2], canDirect: false) == nil)
    let taken = InviteLogTimeline.entries(stations[1], reminders: [])
    #expect(InviteLogRules.withdrawEntryID(taken, station: stations[1], canDirect: true) == nil)
    let reminded = InviteLogTimeline.entries(stations[2], reminders: [InviteLogReminder(inviteID: 6, at: at(22, 11), by: nil)])
    #expect(InviteLogRules.withdrawEntryID(reminded, station: stations[2], canDirect: true) == reminded[0].id)
    #expect(InviteLogRules.armedSeconds == 3)
}

// MARK: Once a day

@Test func remindOnceADayAcrossMidnightInTheEventTimeZone() {
    let waiting = rec(6, station: 103, "街角酒馆", .pending, sent: at(21, 10))
    let sent = [InviteLogReminder(inviteID: 6, at: at(22, 23, 50), by: "林然")]
    // Same Shanghai day: no.
    #expect(InviteLogRules.canRemind(waiting, reminders: sent, now: at(22, 23, 59), timeZone: shanghai, canDirect: true) == false)
    // Ten minutes later, past midnight in Shanghai: yes.
    #expect(InviteLogRules.canRemind(waiting, reminders: sent, now: at(23, 0, 0), timeZone: shanghai, canDirect: true))
    // The same two instants counted in Los Angeles are the same day there (morning of the 22nd): no.
    #expect(InviteLogRules.canRemind(waiting, reminders: sent, now: at(23, 0, 0), timeZone: losAngeles, canDirect: true) == false)
    // Nothing sent yet: yes. Another invitation's reminder does not count.
    #expect(InviteLogRules.canRemind(waiting, reminders: [], now: at(22, 12), timeZone: shanghai, canDirect: true))
    let other = [InviteLogReminder(inviteID: 99, at: at(22, 11), by: nil)]
    #expect(InviteLogRules.canRemind(waiting, reminders: other, now: at(22, 12), timeZone: shanghai, canDirect: true))
}

@Test func remindNeedsAWaitingInvitationAndTheDirectorRight() {
    let accepted = rec(1, station: 101, "A", .accepted, sent: at(21, 10))
    #expect(InviteLogRules.canRemind(accepted, reminders: [], now: at(22, 12), timeZone: shanghai, canDirect: true) == false)
    let waiting = rec(6, station: 103, "B", .pending, sent: at(21, 10))
    #expect(InviteLogRules.canRemind(waiting, reminders: [], now: at(22, 12), timeZone: shanghai, canDirect: false) == false)
}

// MARK: Time text

@Test func timeTextIsCountedInTheEventTimeZone() {
    let now = at(22, 12)
    #expect(InviteLogTime.text(at(22, 10, 12), now: now, timeZone: shanghai)?.zh == "今天 10:12")
    #expect(InviteLogTime.text(at(21, 10, 30), now: now, timeZone: shanghai)?.zh == "昨天 10:30")
    #expect(InviteLogTime.text(at(19, 10), now: now, timeZone: shanghai)?.zh == "12月19日 10:00")
    #expect(InviteLogTime.text(now.addingTimeInterval(-20), now: now, timeZone: shanghai)?.zh == "刚刚")
    #expect(InviteLogTime.text(nil, now: now, timeZone: shanghai) == nil)
    // 00:30 on the 23rd in Shanghai is still the 22nd in Los Angeles.
    #expect(InviteLogTime.text(at(23, 0, 30), now: at(23, 1), timeZone: losAngeles)?.zh == "今天 08:30")
}

// MARK: Merchant picker

@Test func theMerchantPickerOpensWithTheSessionAndTheStation() {
    #expect(InviteLogRules.pickerLink(topicID: 42, stationID: 103) == "club-director?state=merchant-invite&topicId=42&stationId=103")
    #expect(InviteLogRules.pickerLink(topicID: nil, stationID: 103) == "club-director?state=merchant-invite&stationId=103")
    #expect(InviteLogRules.pickerLink(topicID: 0, stationID: 7) == "club-director?state=merchant-invite&stationId=7")
}

// MARK: Past its time, before the server's expiry task ran

@Test func aWaitingInvitationPastItsTimeIsExpiredFromThatInstant() {
    let due = at(25, 10, 12)
    let records = [
        rec(5, station: 103, "夜泊小馆", .withdrawn, sent: at(19, 15, 20), handled: at(21, 10, 30)),
        rec(6, station: 103, "街角酒馆", .pending, sent: at(22, 10, 12), expires: due)
    ]
    // One second before: still waiting, 撤回 on the newest entry.
    let before = InviteLogGrouping.stations(snap(records, stations: 3), now: due.addingTimeInterval(-1))[2]
    #expect(before.isWaiting && before.current?.id == 6 && before.word == .invited)
    let waiting = InviteLogTimeline.entries(before, reminders: [])
    #expect(InviteLogRules.withdrawEntryID(waiting, station: before, canDirect: true) == waiting[0].id)
    #expect(InviteLogRules.canRemind(before.current!, reminders: [], now: due.addingTimeInterval(-1), timeZone: shanghai, canDirect: true))

    // At the instant and after: 已过期, a 系统 entry at expireTime, nothing to withdraw or remind, 再找一家 (no current).
    for now in [due, due.addingTimeInterval(60)] {
        let after = InviteLogGrouping.stations(snap(records, stations: 3), now: now)[2]
        #expect(after.current == nil && !after.isWaiting)
        #expect(after.word == .expired)
        #expect(after.earlier.map(\.id) == [5, 6])
        let entries = InviteLogTimeline.entries(after, reminders: [])
        #expect(entries.first?.kind == .expire)
        #expect(entries.first?.actor == .system)
        #expect(entries.first?.at == due)
        #expect(InviteLogRules.withdrawEntryID(entries, station: after, canDirect: true) == nil)
        let expired = after.attempts.first { $0.id == 6 }!
        #expect(InviteLogRules.canWithdraw(expired, canDirect: true) == false)
        #expect(InviteLogRules.canRemind(expired, reminders: [], now: now, timeZone: shanghai, canDirect: true) == false)
    }
    // Without `now` the server's row is taken as it is.
    #expect(InviteLogGrouping.stations(snap(records, stations: 3))[2].isWaiting)
}

@Test func onlyAWaitingRowIsProjected() {
    let late = at(30, 9)
    let accepted = rec(1, station: 101, "A", .accepted, sent: at(20, 9), handled: at(20, 10), expires: at(23, 9))
    #expect(accepted.projected(at: late) == accepted)
    let noExpiry = rec(2, station: 101, "B", .pending, sent: at(20, 9))
    #expect(noExpiry.projected(at: late) == noExpiry)
}

// MARK: Account changes

@Test func anotherAccountOrSessionNeedsAFreshRead() {
    let mine = InviteLogRules.readKey(topicID: 42, account: "7")
    #expect(mine == InviteLogRules.readKey(topicID: 42, account: "7"))
    #expect(mine != InviteLogRules.readKey(topicID: 42, account: "8"))
    #expect(mine != InviteLogRules.readKey(topicID: 42, account: nil))
    #expect(mine != InviteLogRules.readKey(topicID: 43, account: "7"))
    // An empty account id is still a signed-in account, never the signed-out key.
    #expect(InviteLogRules.readKey(topicID: 42, account: "") != InviteLogRules.readKey(topicID: 42, account: nil))
}
