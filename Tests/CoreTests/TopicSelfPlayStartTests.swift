import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Starting a self-play route without name and phone (US).
@MainActor final class TopicSelfPlayStartTests: XCTestCase {
    static func topic(_ extra: String = "", price: Int = 9, signedUp: Bool = false, selfPlay: Int = 1) throws -> TopicDetail {
        try JSONDecoder().decode(TopicDetail.self, from: Data("""
        {"id":77,"name":"Synthetic trail","selfPlay":\(selfPlay),"selfPlayPrice":\(price),"isSignUp":\(signedUp)\(extra.isEmpty ? "" : "," + extra)}
        """.utf8))
    }
    static func order(registration: Int, payment: Int = 1, owner: Int = 77, id: Int = 701) throws -> OrderLifecycleDetail {
        try JSONDecoder().decode(OrderLifecycleDetail.self, from: Data("""
        {"id":\(id),"ownerType":1,"ownerId":\(owner),"paymentStatus":\(payment),"registrationStatus":\(registration),"payableAmount":0}
        """.utf8))
    }

    // MARK: The three fields

    func testMissingFieldsMeanFalse() throws {
        let topic = try Self.topic()
        XCTAssertFalse(topic.platformPassCovered); XCTAssertFalse(topic.platformPassIncluded); XCTAssertFalse(topic.contactlessStart)
    }

    func testTheFieldsAreReadAndNullOrTextMeansFalse() throws {
        let on = try Self.topic(#""platformPassCovered":true,"platformPassIncluded":true,"contactlessStart":true"#)
        XCTAssertTrue(on.platformPassCovered); XCTAssertTrue(on.platformPassIncluded); XCTAssertTrue(on.contactlessStart)
        XCTAssertEqual(on.selfPlayPrice, 9) // the normal price stays
        let off = try Self.topic(#""platformPassCovered":null,"platformPassIncluded":"true","contactlessStart":null"#)
        XCTAssertFalse(off.platformPassCovered); XCTAssertFalse(off.platformPassIncluded); XCTAssertFalse(off.contactlessStart)
    }

    // MARK: The button

    private func offer(_ topic: TopicDetail, market: RegionalMarket? = .unitedStates, merchant: Bool = false, signedIn: Bool = true,
                       sale: Bool = true, closed: Bool = false) -> TopicSelfPlayOffer {
        TopicSelfPlayStartRule.offer(topic: topic, market: market, merchant: merchant, signedIn: signedIn, passForSale: sale, closed: closed)
    }

    func testStartInTheUnitedStates() throws {
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true"#)), .start)
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true,"platformPassIncluded":true,"platformPassCovered":true"#), sale: false), .start)
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true"#, price: 0)), .start)
    }

    func testGetPassNeedsAnIncludedRouteAndASale() throws {
        let included = try Self.topic(#""platformPassIncluded":true"#)
        XCTAssertEqual(offer(included), .getPass)
        XCTAssertEqual(offer(included, sale: false), .unchanged)
        XCTAssertEqual(offer(try Self.topic()), .unchanged)
        // Never sells a pass to somebody who has one, nor for a free route.
        XCTAssertEqual(offer(try Self.topic(#""platformPassIncluded":true,"platformPassCovered":true"#)), .unchanged)
        XCTAssertEqual(offer(try Self.topic(#""platformPassIncluded":true"#, price: 0)), .unchanged)
    }

    func testEverybodyElseKeepsThePage() throws {
        let everything = try Self.topic(#""contactlessStart":true,"platformPassIncluded":true"#)
        XCTAssertEqual(offer(everything, market: nil), .unchanged)
        XCTAssertFalse(TopicSelfPlayStartRule.showsPassIncluded(topic: everything, market: nil, merchant: false))
        XCTAssertEqual(offer(everything, merchant: true), .unchanged)
        XCTAssertFalse(TopicSelfPlayStartRule.showsPassIncluded(topic: everything, market: .unitedStates, merchant: true))
        XCTAssertEqual(offer(everything, signedIn: false), .unchanged)
        XCTAssertEqual(offer(everything, closed: true), .unchanged)
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true"#, signedUp: true)), .unchanged)
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true,"merchantClosed":true"#)), .unchanged)
        XCTAssertEqual(offer(try Self.topic(#""contactlessStart":true"#, selfPlay: 0)), .unchanged)
        // An older server sends none of the fields.
        XCTAssertEqual(offer(try Self.topic()), .unchanged)
        XCTAssertFalse(TopicSelfPlayStartRule.showsPassIncluded(topic: try Self.topic(), market: .unitedStates, merchant: false))
    }

    func testChinaStartsButNeverSeesThePass() throws {
        XCTAssertEqual(TopicSelfPlayStartRule.startMarkets, [.unitedStates, .china])
        let start = try Self.topic(#""contactlessStart":true,"platformPassIncluded":true"#, price: 0)
        XCTAssertEqual(offer(start, market: .china), .start)
        XCTAssertEqual(offer(start, market: .china, merchant: true), .unchanged)
        XCTAssertEqual(offer(start, market: .china, signedIn: false), .unchanged)
        XCTAssertEqual(offer(start, market: .china, closed: true), .unchanged)
        // Without the server field a free route keeps the button of today.
        XCTAssertEqual(offer(try Self.topic(price: 0), market: .china), .unchanged)
        let included = try Self.topic(#""platformPassIncluded":true"#)
        XCTAssertEqual(offer(included, market: .china, sale: true), .unchanged)
        XCTAssertFalse(TopicSelfPlayStartRule.showsPassIncluded(topic: included, market: .china, merchant: false))
    }

    func testThePassLineStandsWhereAPriceWould() throws {
        func shows(_ topic: TopicDetail) -> Bool { TopicSelfPlayStartRule.showsPassIncluded(topic: topic, market: .unitedStates, merchant: false) }
        XCTAssertTrue(shows(try Self.topic(#""platformPassIncluded":true"#)))
        XCTAssertFalse(shows(try Self.topic(#""platformPassIncluded":true"#, price: 0)))
        XCTAssertFalse(shows(try Self.topic(#""platformPassIncluded":true"#, signedUp: true)))
    }

    func testAHeldPassIsNotForSale() {
        var pass = ApplePassSnapshot()
        XCTAssertFalse(pass.forSaleToNewMember) // not read yet
        pass.plans = [ApplePassPlan(code: "MONTH", productID: "synthetic", priceText: "-", validDays: 30)]
        pass.phase = .ready; XCTAssertTrue(pass.forSaleToNewMember)
        pass.phase = .owned(validTo: nil); XCTAssertFalse(pass.forSaleToNewMember)
        for closed in [ApplePassClosed.storefront, .merchant, .server] {
            pass.phase = .notAvailable(closed); XCTAssertFalse(pass.forSaleToNewMember)
        }
    }

    // MARK: The request

    func testTheRequestHasNoContactDetail() throws {
        let intent = try TopicSelfPlayStartIntent(topic: XCTUnwrap(SelfPlayTopicID(rawValue: 77)), requestID: "synthetic")
        let body = try JSONDecoder().decode([String: ProjectEditJSON].self, from: JSONEncoder().encode(intent))
        XCTAssertEqual(body, ["ownerType": .number(1), "ownerId": .number(77), "isUsePoint": .number(0), "payChannel": .string("APP"),
                              "requestId": .string("synthetic"), "contactless": .bool(true)])
        XCTAssertThrowsError(try TopicSelfPlayStartIntent(topic: XCTUnwrap(SelfPlayTopicID(rawValue: 77)), requestID: ""))
        XCTAssertThrowsError(try TopicSelfPlayStartIntent(topic: XCTUnwrap(SelfPlayTopicID(rawValue: 77)), requestID: String(repeating: "x", count: 65)))
    }

    func testTheRequestCheckAcceptsOnlyThisBody() throws {
        let base = try XCTUnwrap(URL(string: "https://synthetic.example/prod-api"))
        func passes(_ json: String) -> Bool {
            var request = URLRequest(url: base.appendingPathComponent("api/registration/create"))
            request.httpMethod = "POST"; request.setValue("application/json", forHTTPHeaderField: "Content-Type"); request.httpBody = Data(json.utf8)
            return TopicSelfPlayRuntimeTransport.validates(request, baseURL: base)
        }
        let good = #""ownerType":1,"ownerId":77,"isUsePoint":0,"payChannel":"APP","requestId":"r""#
        XCTAssertTrue(passes("{\(good),\"contactless\":true}"))
        XCTAssertFalse(passes("{\(good),\"contactless\":false}"))
        XCTAssertFalse(passes("{\(good)}"))
        XCTAssertFalse(passes("{\(good),\"contactless\":true,\"phone\":\"13800000000\"}"))
        XCTAssertFalse(passes("{\(good),\"contactless\":true,\"realName\":\"Synthetic\"}"))
        XCTAssertFalse(passes(#"{"ownerType":2,"ownerId":77,"isUsePoint":0,"payChannel":"APP","requestId":"r","contactless":true}"#))
        // The form request stays as it was.
        XCTAssertTrue(passes("{\(good),\"realName\":\"Synthetic\",\"phone\":\"13800000000\"}"))
    }

    func testTheClientSendsThatBodyOnceWithTheToken() async throws {
        let transport = Transport(#"{"code":200,"data":{"registrationId":701,"payableAmount":0}}"#)
        let client = try client(transport)
        let answer = await client.create(try TopicSelfPlayStartIntent(topic: XCTUnwrap(SelfPlayTopicID(rawValue: 77)), requestID: "synthetic"))
        XCTAssertEqual(answer, .created(registrationID: 701))
        XCTAssertEqual(transport.requests.count, 1)
        let sent = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(sent.url?.path, "/prod-api/api/registration/create")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        XCTAssertTrue(TopicSelfPlayRuntimeTransport.validates(sent, baseURL: try XCTUnwrap(URL(string: "https://synthetic.example/prod-api"))))
    }

    func testAMerchantHasNoClientOwner() throws {
        XCTAssertNil(try client(Transport("{}"), role: "merchant").owner)
        XCTAssertNotNil(try client(Transport("{}"), role: "club").owner)
    }

    func testAnswers() {
        func parse(_ json: String, _ status: Int = 200) -> TopicSelfPlayStartAnswer { .parse(Data(json.utf8), status: status) }
        for status in [200, 409] { XCTAssertEqual(parse(#"{"code":409,"errorCode":"SELF_PLAY_NOT_FREE","msg":"x"}"#, status), .notFree) }
        for status in [200, 403] { XCTAssertEqual(parse(#"{"code":403,"errorCode":"SELF_PLAY_CONTACTLESS_DISABLED"}"#, status), .disabled) }
        XCTAssertEqual(parse(#"{"code":401}"#), .signedOut)
        XCTAssertEqual(parse("", 401), .signedOut)
        XCTAssertEqual(parse(#"{"code":409,"msg":"x"}"#), .unknown)
        XCTAssertEqual(parse(#"{"code":403,"errorCode":"SOMETHING_NEW"}"#), .unknown)
        XCTAssertEqual(parse(#"{"code":500,"msg":"x"}"#), .unknown)
        XCTAssertEqual(parse("<html>", 502), .unknown)
        XCTAssertEqual(parse(#"{"code":200,"data":{}}"#), .unknown)
        XCTAssertEqual(parse(#"{"code":200,"data":{"registrationId":5,"payableAmount":9}}"#), .unknown) // costs money: never opened
    }

    // MARK: The start

    func testOneTapCreatesOneOrderAndLeavesNoRecord() async {
        let server = Server([.created(registrationID: 701)]), journal = Journal()
        server.onCreate = { XCTAssertEqual(journal.value?.requestID, $0.requestID) } // on the phone before it is sent
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .opened(registrationID: 701))
        XCTAssertEqual(server.calls, ["create id-1"])
        XCTAssertNil(journal.value)
    }

    func testNothingIsSentWithoutTheRecord() async {
        let server = Server([.created(registrationID: 701)]), journal = Journal(); journal.failsWrite = true
        let first = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(first, .failed)
        journal.failsWrite = false; journal.failsRead = true
        let second = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(second, .failed)
        XCTAssertTrue(server.calls.isEmpty)
    }

    func testALostAnswerKeepsTheIDAndTheNextTapGetsTheSameOrder() async throws {
        let server = Server([.unknown, .created(registrationID: 701)]), journal = Journal()
        server.topics = [try Self.topic()]; server.orders = [try Self.order(registration: 2)]
        let first = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(first, .failed)
        XCTAssertEqual(journal.value?.requestID, "id-1")
        // A new starter: the app was closed in between.
        let second = await starter(server, journal, ids: ["never"]).start(topicID: 77)
        XCTAssertEqual(second, .opened(registrationID: 701))
        XCTAssertEqual(server.calls, ["create id-1", "topic", "create id-1", "order 701"])
        XCTAssertNil(journal.value)
    }

    func testALostAnswerWhoseOrderExistsOpensTheRoute() async throws {
        let server = Server([.unknown]), journal = Journal(); server.topics = [try Self.topic(signedUp: true)]
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .opened(registrationID: nil)); XCTAssertNil(journal.value)
    }

    func testAKeptIDOfACancelledOrderBecomesOneNewIntent() async throws {
        let server = Server([.created(registrationID: 700), .created(registrationID: 701)])
        let journal = Journal(Self.record("old"))
        server.orders = [try Self.order(registration: 3, id: 700)]
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .opened(registrationID: 701))
        XCTAssertEqual(server.calls, ["create old", "order 700", "create id-1"])
    }

    func testAKeptIDWithoutAReadableOrRightOrderDoesNotOpen() async throws {
        for order in [nil, try Self.order(registration: 2, owner: 78), try Self.order(registration: 1)] {
            let server = Server([.created(registrationID: 701)]), journal = Journal(Self.record("old"))
            server.orders = order.map { [$0] } ?? []
            let result = await starter(server, journal).start(topicID: 77)
            XCTAssertEqual(result, .failed); XCTAssertEqual(journal.value?.requestID, "old")
        }
    }

    func testRefusalsEndTheIntentWithoutAnOrder() async {
        for (answer, expected) in [(TopicSelfPlayStartAnswer.notFree, TopicSelfPlayStartResult.notFree), (.disabled, .disabled)] {
            let server = Server([answer]), journal = Journal()
            let result = await starter(server, journal).start(topicID: 77)
            XCTAssertEqual(result, expected); XCTAssertNil(journal.value); XCTAssertEqual(server.calls, ["create id-1"])
        }
    }

    func testARefusedRepeatFirstAsksWhetherTheOrderExists() async throws {
        let server = Server([.disabled]), journal = Journal(Self.record("old")); server.topics = [try Self.topic(signedUp: true)]
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .opened(registrationID: nil)); XCTAssertEqual(server.calls, ["create old", "topic"])
    }

    func testASignedOutAnswerKeepsTheID() async {
        let server = Server([.signedOut]), journal = Journal()
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .signedOut); XCTAssertEqual(journal.value?.requestID, "id-1")
    }

    func testAnotherPersonNeverSeesTheAnswer() async {
        let server = Server([.created(registrationID: 701)]), journal = Journal()
        server.onCreate = { _ in server.owner = "other" }
        let result = await starter(server, journal).start(topicID: 77)
        XCTAssertEqual(result, .ignored); XCTAssertEqual(journal.value?.owner, "member")
    }

    func testASecondTapWhileOneRunsSendsNothing() async {
        let server = Server([.created(registrationID: 701)]), journal = Journal(), gate = TopicSelfPlayOperationGate()
        XCTAssertTrue(gate.acquire())
        let blocked = await starter(server, journal, gate: gate).start(topicID: 77)
        XCTAssertEqual(blocked, .ignored); XCTAssertTrue(server.calls.isEmpty)
        gate.release()
        let result = await starter(server, journal, gate: gate).start(topicID: 77)
        XCTAssertEqual(result, .opened(registrationID: 701))
        XCTAssertTrue(gate.acquire()) // released again
    }

    func testARouteReadThatSaysSignedUpEndsTheKeptStart() {
        let journal = Journal(Self.record("old")), starter = starter(Server([]), journal)
        starter.settle(topicID: 77, signedUp: false); XCTAssertNotNil(journal.value)
        starter.settle(topicID: 78, signedUp: true); XCTAssertNotNil(journal.value)
        starter.settle(topicID: 77, signedUp: true); XCTAssertNil(journal.value)
    }

    func testTheRecordIsPerPersonAndRouteAndSurvivesARestart() throws {
        let name = "selfplay-start-\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let record = Self.record("kept")
        try TopicSelfPlayStartDefaultsJournal(defaults: defaults).write(record)
        let again = TopicSelfPlayStartDefaultsJournal(defaults: defaults)
        XCTAssertEqual(try again.record(owner: "member", topicID: 77), record)
        XCTAssertNil(try again.record(owner: "other", topicID: 77)); XCTAssertNil(try again.record(owner: "member", topicID: 78))
        again.clear(Self.record("different")); XCTAssertNotNil(try again.record(owner: "member", topicID: 77))
        again.clear(record); XCTAssertNil(try again.record(owner: "member", topicID: 77))
        // The lock of the form sign-up is another one.
        let form = TopicSelfPlayDefaultsJournal(defaults: defaults)
        try again.write(record)
        XCTAssertNil(try form.pending(owner: "member", topic: XCTUnwrap(SelfPlayTopicID(rawValue: 77))))
    }

    // MARK: Helpers

    private static func record(_ id: String) -> TopicSelfPlayStartRecord { TopicSelfPlayStartRecord(owner: "member", topicID: 77, requestID: id) }

    private func starter(_ server: Server, _ journal: Journal, ids: [String] = ["id-1", "id-2"],
                         gate: TopicSelfPlayOperationGate? = nil) -> TopicSelfPlayStarter {
        var left = ids
        return TopicSelfPlayStarter(client: server, journal: journal, gate: gate ?? TopicSelfPlayOperationGate(), newID: { left.removeFirst() })
    }

    private func client(_ transport: Transport, role: String = "player") throws -> TopicSelfPlayStartClient {
        let session = PublishingSession(namespace: "synthetic", accountID: 5, epoch: UUID(), role: role, region: .china)
        let credentials = try PublishingCredentials(session: session, token: "synthetic-token")
        return TopicSelfPlayStartClient(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://synthetic.example/prod-api"))),
                                        transport: transport, credentials: { credentials })
    }
}

@MainActor private final class Server: TopicSelfPlayStartServing {
    var owner: String? = "member"
    var answers: [TopicSelfPlayStartAnswer]
    var orders: [OrderLifecycleDetail] = []
    var topics: [TopicDetail] = []
    var calls: [String] = []
    var onCreate: ((TopicSelfPlayStartIntent) -> Void)?
    init(_ answers: [TopicSelfPlayStartAnswer]) { self.answers = answers }
    func create(_ intent: TopicSelfPlayStartIntent) async -> TopicSelfPlayStartAnswer {
        calls.append("create \(intent.requestID)"); onCreate?(intent)
        return answers.removeFirst()
    }
    func order(registrationID: Int) async throws -> OrderLifecycleDetail {
        calls.append("order \(registrationID)")
        guard !orders.isEmpty else { throw APIError.httpStatus(503) }
        return orders.removeFirst()
    }
    func topic(id: Int) async throws -> TopicDetail {
        calls.append("topic")
        guard !topics.isEmpty else { throw APIError.httpStatus(503) }
        return topics.removeFirst()
    }
}

@MainActor private final class Journal: TopicSelfPlayStartJournaling {
    var value: TopicSelfPlayStartRecord?
    var failsWrite = false, failsRead = false
    init(_ value: TopicSelfPlayStartRecord? = nil) { self.value = value }
    func record(owner: String, topicID: Int) throws -> TopicSelfPlayStartRecord? {
        if failsRead { throw APIError.malformedResponse }
        return value?.owner == owner && value?.topicID == topicID ? value : nil
    }
    func write(_ record: TopicSelfPlayStartRecord) throws {
        if failsWrite { throw APIError.malformedResponse }
        value = record
    }
    func clear(_ record: TopicSelfPlayStartRecord) { if value == record { value = nil } }
}

@MainActor private final class Transport: HTTPTransport {
    let body: Data
    var requests: [URLRequest] = []
    init(_ body: String) { self.body = Data(body.utf8) }
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (body, 200) }
}
