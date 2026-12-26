import SwiftUI
import L13Orders
import XCTest
@testable import Questify

@MainActor private final class TicketTeamReaderFixture: TicketWalletReading {
    var scope = UUID()
    var isConfigured = true
    var isAuthenticated = true
    var isOfflineExample = true
    func ticketWallet() async throws -> TicketWalletSnapshot { .init(tickets: []) }
    func ticketDetail(id: Int) async throws -> TicketWalletTicket { throw APIError.notConfigured }
}
@MainActor private final class TicketTeamJournalFixture: TeamPendingJournal {
    var writes = 0
    func pending(ownerKey: String, targetKey: String) throws -> TeamPendingRecord? { nil }
    func write(_ record: TeamPendingRecord) throws { writes += 1; throw TeamFailure.persistence }
    func clear(_ record: TeamPendingRecord) throws { writes += 1; throw TeamFailure.persistence }
}
@MainActor private final class TicketTeamServiceFixture: TeamServing {
    var authority = TeamServiceAuthority.readOnly
    var rows: [OwnedTeam] = []
    var teamDetail: TeamDetail?
    var failure: Error?
    var beforeReply: (() async -> Void)?
    var lists = 0
    var detailIDs: [Int] = []
    var writes = 0
    func myTeams(session: TeamSession) async throws -> [OwnedTeam] {
        lists += 1; if let beforeReply { await beforeReply() }
        if let failure { throw failure }; return rows
    }
    func detail(_ lookup: TeamLookup, session: TeamSession) async throws -> TeamDetail {
        guard case .id(let id) = lookup else { throw TeamFailure.invalidRequest }
        detailIDs.append(id); if let beforeReply { await beforeReply() }
        if let failure { throw failure }; guard let teamDetail else { throw TeamFailure.invalidContract }; return teamDetail
    }
    func creationContext(ownerID: Int, session: TeamSession) async throws -> TeamCreationContext { throw TeamFailure.notConfigured }
    func submit(_ action: TeamAction, operationID: UUID, session: TeamSession) async -> TeamWriteOutcome { writes += 1; return .notSent }
    func receipt(operationID: UUID, session: TeamSession) async throws -> TeamWriteOutcome? { nil }
}
@MainActor final class TicketWalletTeamTests: XCTestCase {
    private func ticket(_ fields: [String: Any] = [:]) throws -> TicketWalletTicket {
        var value: [String: Any] = ["id": 41, "ownerType": 1, "ownerId": 9, "registrationStatus": 2]
        value.merge(fields) { _, new in new }
        return try JSONDecoder().decode(TicketWalletTicket.self, from: JSONSerialization.data(withJSONObject: value))
    }
    private func team(id: Int = 101, type: Int = 1, owner: Int = 9, status: Int = 0) throws -> OwnedTeam {
        try JSONDecoder().decode(OwnedTeam.self, from: JSONSerialization.data(withJSONObject: ["id": id, "ownerType": type, "ownerId": owner, "status": status, "title": "Synthetic team"]))
    }
    private func detail(id: Int = 101, type: Int = 1, owner: Int = 9, status: Int = 0, joined: Bool? = true) throws -> TeamDetail {
        var value: [String: Any] = ["team": ["id": id, "ownerType": type, "ownerId": owner, "status": status, "title": "Synthetic team"], "members": [["memberId": 7, "memberName": "Synthetic member", "role": 0]]]
        value["joined"] = joined
        return try JSONDecoder().decode(TeamDetail.self, from: JSONSerialization.data(withJSONObject: value))
    }
    private func session(epoch: UInt64 = 1) throws -> TeamSession {
        let account = try JSONDecoder().decode(Account.self, from: Data(#"{"id":7,"role":"player"}"#.utf8))
        return try .init(account: account, epoch: epoch, region: "CN", storageNamespace: "ticket-team-fixture", token: "synthetic-seven")
    }
    private func target(_ reader: TicketTeamReaderFixture) throws -> TicketWalletTeamEntryState.Target {
        let context = try XCTUnwrap(TicketWalletTeamContext(ticket: ticket(), requestedID: 41))
        var entry = TicketWalletTeamEntryState(); entry.appear()
        entry.activate(context: context, reader: reader, presentationID: entry.presentationID)
        return try XCTUnwrap(entry.target)
    }
    private func model(_ reader: TicketTeamReaderFixture, _ service: TicketTeamServiceFixture,
                       journal: TicketTeamJournalFixture? = nil,
                       current: (() -> TeamSession?)? = nil) throws -> TicketWalletTeamModel {
        let fixed = try session()
        let coordinator = TeamCoordinator(service: service, journal: journal ?? TicketTeamJournalFixture(), currentSession: current ?? { fixed })
        return try .init(target: target(reader), reader: reader, coordinator: coordinator)
    }
    func testTicketContextRequiresExactTypedOwnerWithoutNameOrProductInference() throws {
        XCTAssertEqual(try XCTUnwrap(TicketWalletTeamContext(ticket: ticket(), requestedID: 41)).owner, TeamOwnerKey(type: 1, id: 9))
        XCTAssertEqual(try XCTUnwrap(TicketWalletTeamContext(ticket: ticket(["ownerType": 2]), requestedID: 41)).owner, TeamOwnerKey(type: 2, id: 9))
        for invalid in [["ownerType": 3], ["ownerId": 0], ["topicId": 10], ["activityId": 9]] {
            XCTAssertNil(TicketWalletTeamContext(ticket: try ticket(invalid), requestedID: 41))
        }
        XCTAssertNil(TicketWalletTeamContext(ticket: try ticket(), requestedID: 42))
        XCTAssertNil(TicketWalletTeamContext(ticket: try ticket(), requestedID: 0))
    }
    func testNoServiceReadOccursAtConstructionOrPresentationWithoutLookup() throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(), model = try model(reader, service)
        XCTAssertEqual(service.lists, 0); XCTAssertTrue(service.detailIDs.isEmpty)
        XCTAssertNotNil(model.appear()); XCTAssertEqual(service.lists, 0)
    }
    func testOwnedTeamLookupUsesExactOwnerAndKnownActiveStatesPreservingMultipleMatches() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture()
        service.rows = try [team(id: 103, status: 2), team(id: 102, status: 1), team(id: 101), team(id: 104, type: 2), team(id: 105, owner: 10), team(id: 106, status: 3), team(id: 107, status: 4), team(id: 108, status: 99)]
        let model = try model(reader, service), permit = try XCTUnwrap(model.appear())
        await model.loadTeams(presentation: permit)
        XCTAssertEqual(model.rows.map(\.id), [103, 102, 101]); XCTAssertTrue(model.loaded)
        XCTAssertTrue(service.detailIDs.isEmpty); XCTAssertNil(model.detail)
    }
    func testFailedReadCannotClaimNoTeamAndExplicitRetryCanReturnSuccessfulEmpty() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(); service.failure = TeamFailure.unavailable
        let model = try model(reader, service), permit = try XCTUnwrap(model.appear())
        await model.loadTeams(presentation: permit); XCTAssertFalse(model.loaded); XCTAssertEqual(model.issue, .failed)
        service.failure = nil
        await model.loadTeams(presentation: permit); XCTAssertTrue(model.loaded); XCTAssertTrue(model.rows.isEmpty); XCTAssertNil(model.issue)
    }
    func testFreshJoinedExactTeamDetailIsRequiredAndNoWritesArePossible() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(), journal = TicketTeamJournalFixture()
        let row = try team(); service.rows = [row]; service.teamDetail = try detail()
        let model = try model(reader, service, journal: journal), permit = try XCTUnwrap(model.appear())
        await model.loadTeams(presentation: permit); await model.loadDetail(row, presentation: permit)
        XCTAssertEqual(service.detailIDs, [101]); XCTAssertEqual(model.detail?.members.map(\.id), [7])
        XCTAssertEqual(service.writes, 0); XCTAssertEqual(journal.writes, 0)
    }
    func testChangedOwnerStatusIdOrMembershipNeverPublishesRoster() async throws {
        for response in [try detail(owner: 10), try detail(type: 2), try detail(status: 3), try detail(id: 102), try detail(joined: false), try detail(joined: nil)] {
            let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(), row = try team()
            service.rows = [row]; service.teamDetail = response
            let model = try model(reader, service), permit = try XCTUnwrap(model.appear())
            await model.loadTeams(presentation: permit); await model.loadDetail(row, presentation: permit)
            XCTAssertNil(model.detail); XCTAssertNotNil(model.issue)
        }
    }
    func testUnlistedOrUnrelatedTeamCannotDispatchDetail() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(); service.rows = [try team()]
        let model = try model(reader, service), permit = try XCTUnwrap(model.appear())
        await model.loadTeams(presentation: permit)
        await model.loadDetail(try team(id: 102), presentation: permit)
        await model.loadDetail(try team(owner: 10), presentation: permit)
        XCTAssertTrue(service.detailIDs.isEmpty)
    }
    func testQueuedLookupAfterDepartureAndOldPermitAfterReopenCannotDispatch() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(), model = try model(reader, service)
        let old = try XCTUnwrap(model.appear()); let queued = { await model.loadTeams(presentation: old) }
        model.end(); await queued(); XCTAssertEqual(service.lists, 0)
        let current = try XCTUnwrap(model.appear()); XCTAssertNotEqual(old, current)
        await model.loadTeams(presentation: current); XCTAssertEqual(service.lists, 1); XCTAssertTrue(model.loaded)
        await queued(); XCTAssertEqual(service.lists, 1); XCTAssertTrue(model.loaded)
    }
    func testLateTicketReaderChangeOrTeamSessionChangeCannotPublish() async throws {
        for changeTeamSession in [false, true] {
            let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(); service.rows = [try team()]
            var current: TeamSession? = try session()
            let model = try model(reader, service, current: { current }), permit = try XCTUnwrap(model.appear())
            service.beforeReply = { if changeTeamSession { current = nil } else { reader.scope = UUID() } }
            await model.loadTeams(presentation: permit)
            XCTAssertFalse(model.ownerIsCurrent); XCTAssertFalse(model.loaded); XCTAssertTrue(model.rows.isEmpty)
        }
    }
    func testEntryRejectsDuplicateAndRetiredTapsButRetainsActivePushTarget() throws {
        let reader = TicketTeamReaderFixture(), context = try XCTUnwrap(TicketWalletTeamContext(ticket: ticket(), requestedID: 41))
        var entry = TicketWalletTeamEntryState(); entry.appear(); let permit = entry.presentationID
        entry.activate(context: context, reader: reader, presentationID: permit); let target = try XCTUnwrap(entry.target)
        entry.activate(context: context, reader: reader, presentationID: permit); XCTAssertEqual(entry.target, target)
        entry.disappear(); XCTAssertTrue(entry.matches(target, context: context, reader: reader))
        entry.retire(); entry.activate(context: context, reader: reader, presentationID: permit); XCTAssertNil(entry.target)
    }
    func testDuplicateTeamIdsRejectAmbiguousProjectionAndUnknownCountsRemainUnknown() async throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(), row = try team()
        XCTAssertNil(row.joinedCount); XCTAssertNil(row.maxMembers)
        service.rows = [row, row]
        let model = try model(reader, service), permit = try XCTUnwrap(model.appear())
        await model.loadTeams(presentation: permit); XCTAssertFalse(model.loaded); XCTAssertEqual(model.issue, .failed)
    }
    func testUnconfiguredCoordinatorCannotStartAndScopeReplacementRejectsSavedTarget() throws {
        let reader = TicketTeamReaderFixture(), service = TicketTeamServiceFixture(); service.authority = .unconfigured
        let model = try model(reader, service); XCTAssertNil(model.appear()); XCTAssertEqual(model.issue, .unavailable)
        let saved = try target(reader); reader.scope = UUID()
        let coordinator = TeamCoordinator(service: service, journal: TicketTeamJournalFixture(), currentSession: { nil })
        let stale = TicketWalletTeamModel(target: saved, reader: reader, coordinator: coordinator)
        XCTAssertNil(stale.appear()); XCTAssertFalse(stale.ownerIsCurrent); XCTAssertEqual(service.lists, 0)
    }
    /// ui-3 1224: 我的队伍 is read by the page (`TicketWalletTeamSlot`); a `.task` on the empty row never ran.
    private func teamMaker(_ service: TicketTeamServiceFixture) throws -> () -> TeamCoordinator {
        let fixed = try session()
        return { TeamCoordinator(service: service, journal: TicketTeamJournalFixture(), currentSession: { fixed }) }
    }
    func testTeamSlotFromNothingLoadedReadsAndAnAnswerBelongsToOneTicket() async throws {
        let service = TicketTeamServiceFixture(); service.rows = [try team()]
        var slot = TicketWalletTeamSlot()
        let id = try XCTUnwrap(TicketWalletTeamSlot.requestID(ticket: try ticket(), requestedID: 41))
        XCTAssertNil(slot.team(for: id))
        let answer = await TicketWalletTeamSlot.read(ticket: try ticket(), requestedID: id, makeCoordinator: try teamMaker(service))
        XCTAssertEqual(service.lists, 1)
        slot.accept(answer, for: id)
        XCTAssertEqual(slot.team(for: id)?.id, 101)
        // Another ticket (a swipe in the wallet) never shows this team.
        XCTAssertNil(slot.team(for: 42)); XCTAssertNil(slot.team(for: nil))
        // A ticket that can have no team is never asked.
        XCTAssertNil(TicketWalletTeamSlot.requestID(ticket: try ticket(["ownerType": 3]), requestedID: 41))
        XCTAssertNil(TicketWalletTeamSlot.requestID(ticket: nil, requestedID: 41))
    }
    func testTeamSlotNoTeamThenATeamWhenThePageComesBack() async throws {
        let service = TicketTeamServiceFixture()
        var slot = TicketWalletTeamSlot()
        let first = await TicketWalletTeamSlot.read(ticket: try ticket(), requestedID: 41, makeCoordinator: try teamMaker(service))
        XCTAssertEqual(first, .noTeam)
        slot.accept(first, for: 41); XCTAssertNil(slot.team(for: 41))
        // The player forms a team and comes back: the page reads again.
        service.rows = [try team()]
        let second = await TicketWalletTeamSlot.read(ticket: try ticket(), requestedID: 41, makeCoordinator: try teamMaker(service))
        slot.accept(second, for: 41)
        XCTAssertEqual(service.lists, 2); XCTAssertEqual(slot.team(for: 41)?.id, 101)
    }
    func testTeamSlotFailedReadKeepsTheShownTeamAndNeverShowsItForAnotherTicket() async throws {
        let service = TicketTeamServiceFixture(); service.rows = [try team()]
        var slot = TicketWalletTeamSlot()
        slot.accept(await TicketWalletTeamSlot.read(ticket: try ticket(), requestedID: 41, makeCoordinator: try teamMaker(service)), for: 41)
        XCTAssertEqual(slot.team(for: 41)?.id, 101)
        for failure in [TeamFailure.unavailable, TeamFailure.rejected(403)] as [Error] {
            service.failure = failure
            let failed = await TicketWalletTeamSlot.read(ticket: try ticket(), requestedID: 41, makeCoordinator: try teamMaker(service))
            XCTAssertNil(failed)
            slot.accept(failed, for: 41)
            XCTAssertEqual(slot.team(for: 41)?.id, 101)
        }
        // A failed read for another ticket shows nothing there and drops the old ticket's team.
        slot.accept(nil, for: 42)
        XCTAssertNil(slot.team(for: 42)); XCTAssertNil(slot.team(for: 41))
        // A finished read with no team turns the row off.
        var shown = TicketWalletTeamSlot(); shown.accept(.team(try team()), for: 41); shown.accept(.noTeam, for: 41)
        XCTAssertNil(shown.team(for: 41))
    }

    /// Fourteenth group, orders (4): the L13 票夹 row 我的队伍 comes from the one `/api/team/my` read by the old wallet's
    /// rule: same owner, team recruiting, full or running; ended or disbanded teams and another owner give no row.
    func testL13WalletTeamRowFollowsTheOwnerRule() throws {
        let row = try ticket()
        XCTAssertNotNil(L13LiveMap.team(for: row, in: [try team()]))
        XCTAssertNotNil(L13LiveMap.team(for: row, in: [try team(status: 2)]))
        XCTAssertNil(L13LiveMap.team(for: row, in: [try team(status: 3)]))
        XCTAssertNil(L13LiveMap.team(for: row, in: [try team(status: 4)]))
        XCTAssertNil(L13LiveMap.team(for: row, in: [try team(owner: 10)]))
        XCTAssertNil(L13LiveMap.team(for: row, in: [try team(type: 2)]))
        XCTAssertNil(L13LiveMap.team(for: row, in: []))
    }
}

/// `/api/team/info` new optional fields: `session` (members and the leader) and `team.activityId` (invite preview).
/// An older server sends neither; a broken part is left out, never a failed read.
final class TeamInfoSessionFieldsTests: XCTestCase {
    private func detail(_ extra: [String: Any] = [:], team teamExtra: [String: Any] = [:]) throws -> TeamDetail {
        var team: [String: Any] = ["id": 101, "ownerType": 2, "ownerId": 1207, "status": 2, "title": "Synthetic team"]
        team.merge(teamExtra) { _, new in new }
        var value: [String: Any] = ["team": team, "joined": true, "leader": true,
                                    "members": [["memberId": 7, "memberName": "Synthetic member", "role": 1]]]
        value.merge(extra) { _, new in new }
        return try JSONDecoder().decode(TeamDetail.self, from: JSONSerialization.data(withJSONObject: value))
    }

    func testSessionPresentIsRead() throws {
        let read = try detail(["session": ["activityId": 1301, "name": "Synthetic event", "startDate": "2026-12-26 19:30:00", "placeName": "Synthetic place"]])
        let session = try XCTUnwrap(read.session)
        XCTAssertEqual(session.activityID, 1301)
        XCTAssertEqual(session.name, "Synthetic event")
        XCTAssertEqual(session.placeName, "Synthetic place")
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let start = try XCTUnwrap(session.startDate?.date(timeZone: zone))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: start)
        XCTAssertEqual([parts.year, parts.month, parts.day, parts.hour, parts.minute], [2026, 12, 26, 19, 30])
    }

    func testSessionNullAndMissingAreNil() throws {
        XCTAssertNil(try detail(["session": NSNull()]).session)
        XCTAssertNil(try detail().session)
        XCTAssertNil(try detail(["session": "not an object"]).session)
    }

    func testBrokenDateAndNullPartsAreLeftOut() throws {
        let read = try detail(["session": ["activityId": NSNull(), "name": "Synthetic event", "startDate": "26/12 evening", "placeName": NSNull()]])
        let session = try XCTUnwrap(read.session)
        XCTAssertNil(session.activityID)
        XCTAssertNil(session.placeName)
        XCTAssertNil(session.startDate?.date())
        XCTAssertEqual(session.name, "Synthetic event")
    }

    func testInvitePreviewActivityIDPresentAndMissing() throws {
        XCTAssertEqual(try detail(["joined": false, "leader": NSNull()], team: ["activityId": 1301]).team.activityID, 1301)
        XCTAssertEqual(try detail(["joined": false, "leader": NSNull()], team: ["activityId": "1301"]).team.activityID, 1301)
        XCTAssertNil(try detail(["joined": false, "leader": NSNull()]).team.activityID)
        XCTAssertNil(try detail(["joined": false, "leader": NSNull()], team: ["activityId": NSNull()]).team.activityID)
        XCTAssertNil(try detail(["joined": false, "leader": NSNull()], team: ["activityId": 0]).team.activityID)
    }
}
