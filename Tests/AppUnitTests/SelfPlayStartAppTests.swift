import CheinDesign
import L17Topics
import SwiftUI
import XCTest
@testable import Questify

/// The start without contact details in the app: which request may leave the phone, and that the page keeps its old
/// button wherever the start does not apply.
@MainActor final class SelfPlayStartAppTests: XCTestCase {
    private func create(_ body: String) throws -> URLRequest {
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://synthetic.example/api/registration/create")))
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        return request
    }

    func testOnlyTheContactlessBodyPassesWhilePaymentsAreClosed() throws {
        let route = ReviewedProductionFormMutationRoute.self
        let base = #""ownerType":1,"ownerId":77,"isUsePoint":0,"payChannel":"APP","requestId":"r""#
        XCTAssertTrue(route.registrationCreateBody(try create("{\(base),\"contactless\":true}"), paymentsOpen: false))
        for body in ["{\(base)}", "{\(base),\"contactless\":false}", "{\(base),\"contactless\":true,\"phone\":\"13800000000\"}",
                     "{\(base),\"contactless\":true,\"payAmount\":1}", #"{"payAmount":1,"payChannel":"APP"}"#] {
            XCTAssertFalse(route.registrationCreateBody(try create(body), paymentsOpen: false), body)
        }
        // A free create without a channel stays as it was.
        XCTAssertTrue(route.registrationCreateBody(try create(#"{"payAmount":0,"requestId":"r"}"#), paymentsOpen: false))
    }

    func testTheRoutesAreTheApprovedOnes() {
        let paths = Set(ReviewedProductionGateLeases.selfPlaySignupRoutes().values.flatMap { $0.map(\.path) })
        for path in ["api/topic/info-to-user", "api/registration/create", "api/registration/info"] {
            XCTAssertTrue(paths.contains(path), path)
            XCTAssertNil(ChinaReviewedRouteCapability.forcedOff("/" + path), path)
        }
    }

    func testAnswersReachThePage() {
        XCTAssertEqual(L17TopicsLive.startOffer(.unchanged), .unchanged)
        XCTAssertEqual(L17TopicsLive.startOffer(.start), .start)
        XCTAssertEqual(L17TopicsLive.startOffer(.getPass), .getPass)
        XCTAssertEqual(L17TopicsLive.startOutcome(.opened(registrationID: 7)), .opened)
        XCTAssertEqual(L17TopicsLive.startOutcome(.notFree), .refresh)
        XCTAssertEqual(L17TopicsLive.startOutcome(.disabled), .refresh)
        XCTAssertEqual(L17TopicsLive.startOutcome(.signedOut), .signIn)
        XCTAssertEqual(L17TopicsLive.startOutcome(.failed), .failed)
        XCTAssertEqual(L17TopicsLive.startOutcome(.ignored), .ignored)
    }

    private func topic() throws -> TopicDetail {
        try JSONDecoder().decode(TopicDetail.self, from: Data(#"{"id":77,"name":"Topic","selfPlay":1,"selfPlayPrice":9}"#.utf8))
    }

    private func host(_ offer: TopicSelfPlayOffer, included: Bool = false, result: TopicSelfPlayStartResult = .failed,
                      sent: @escaping @MainActor () -> Void = {}) -> TopicStartHost {
        TopicStartHost(offer: { _ in offer }, passIncluded: { _ in included }, passHeld: { false },
                       start: { _ in sent(); return result }, startedPage: { _ in AnyView(EmptyView()) }, signIn: {}, read: { _ in })
    }

    func testTheBarIsUntouchedWithoutAnOffer() throws {
        let model = TopicStartModel()
        XCTAssertNil(model.bar(try topic(), host: nil, reload: { nil }))
        XCTAssertNil(model.bar(try topic(), host: host(.unchanged), reload: { nil }))
        let line = try XCTUnwrap(model.bar(try topic(), host: host(.unchanged, included: true), reload: { nil }))
        XCTAssertFalse(line.replacesButton)
        XCTAssertTrue(line.hasLine)
    }

    func testAFailedStartOffersTheSameTapAgain() async throws {
        let model = TopicStartModel()
        var sent = 0
        await model.start(77, host: host(.start, sent: { sent += 1 }), reload: { nil })
        XCTAssertEqual(sent, 1)
        XCTAssertFalse(model.running)
        XCTAssertEqual(model.bar(try topic(), host: host(.start), reload: { nil })?.failed, true)
        await model.start(77, host: host(.start, result: .opened(registrationID: 7)), reload: { nil })
        XCTAssertFalse(model.failed)
        XCTAssertEqual(model.startedCount, 1)
        XCTAssertEqual(model.opened?.id, 77)
    }

    func testAFailedStartReadsTheRouteAgain() async throws {
        let model = TopicStartModel(), fresh = try topic()
        var reads = 0
        // Still open: the title and "Try again" stay.
        await model.start(77, host: host(.start), reload: { reads += 1; return fresh })
        XCTAssertEqual(reads, 1)
        XCTAssertTrue(model.failed)
        // Closed meanwhile: the page shows its real state, no error title.
        await model.start(77, host: host(.unchanged), reload: { reads += 1; return fresh })
        XCTAssertEqual(reads, 2)
        XCTAssertFalse(model.failed)
        XCTAssertFalse(model.running)
    }
}
