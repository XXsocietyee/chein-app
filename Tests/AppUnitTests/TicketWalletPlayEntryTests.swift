import L19Games
import SwiftUI
import XCTest
@testable import Questify

@MainActor private final class WalletPlayReaderFixture: TicketWalletReading {
    var scope = UUID()
    var isConfigured = true
    var isAuthenticated = true
    let isOfflineExample = true
    var reads = 0
    func ticketWallet() async throws -> TicketWalletSnapshot { reads += 1; return .init(tickets: []) }
    func ticketDetail(id: Int) async throws -> TicketWalletTicket { reads += 1; throw APIError.notConfigured }
}
@MainActor final class TicketWalletPlayEntryTests: XCTestCase {
    private func ticket(id: Int = 41, status: Int = 2, type: Int? = 1, owner: Int? = 9,
                        activity: Int? = nil, topic: Int? = nil, verification: Int = 0,
                        payment: Int? = nil, usable: String? = nil, refundPayout: Int? = nil,
                        memberID: Int? = nil, adult: Int? = nil, child: Int? = nil,
                        redeemed: Int? = nil, required: Int? = nil) throws -> TicketWalletTicket {
        var value: [String: Any] = ["id": id, "registrationStatus": status, "verificationStatus": verification]
        value["ownerType"] = type; value["ownerId"] = owner; value["activityId"] = activity; value["topicId"] = topic
        if let payment { value["paymentStatus"] = payment }
        if let usable { value["usableState"] = usable }
        if let refundPayout { value["refundApplication"] = ["payoutStatus": refundPayout] }
        if let memberID { value["memberId"] = memberID }
        if let adult, let child { value["party"] = ["adultCount": adult, "childCount": child] }
        if let required { value["exploreProgress"] = ["redeemed": redeemed ?? 0, "required": required] }
        return try JSONDecoder().decode(TicketWalletTicket.self, from: JSONSerialization.data(withJSONObject: value))
    }
    private func provider(_ reader: WalletPlayReaderFixture, revision: UInt64 = 1,
                          current: @escaping @MainActor () -> UInt64 = { 1 },
                          build: @escaping @MainActor (ParticipationPlayEntry) -> AnyView = { _ in AnyView(EmptyView()) }) -> TicketWalletPlayProvider {
        .init(reader: reader, revision: revision, currentRevision: current, destination: build)
    }
    private func opened(_ reader: WalletPlayReaderFixture, _ provider: TicketWalletPlayProvider) throws -> TicketWalletPlayEntry {
        var value = TicketWalletPlayEntry(); value.appear()
        value.activate(ticket: try ticket(), requestedID: 41, reader: reader, provider: provider, presentationID: value.presentationID)
        XCTAssertNotNil(value.target); return value
    }
    func testExactTopicAndActivityOwnerRoutesRetainRegistrationID() throws {
        let topic = try XCTUnwrap(TicketWalletPlayEntry.entry(ticket: ticket(), requestedID: 41))
        let activity = try XCTUnwrap(TicketWalletPlayEntry.entry(ticket: ticket(type: 2), requestedID: 41))
        XCTAssertEqual(topic.scope, .topic(9)); XCTAssertEqual(activity.scope, .activity(9))
        XCTAssertEqual(topic.registrationID, 41); XCTAssertEqual(activity.registrationID, 41)
    }
    /// QA-060: TEST registration 992240, the ¥0 self-play pass (purchaseKind 2) the wallet's 开始游戏 must open.
    func testSelfPlayPassOpensItsTopic() throws {
        let row: [String: Any] = ["id": 992240, "ownerType": 1, "ownerId": 992001, "topicId": 992001, "purchaseKind": 2,
                                  "registrationStatus": 2, "paymentStatus": 2, "verificationStatus": 0, "payableAmount": 0,
                                  "usableState": "USABLE", "usableUntil": "2027-03-02 00:00:00", "clearState": "NOT_CLEARED",
                                  "cmsTopic": ["id": 992001, "name": "外滩钟声", "productType": 1]]
        let ticket = try JSONDecoder().decode(TicketWalletTicket.self, from: JSONSerialization.data(withJSONObject: row))
        let entry = try XCTUnwrap(TicketWalletPlayEntry.entry(ticket: ticket, requestedID: 992240))
        XCTAssertEqual(entry.scope, .topic(992001))
        XCTAssertEqual(entry.scope.fields, ["topicId": "992001"])
    }
    func testOnlyExactReadyRegistrationStatusIsEligible() throws {
        for status in [-1, 0, 1, 3, 4, 5, 99] {
            XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(status: status, verification: 1), requestedID: 41))
        }
        XCTAssertNotNil(TicketWalletPlayEntry.entry(ticket: try ticket(status: 2, verification: 1), requestedID: 41))
    }
    func testPlayRequiresTheDetailRegistrationToStillBeUsable() throws {
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 1), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(usable: "EXPIRED"), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, refundPayout: 1), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, usable: "UPCOMING"), requestedID: 41))
        XCTAssertNotNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, usable: "USABLE"), requestedID: 41))
        // Older detail payloads omit payment facts. A ready registration stays eligible.
        XCTAssertNotNil(TicketWalletPlayEntry.entry(ticket: try ticket(), requestedID: 41))
    }
    func testRequestedRegistrationMustBePositiveAndMatchFreshTicket() throws {
        for id in [-1, 0, 40, 42] { XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(), requestedID: id)) }
    }
    func testMissingUnknownOwnerTypeOrNonpositiveOwnerHasNoFallback() throws {
        for type in [Int?.none, Int?.some(0), Int?.some(3)] {
            XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(type: type), requestedID: 41))
        }
        for owner in [Int?.none, Int?.some(0), Int?.some(-1)] {
            XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(owner: owner, topic: 9), requestedID: 41))
        }
    }
    func testContradictoryOrCrossDomainIDsAreRejected() throws {
        for value in [try ticket(activity: 9), try ticket(topic: 10), try ticket(type: 2, topic: 9), try ticket(type: 2, activity: 10)] {
            XCTAssertNil(TicketWalletPlayEntry.entry(ticket: value, requestedID: 41))
        }
        XCTAssertNotNil(TicketWalletPlayEntry.entry(ticket: try ticket(topic: 9), requestedID: 41))
        XCTAssertNotNil(TicketWalletPlayEntry.entry(ticket: try ticket(type: 2, activity: 9), requestedID: 41))
    }
    func testProviderAndTargetConstructionDoNotBuildDestinationOrRead() throws {
        let reader = WalletPlayReaderFixture(); var builds = 0
        let source = provider(reader, build: { _ in builds += 1; return AnyView(EmptyView()) })
        _ = try opened(reader, source)
        XCTAssertEqual(builds, 0); XCTAssertEqual(reader.reads, 0)
    }
    func testMatchingExplicitNavigationBuildsWithExactRegistrationAndScope() throws {
        let reader = WalletPlayReaderFixture(); var received: [ParticipationPlayEntry] = []
        let source = provider(reader, build: { received.append($0); return AnyView(EmptyView()) })
        let entry = try opened(reader, source); let target = try XCTUnwrap(entry.target)
        XCTAssertTrue(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: reader, provider: source))
        XCTAssertNotNil(source.destination(target: target, reader: reader))
        XCTAssertEqual(received, [ParticipationPlayEntry(registrationID: 41, scope: .topic(9))!])
        XCTAssertEqual(reader.reads, 0)
    }
    func testDifferentReaderWithSameOpaqueScopeCannotUseProvider() throws {
        let reader = WalletPlayReaderFixture(), proxy = WalletPlayReaderFixture(); proxy.scope = reader.scope
        let source = provider(reader); let entry = try opened(reader, source); let target = try XCTUnwrap(entry.target)
        XCTAssertFalse(source.matches(reader: proxy)); XCTAssertNil(source.destination(target: target, reader: proxy))
        XCTAssertFalse(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: proxy, provider: source))
    }
    func testScopeAuthAndConfigurationChangesRejectActivationAndDestination() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); let entry = try opened(reader, source)
        let target = try XCTUnwrap(entry.target); let scope = reader.scope
        reader.scope = UUID(); XCTAssertNil(source.destination(target: target, reader: reader))
        reader.scope = scope; reader.isAuthenticated = false; XCTAssertNil(source.destination(target: target, reader: reader))
        reader.isAuthenticated = true; reader.isConfigured = false; XCTAssertNil(source.destination(target: target, reader: reader))
        XCTAssertEqual(reader.reads, 0)
    }
    func testSessionRevisionRevokesOldProviderEvenBeforeViewRendersAgain() throws {
        let reader = WalletPlayReaderFixture(); var revision: UInt64 = 1
        let source = provider(reader, current: { revision }); let entry = try opened(reader, source); let target = try XCTUnwrap(entry.target)
        revision = 2
        XCTAssertFalse(source.matches(reader: reader)); XCTAssertNil(source.destination(target: target, reader: reader))
        XCTAssertFalse(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: reader, provider: source))
    }
    func testNewProviderOwnerCannotAdoptOldSelection() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); let entry = try opened(reader, source); let target = try XCTUnwrap(entry.target)
        let replacement = provider(reader, revision: 2, current: { 2 })
        XCTAssertNil(replacement.destination(target: target, reader: reader))
        XCTAssertFalse(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: reader, provider: replacement))
    }
    func testChangedFreshTicketFactsRevokeNavigationMatch() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); let entry = try opened(reader, source); let target = try XCTUnwrap(entry.target)
        for value in [try ticket(status: 4), try ticket(owner: 10), try ticket(type: 2)] {
            XCTAssertFalse(entry.matches(target, ticket: value, requestedID: 41, reader: reader, provider: source))
        }
    }
    func testDuplicateTapPreservesOneTarget() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); var entry = try opened(reader, source); let original = entry.target
        entry.activate(ticket: try ticket(), requestedID: 41, reader: reader, provider: source, presentationID: entry.presentationID)
        XCTAssertEqual(entry.target, original)
    }
    func testPushBackAndReopenRejectStaleTapWithoutPoppingLiveDestination() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); var entry = try opened(reader, source)
        let target = try XCTUnwrap(entry.target); let presentation = entry.presentationID
        entry.disappear()
        XCTAssertTrue(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: reader, provider: source))
        entry.target = nil; entry.appear() // Native Back binding, then source reappears.
        entry.activate(ticket: try ticket(), requestedID: 41, reader: reader, provider: source, presentationID: presentation)
        XCTAssertNil(entry.target)
        entry.activate(ticket: try ticket(), requestedID: 41, reader: reader, provider: source, presentationID: entry.presentationID)
        XCTAssertNotEqual(entry.target?.id, target.id)
    }
    func testSharedPartyAndExploreFactsFollowTheWalletCard() throws {
        let shared = try ticket(memberID: 12, adult: 1, child: 1, redeemed: 2, required: 4)
        XCTAssertTrue(shared.showsSharedParty)
        XCTAssertEqual(shared.party?.adultCount, 1)
        XCTAssertEqual(shared.party?.childCount, 1)
        XCTAssertEqual(shared.exploreProgress?.redeemed, 2)
        XCTAssertEqual(shared.exploreProgress?.required, 4)
        XCTAssertFalse(try ticket(adult: 2, child: 0).showsSharedParty)
        XCTAssertNil(try ticket(required: 0).exploreProgress)
        XCTAssertNil(try ticket().party)
        XCTAssertNil(try ticket().exploreProgress)
    }
    func testOwnerActionsRequireTheSignedInAccountToMatchTheTicketMember() throws {
        let owned = try ticket(memberID: 12)
        XCTAssertTrue(TicketWalletTicket.allowsOwnerActions(memberID: owned.memberID, viewerAccountID: 12))
        XCTAssertFalse(TicketWalletTicket.allowsOwnerActions(memberID: owned.memberID, viewerAccountID: 7))
        XCTAssertFalse(TicketWalletTicket.allowsOwnerActions(memberID: owned.memberID, viewerAccountID: nil))
        XCTAssertFalse(TicketWalletTicket.allowsOwnerActions(memberID: owned.memberID, viewerAccountID: 0))
        let unnamed = try ticket()
        XCTAssertTrue(TicketWalletTicket.allowsOwnerActions(memberID: unnamed.memberID, viewerAccountID: nil))
        XCTAssertTrue(TicketWalletTicket.allowsOwnerActions(memberID: unnamed.memberID, viewerAccountID: 12))
        XCTAssertTrue(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, usable: "USABLE"), requestedID: 41) != nil)
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 1), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(usable: "EXPIRED"), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, refundPayout: 1), requestedID: 41))
        XCTAssertNil(TicketWalletPlayEntry.entry(ticket: try ticket(payment: 2, usable: "UPCOMING"), requestedID: 41))
    }
    func testRefreshAndOwnerRetirementRevokeSelectionAndOldCallback() throws {
        let reader = WalletPlayReaderFixture(); let source = provider(reader); var entry = try opened(reader, source)
        let target = try XCTUnwrap(entry.target); let presentation = entry.presentationID; entry.retire()
        XCTAssertNil(entry.target); XCTAssertFalse(entry.matches(target, ticket: try ticket(), requestedID: 41, reader: reader, provider: source))
        entry.activate(ticket: try ticket(), requestedID: 41, reader: reader, provider: source, presentationID: presentation)
        XCTAssertNil(entry.target)
    }

    /// QA-075: playkit stations (advanced config) and photo tasks open the full station page; plain answers stay on the L19 sheet.
    func testPlaykitAndPhotoStationsOpenTheStationPage() throws {
        let raw = #"{"mode":1,"playable":true,"nodes":[{"nodeId":1,"name":"钟楼","validationMethod":1},{"nodeId":2,"name":"邮局","validationMethod":3,"advancedConfigJson":{"qa":{"mode":"PICK","enabled":true,"options":[{"id":"a","label":"绿色","correct":true}]},"schemaVersion":1}},{"nodeId":3,"name":"拱廊","validationMethod":2}]}"#
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(raw.utf8))
        let kit = result.nodes.map { L19GamesLive.needsStationPage($0, task: PlayNodeTask.resolve(mode: 1, node: $0), mode: 1) }
        XCTAssertEqual(kit, [false, true, true])
        // Mode 2 playkit stations also open the station page so the L19 sheet cannot trap the player.
        XCTAssertTrue(L19GamesLive.needsStationPage(result.nodes[1], task: .answer, mode: 2))
        XCTAssertTrue(L19GamesLive.needsStationPage(result.nodes[0], task: .unsupported, mode: 2))
        let estimate = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"{"mode":1,"playable":true,"nodes":[{"nodeId":4,"name":"豆子","validationMethod":8,"advancedConfigJson":{"estimate":{"enabled":true},"schemaVersion":1}}]}"#.utf8))
        XCTAssertEqual(PlayNodeTask.resolve(mode: 1, node: estimate.nodes[0]), .arrive)
        XCTAssertTrue(L19GamesLive.needsStationPage(estimate.nodes[0], task: .arrive, mode: 1))
        // QA-482: a question with a check opens the station page, the only place that rolls it. Without the question the
        // stop is done on arrival and keeps the sheet, and so does a check that is off.
        let check = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"{"mode":1,"playable":true,"nodes":[{"nodeId":5,"name":"路口","validationMethod":1,"advancedConfigJson":{"check":{"enabled":true,"checkId":"c1"}}},{"nodeId":6,"name":"门","validationMethod":1,"advancedConfigJson":{"check":{"enabled":false,"checkId":"c2"}}}]}"#.utf8))
        XCTAssertFalse(check.nodes[0].hasAdvancedPrerequisite)
        XCTAssertTrue(L19GamesLive.needsStationPage(check.nodes[0], task: .answer, mode: 1))
        XCTAssertFalse(L19GamesLive.needsStationPage(check.nodes[0], task: .arrive, mode: 1))
        XCTAssertFalse(L19GamesLive.needsStationPage(check.nodes[1], task: .answer, mode: 1))
    }

    /// An answer lands only by the station being done: an earlier arrival is no receipt for it, so a read that does not
    /// show it done yet waits for confirmation instead of 已确认到达. A code still lands by the arrival it proves.
    func testAnAnswerLandsOnlyWhenTheStationIsDone() throws {
        let open = try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self,
                                                                                    from: Data(PlayExperienceSyntheticFixtures.classic.utf8)))
        let done = try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self,
                                                                                    from: Data(PlayExperienceSyntheticFixtures.complete.utf8)))
        XCTAssertFalse(L19GamesLive.landed(open.result.nodes.first, in: open, evidence: .answer("x")))
        XCTAssertTrue(L19GamesLive.landed(open.result.nodes.first, in: open, evidence: .scan("A1")))
        XCTAssertTrue(L19GamesLive.landed(done.result.nodes.first, in: done, evidence: .answer("x")))
        XCTAssertFalse(L19GamesLive.landed(nil, in: done, evidence: .scan("A1")))
    }

    /// A command that never left the phone is never 已提交，等待确认: the page names the network, the sign-in or the
    /// server's own words, and the player can send again.
    func testAnUnsentCommandNeverWaitsForConfirmation() {
        XCTAssertEqual(L19GamesLive.unsent(.unknownResult), .unavailable(.network))
        XCTAssertEqual(L19GamesLive.unsent(.malformed), .unavailable(.network))
        XCTAssertEqual(L19GamesLive.unsent(.unauthorized), .unavailable(.signedOut))
        XCTAssertEqual(L19GamesLive.unsent(.invalidAction), .unavailable(.accuracyLow))
        XCTAssertEqual(L19GamesLive.unsent(.rejected(500, " 活动已结束 ")), .unavailable(.server("活动已结束")))
        for other in [PlayExperienceError.disabled, .staleSession, .busy, .unsupported, .persistenceUnavailable, .rejected(500, nil)] {
            XCTAssertEqual(L19GamesLive.unsent(other), .unavailable(.server("")))
        }
    }
}
