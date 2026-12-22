import Foundation
import Testing
@testable import L09ClubOffice

// O10 (12-24): 导演台 live — newest reply wins, change announcements, merchant invitations with an audit trail,
// and a guide recommendation never grants director permissions.

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private func hours(_ h: Double) -> Date { start.addingTimeInterval(h * 3600) }
private func failure<T>(_ result: Result<T, L09InviteError>) -> L09InviteError? {
    if case .failure(let error) = result { return error }
    return nil
}

private func team(_ id: String, _ state: L09BoardTeamState, done: Int, issue: String? = nil) -> L09BoardTeam {
    L09BoardTeam(id: id, name: "T\(id)", state: state, done: done, total: 8, whereText: nil, elapsedText: nil,
                 memberCount: 4, updatedText: nil, issue: issue)
}

private func liveBoard(_ teams: [L09BoardTeam]) -> L09LiveBoard {
    L09LiveBoard(title: nil, running: true, ended: false, stopGlyphs: [], teams: teams, checkedIn: nil, expected: nil)
}

@Test func onlyTheNewestRefreshIsApplied() {
    var sequencer = L09BoardSequencer()
    let poll = sequencer.next()
    let manual = sequencer.next()
    do { let r0 = sequencer.accept(manual); #expect(r0) }
    do { let r0 = sequencer.accept(poll); #expect(r0 == false) }
    do { let r0 = sequencer.accept(manual); #expect(r0 == false) }
    do { let r0 = sequencer.accept(99); #expect(r0 == false) }
    let later = sequencer.next()
    do { let r0 = sequencer.accept(later); #expect(r0) }
}

@Test func boardChangesAreOnePerTeam() {
    let old = liveBoard([team("1", .moving, done: 2), team("2", .answering, done: 3), team("3", .moving, done: 1),
                         team("4", .notStarted, done: 0)])
    let new = liveBoard([team("1", .finished, done: 8), team("2", .answering, done: 4),
                         team("3", .moving, done: 1, issue: "SOS"), team("5", .notStarted, done: 0)])
    let changes = L09BoardDiff.changes(from: old, to: new)
    #expect(changes.map(\.kind) == [.state(from: .moving, to: .finished), .progress(from: 3, to: 4), .issue("SOS"),
                                    .joined, .gone])
    #expect(L09BoardDiff.changes(from: nil, to: new).isEmpty)
    #expect(L09BoardDiff.changes(from: new, to: new).isEmpty)
    #expect(L09BoardDiff.announcement([]) == nil)
    let line = L09BoardDiff.announcement(changes)
    #expect(line?.zh == "T1 已完成，T2 完成第 4 站，T3 · SOS，另有 2 队更新")
    #expect(line?.en == "T1 finished, T2 cleared stop 4, T3 · SOS, 2 more updated")
}

@Test func aGuideRecommendationNeverGrantsTheDesk() {
    #expect(L09DeskAccess.canDirect([.owner]))
    #expect(L09DeskAccess.canDirect([.admin(director: true)]))
    #expect(L09DeskAccess.canDirect([.admin(director: false)]) == false)
    #expect(L09DeskAccess.canDirect([.guideRecommended]) == false)
    #expect(L09DeskAccess.canDirect([.guideRecommended, .guideCertified, .member]) == false)
    #expect(L09DeskAccess.canDirect([.guideRecommended, .admin(director: false)]) == false)
    var book = L09InviteBook()
    do { let r0 = book.send(merchant: "m1", stop: "s3", by: "g", grants: [.guideRecommended], at: start); #expect(failure(r0) == .notDirector) }
    #expect(book.invites.isEmpty && book.audit.isEmpty)
}

@Test func inviteAcceptKeepsAnAuditTrail() throws {
    var book = L09InviteBook()
    let id = try book.send(merchant: "m1", stop: "s3", by: "d1", grants: [.owner], at: start).get()
    #expect(book.invite(id)?.status == .pending)
    do { let r0 = book.send(merchant: "m1", stop: "s3", by: "d1", grants: [.owner], at: hours(1)); #expect(failure(r0) == .alreadyInvited) }
    do { let r0 = book.answer(id, merchant: "m2", accept: true, at: hours(1)); #expect(failure(r0) == .notThisMerchant) }
    do { let r0 = book.answer(id, merchant: "m1", accept: true, at: hours(2)); #expect(failure(r0) == nil) }
    #expect(book.invite(id)?.status == .accepted)
    // Answered: no revoke, no second answer, the stop is taken.
    do { let r0 = book.revoke(id, by: "d1", grants: [.owner], at: hours(3)); #expect(failure(r0) == .notPending) }
    do { let r0 = book.answer(id, merchant: "m1", accept: false, at: hours(3)); #expect(failure(r0) == .notPending) }
    do { let r0 = book.send(merchant: "m2", stop: "s3", by: "d1", grants: [.owner], at: hours(3)); #expect(failure(r0) == .stopTaken) }
    #expect(book.audit.map(\.action) == [.invite, .accept])
    #expect(book.audit.map(\.actor) == [.director("d1"), .merchant("m1")])
    #expect(book.audit.map(\.at) == [start, hours(2)])
}

@Test func revokeIsTheDirectorsAndOnlyWhilePending() throws {
    var book = L09InviteBook()
    let id = try book.send(merchant: "m1", stop: "s4", by: "d1", grants: [.admin(director: true)], at: start).get()
    do { let r0 = book.revoke(id, by: "g", grants: [.guideRecommended], at: hours(1)); #expect(failure(r0) == .notDirector) }
    do { let r0 = book.revoke(id, by: "d1", grants: [.admin(director: true)], at: hours(1), reason: "换店"); #expect(failure(r0) == nil) }
    #expect(book.invite(id)?.status == .revoked)
    do { let r0 = book.answer(id, merchant: "m1", accept: true, at: hours(2)); #expect(failure(r0) == .notPending) }
    do { let r0 = book.revoke("nope", by: "d1", grants: [.owner], at: hours(2)); #expect(failure(r0) == .unknownInvite) }
    // Inviting the same merchant again after a revoke is a re-invite in the log.
    let again = try book.send(merchant: "m1", stop: "s4", by: "d1", grants: [.owner], at: hours(3)).get()
    #expect(again != id)
    #expect(book.audit.map(\.action) == [.invite, .revoke, .reinvite])
    #expect(book.audit[1].note == "换店")
}

@Test func unansweredInvitationsExpire() throws {
    var book = L09InviteBook()
    let id = try book.send(merchant: "m1", stop: "s1", by: "d1", grants: [.owner], at: start, replyWithin: 3600).get()
    do { let r0 = book.expireDue(at: hours(0.5)); #expect(r0.isEmpty) }
    do { let r0 = book.answer(id, merchant: "m1", accept: true, at: hours(2)); #expect(failure(r0) == .notPending) }
    #expect(book.invite(id)?.status == .expired)
    #expect(book.audit.last?.action == .expire)
    #expect(book.audit.last?.actor == .system)
    do { let r0 = book.expireDue(at: hours(5)); #expect(r0.isEmpty) }
}

@Test func twoMerchantsCannotBothTakeAStop() throws {
    var book = L09InviteBook()
    let a = try book.send(merchant: "m1", stop: "s2", by: "d1", grants: [.owner], at: start).get()
    let b = try book.send(merchant: "m2", stop: "s2", by: "d1", grants: [.owner], at: start).get()
    do { let r0 = book.answer(a, merchant: "m1", accept: true, at: hours(1)); #expect(failure(r0) == nil) }
    do { let r0 = book.answer(b, merchant: "m2", accept: true, at: hours(1)); #expect(failure(r0) == .stopTaken) }
    do { let r0 = book.answer(b, merchant: "m2", accept: false, at: hours(1)); #expect(failure(r0) == nil) }
}

@Test func sheetRowsMapToBookEntries() {
    let row = L09DirInvite(id: "i9", shop: .init(zh: "店", en: "Shop"), detail: .init(zh: "", en: ""), status: .invited)
    #expect(row.bookEntry.status == .pending)
    var book = L09InviteBook(invites: [row.bookEntry])
    do { let r0 = book.revoke("i9", by: "d", grants: [.owner], at: start); #expect(failure(r0) == nil) }
    #expect(book.audit.count == 1)
}
