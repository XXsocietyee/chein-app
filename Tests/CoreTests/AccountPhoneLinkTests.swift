import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Phone linking (chengyin `docs/api/account-link.md`, storyboard 1222). Synthetic numbers, tokens and replies only.
private final class LinkTransport: HTTPTransport {
    var replies: [Result<(String, Int), Error>]
    private(set) var requests: [URLRequest] = []
    init(_ replies: [Result<(String, Int), Error>]) { self.replies = replies }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
        let (text, status) = try replies.removeFirst().get()
        return (Data(text.utf8), status)
    }
    func body(_ index: Int) -> String { String(decoding: requests[index].httpBody ?? Data(), as: UTF8.self) }
}

@MainActor private final class LinkService: AccountPhoneLinkServing {
    var links: [AccountPhoneLinkReply] = []
    var confirms: [AccountPhoneLinkReply] = []
    var sendError: Error?
    var profile: Account?
    /// Runs while a request is out.
    var during: (@MainActor () -> Void)?
    private(set) var sent: [String] = []
    private(set) var linked: [(phone: String, code: String, token: String)] = []
    private(set) var tickets: [String?] = []
    func sendCode(phone: String) async throws { sent.append(phone); during?(); if let sendError { throw sendError } }
    func link(phone: String, code: String, token: String) async -> AccountPhoneLinkReply {
        linked.append((phone, code, token)); during?()
        return links.removeFirst()
    }
    func confirm(_ ticket: AccountPhoneLinkTicket, token: String) async -> AccountPhoneLinkReply {
        tickets.append(ticket.take()); during?()
        return confirms.removeFirst()
    }
    func account(for result: LoginResult) async -> Account? { profile }
}

@MainActor private final class LinkHost {
    var snapshot = AuthChannelSessionSnapshot(epoch: 4, accountID: 42)
    var token: String? = "old-token"
    var now = Date(timeIntervalSince1970: 1_000)
    var saved: [LoginResult] = []
    var expired: [String] = []
    var storageFails = false
    let service = LinkService()
    lazy var flow = AccountPhoneLinkFlow(
        service: service, session: { [unowned self] in snapshot }, token: { [unowned self] in token },
        commit: { [unowned self] result, expected in
            guard snapshot == expected else { return false }
            if storageFails { throw APIError.invalidConfiguration }
            saved.append(result); token = result.token
            snapshot = AuthChannelSessionSnapshot(epoch: snapshot.epoch + 1, accountID: result.account.id)
            return true
        },
        onSignInExpired: { [unowned self] in expired.append($0) }, now: { [unowned self] in now })
}

private func member(_ id: Int, xp: Int = 0) -> Account {
    Account(id: id, nickname: "", avatar: "", role: "player", userType: 1, xp: xp, level: 1)
}
private let phone = "13800008001"
private let masked = "138****8001"

@MainActor final class AccountPhoneLinkServiceTests: XCTestCase {
    private let session = #""token":"new-token","data":{"id":42,"userType":1,"avatar":"","nickname":"","role":"player"}"#

    private func service(_ transport: LinkTransport) throws -> AccountPhoneLinkService {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!)
        return AccountPhoneLinkService(configuration: configuration, transport: transport,
                                       auth: AuthChannelService(configuration: configuration, transport: transport))
    }
    private func reply(_ json: String, status: Int = 200, confirming: Bool = false) -> AccountPhoneLinkReply {
        AccountPhoneLinkService.reply(data: Data(json.utf8), status: status, confirming: confirming)
    }
    private func failure(_ value: AccountPhoneLinkReply) -> AccountPhoneLinkFailure? {
        if case .failed(let failure) = value { return failure }
        return nil
    }
    private func error(_ code: String, _ extra: String = "") -> String { #"{"code":500,"msg":"any words","errorCode":"\#(code)"\#(extra)}"# }

    func testLinkSendsOneFormRequestWithTheTokenAndReadsTheNewSession() async throws {
        let transport = LinkTransport([.success((#"{"code":200,"result":"LINKED",\#(session)}"#, 200))])
        let answer = try await service(transport).link(phone: phone, code: "482913", token: "old-token")
        guard case .linked(let result) = answer else { return XCTFail("expected linked") }
        XCTAssertEqual(result.token, "new-token"); XCTAssertEqual(result.account.id, 42)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests[0].url?.path, "/gateway/api/account/phone/link")
        XCTAssertNil(transport.requests[0].url?.query)
        XCTAssertEqual(transport.requests[0].httpMethod, "POST")
        XCTAssertEqual(transport.requests[0].value(forHTTPHeaderField: "Authorization"), "old-token")
        XCTAssertEqual(transport.body(0), "phone=13800008001&code=482913")
    }

    func testEverySuccessReply() {
        guard case .alreadyLinked = reply(#"{"code":200,"result":"ALREADY_LINKED"}"#) else { return XCTFail("already") }
        guard case .joined(let result) = reply(#"{"code":200,"result":"JOINED","token":"t2","data":{"id":7,"role":"player"}}"#, confirming: true)
        else { return XCTFail("joined") }
        XCTAssertEqual(result.account.id, 7)
        // A success without a usable new session is never called a success: the old token is dead.
        for body in [#"{"code":200,"result":"LINKED"}"#, #"{"code":200,"result":"JOINED","token":"","data":{"id":7}}"#,
                     #"{"code":200,"result":"JOINED","token":"t","data":{"id":0}}"#, #"{"code":200,"result":"NEW_WORD",\#(session)}"#] {
            XCTAssertEqual(failure(reply(body)), .network, body)
            XCTAssertEqual(failure(reply(body, confirming: true)), .replyLost, body)
        }
    }

    func testEveryErrorCode() {
        let expected: [(String, AccountPhoneLinkFailure)] = [
            ("ACCOUNT_LINK_DISABLED", .disabled), ("ACCOUNT_LINK_PHONE_INVALID", .invalidPhone), ("ACCOUNT_LINK_CODE_INVALID", .wrongCode),
            ("ACCOUNT_LINK_TICKET_INVALID", .ticketExpired), ("ACCOUNT_LINK_BUSY", .busy), ("SOMETHING_NEW", .refused)
        ]
        for (code, failure) in expected { XCTAssertEqual(self.failure(reply(error(code))), failure, code) }
        XCTAssertEqual(failure(reply(#"{"code":500,"msg":"验证码错误或已过期"}"#)), .refused, "the message never decides")
        XCTAssertEqual(failure(reply(#"{"code":401}"#)), .signInExpired)
        XCTAssertEqual(failure(reply("{}", status: 401)), .signInExpired)
        XCTAssertEqual(failure(reply("{}", status: 429)), .rateLimited)
        XCTAssertEqual(failure(reply("<html>", status: 502)), .network)
        XCTAssertEqual(failure(reply("<html>", status: 502, confirming: true)), .replyLost)
    }

    func testConfirmNeedsATicketAndNeverPrintsIt() {
        guard case .confirmNeeded(let ticket) = reply(error("ACCOUNT_LINK_CONFIRM_REQUIRED", #","nextStep":"CONFIRM","linkTicket":"secret-1""#))
        else { return XCTFail("confirm") }
        var dumped = ""; dump(ticket, to: &dumped)
        for text in ["\(ticket)", String(reflecting: ticket), dumped] { XCTAssertFalse(text.contains("secret-1")) }
        // VERIFY_SMS belongs to the mini-program; without a ticket there is nothing to confirm.
        XCTAssertEqual(failure(reply(error("ACCOUNT_LINK_CONFIRM_REQUIRED", #","nextStep":"VERIFY_SMS","phone":"x""#))), .refused)
        XCTAssertEqual(failure(reply(error("ACCOUNT_LINK_CONFIRM_REQUIRED", #","nextStep":"CONFIRM""#))), .refused)
    }

    func testSupportRepliesKeepOnlyReviewOpen() {
        func open(_ json: String) -> Bool? { if case .supportNeeded(let open) = reply(json) { return open }; return nil }
        XCTAssertEqual(open(error("ACCOUNT_LINK_REVIEW_REQUIRED", #","reviewOpen":true"#)), true)
        XCTAssertEqual(open(error("ACCOUNT_LINK_REVIEW_REQUIRED")), false)
        XCTAssertEqual(open(error("ACCOUNT_LINK_REVIEW_REQUIRED", #","reviewOpen":"true""#)), false)
        // Only a review may open the order; a conflict never does, whatever else the reply says.
        XCTAssertEqual(open(error("ACCOUNT_LINK_IDENTIFIER_CONFLICT", #","reviewOpen":true"#)), false)
        XCTAssertEqual(open(error("ACCOUNT_LINK_ACCOUNT_UNAVAILABLE")), false)
    }

    func testATicketGoesOutOnce() async throws {
        let transport = LinkTransport([.failure(URLError(.timedOut)), .success((#"{"code":200,"result":"JOINED",\#(session)}"#, 200))])
        let service = try service(transport)
        let ticket = try XCTUnwrap(AccountPhoneLinkTicket("one+time/ticket="))
        XCTAssertFalse(ticket.isSpent)
        let first = await service.confirm(ticket, token: "old-token")
        XCTAssertEqual(failure(first), .replyLost)
        XCTAssertTrue(ticket.isSpent)
        let second = await service.confirm(ticket, token: "old-token")
        XCTAssertEqual(failure(second), .ticketExpired)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests[0].url?.path, "/gateway/api/account/phone/link/confirm")
        XCTAssertEqual(transport.body(0), "linkTicket=one%2Btime%2Fticket%3D")
    }

    func testNoConnectionIsNotALostReply() async throws {
        let transport = LinkTransport([.failure(URLError(.notConnectedToInternet)), .failure(URLError(.networkConnectionLost)), .failure(APIError.notConfigured)])
        let service = try service(transport)
        let offline = await service.confirm(try XCTUnwrap(AccountPhoneLinkTicket("a")), token: "t")
        XCTAssertEqual(failure(offline), .network)
        let dropped = await service.confirm(try XCTUnwrap(AccountPhoneLinkTicket("b")), token: "t")
        XCTAssertEqual(failure(dropped), .replyLost)
        let refusedRoute = await service.confirm(try XCTUnwrap(AccountPhoneLinkTicket("c")), token: "t")
        XCTAssertEqual(failure(refusedRoute), .disabled)
    }

    func testBadInputNeverLeavesTheDevice() async throws {
        let transport = LinkTransport([]), service = try service(transport)
        let short = await service.link(phone: "1380000", code: "482913", token: "t")
        XCTAssertEqual(failure(short), .invalidPhone)
        let american = await service.link(phone: "+14155550132", code: "482913", token: "t")
        XCTAssertEqual(failure(american), .invalidPhone, "only a mainland number can be linked")
        let code = await service.link(phone: phone, code: "48", token: "t")
        XCTAssertEqual(failure(code), .wrongCode)
        let token = await service.link(phone: phone, code: "482913", token: "")
        XCTAssertEqual(failure(token), .signInExpired)
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testTheProductionGateOpensExactlyTheseTwoRoutesAndTheFlagIsKnown() {
        for path in ["/api/account/phone/link", "/api/account/phone/link/confirm"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
        }
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/account/phone/link/confirm/extra"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/account/phone"))
        XCTAssertEqual("/" + AccountPhoneLinkContract.linkPath, "/api/account/phone/link")
        XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains("accountLink"))
    }

    func testTheTransportCheckAdmitsOnlyTheExactRequests() throws {
        let api = try APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!)
        func make(_ path: String, _ fields: [(String, String)], token: String = "token-a") throws -> URLRequest {
            try AccountPhoneLinkService.request(baseURL: api.baseURL, path: path, fields: fields, token: token)
        }
        let link = try make(AccountPhoneLinkContract.linkPath, [("phone", phone), ("code", "482913")])
        let confirm = try make(AccountPhoneLinkContract.confirmPath, [("linkTicket", "one+time/ticket=")])
        for request in [link, confirm] {
            XCTAssertTrue(AccountPhoneLinkContract.accepts(request, configuration: api, token: "token-a"))
            XCTAssertFalse(AccountPhoneLinkContract.accepts(request, configuration: api, token: "token-b"), "another session")
            XCTAssertFalse(AccountPhoneLinkContract.accepts(request, configuration: api, token: nil))
        }
        func changed(_ request: URLRequest, _ change: (inout URLRequest) -> Void) -> URLRequest { var copy = request; change(&copy); return copy }
        let refused: [(String, URLRequest)] = [
            ("extra field", changed(link) { $0.httpBody = Data("phone=\(phone)&code=482913&member=9".utf8) }),
            ("order", changed(link) { $0.httpBody = Data("code=482913&phone=\(phone)".utf8) }),
            ("no code", changed(link) { $0.httpBody = Data("phone=\(phone)".utf8) }),
            ("other encoding", changed(link) { $0.httpBody = Data("phone=%31\(phone.dropFirst())&code=482913".utf8) }),
            ("no body", changed(link) { $0.httpBody = nil }), ("GET", changed(link) { $0.httpMethod = "GET" }),
            ("query", changed(link) { $0.url = URL(string: link.url!.absoluteString + "?a=1") }),
            ("host", changed(link) { $0.url = URL(string: "https://other.example.com/gateway/api/account/phone/link") }),
            ("other route", changed(link) { $0.url = api.baseURL.appendingPathComponent("api/account/phone") }),
            ("header", changed(link) { $0.setValue("1", forHTTPHeaderField: "X-Other") }),
            ("ticket on the link", changed(confirm) { $0.url = link.url }),
            ("+1", try make(AccountPhoneLinkContract.linkPath, [("phone", "+14155550132"), ("code", "482913")])),
            ("short code", try make(AccountPhoneLinkContract.linkPath, [("phone", phone), ("code", "48")])),
            ("empty ticket", try make(AccountPhoneLinkContract.confirmPath, [("linkTicket", "")]))
        ]
        for (label, request) in refused { XCTAssertFalse(AccountPhoneLinkContract.accepts(request, configuration: api, token: "token-a"), label) }
    }

    func testTheFlagIsOffUnlessTheServerSendsAnExactTrue() throws {
        func on(_ json: String) throws -> Bool { try LaunchFeatureFlags.decode(Data(json.utf8)).isOn(AccountPhoneLinkContract.featureFlagKey) }
        XCTAssertFalse(LaunchFeatureFlags.allOff.isOn(AccountPhoneLinkContract.featureFlagKey))
        XCTAssertFalse(try on(#"{"code":200,"data":{"drops":true}}"#))
        XCTAssertFalse(try on(#"{"code":200,"data":{"accountLink":1}}"#))
        XCTAssertTrue(try on(#"{"code":200,"data":{"accountLink":true}}"#))
    }

    func testOnlyAMainlandNumberIsMasked() {
        XCTAssertEqual(AccountPhoneMask.text(phone), masked)
        XCTAssertNil(AccountPhoneMask.text("+14155550132"))
    }
}

@MainActor final class AccountPhoneLinkFlowTests: XCTestCase {
    private func open(_ host: LinkHost, from start: AccountPhoneLinkStart = .profile) { host.flow.open(from: start) }
    private func ticket() throws -> AccountPhoneLinkTicket { try XCTUnwrap(AccountPhoneLinkTicket("ticket-1")) }

    func testFreeNumberSavesTheNewSession() async {
        let host = LinkHost(); open(host)
        host.service.links = [.linked(LoginResult(token: "new-token", account: member(42)))]
        host.service.profile = member(42, xp: 900)
        await host.flow.sendCode(phone: phone)
        XCTAssertTrue(host.flow.state.codeSent); XCTAssertEqual(host.service.sent, [phone])
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.service.linked.first?.token, "old-token")
        XCTAssertEqual(host.saved.map(\.token), ["new-token"]); XCTAssertEqual(host.saved.first?.account.xp, 900)
        XCTAssertEqual(host.flow.state.outcome, .linked(maskedPhone: masked, memberChanged: false))
        XCTAssertFalse(host.flow.holdsCredential)
    }

    func testTheReplyIsEnoughWhenTheAccountCannotBeRead() async {
        let host = LinkHost(); open(host)
        host.service.links = [.linked(LoginResult(token: "new-token", account: member(42)))]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.saved.first?.account.id, 42, "the old token is dead, so the new one is kept anyway")
    }

    func testAlreadyLinkedKeepsTheCurrentSession() async {
        let host = LinkHost(); open(host)
        host.service.links = [.alreadyLinked]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertTrue(host.saved.isEmpty); XCTAssertEqual(host.token, "old-token")
        XCTAssertEqual(host.flow.state.outcome, .linked(maskedPhone: masked, memberChanged: false))
    }

    func testJoinAsksFirstThenReportsTheChangedMember() async throws {
        let host = LinkHost(); open(host, from: .checkout)
        host.service.links = [.confirmNeeded(try ticket())]
        host.service.confirms = [.joined(LoginResult(token: "kept-token", account: member(7)))]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.flow.state.question, .join(maskedPhone: masked))
        XCTAssertTrue(host.saved.isEmpty); XCTAssertTrue(host.service.tickets.isEmpty, "nothing is sent before the tap")
        await host.flow.join()
        XCTAssertEqual(host.service.tickets, ["ticket-1"]); XCTAssertEqual(host.saved.map(\.account.id), [7])
        XCTAssertEqual(host.flow.state.outcome, .linked(maskedPhone: masked, memberChanged: true))
        await host.flow.join()
        XCTAssertEqual(host.service.tickets.count, 1)
    }

    func testCancelAtTheJoinQuestionSendsAndChangesNothing() async throws {
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket())]
        await host.flow.link(phone: phone, code: "482913")
        host.flow.close()
        await host.flow.join()
        XCTAssertTrue(host.service.tickets.isEmpty); XCTAssertTrue(host.saved.isEmpty)
        XCTAssertNil(host.flow.state.question); XCTAssertNil(host.flow.state.outcome); XCTAssertEqual(host.token, "old-token")
    }

    func testLostJoinReplyIsNeverSentAgain() async throws {
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket())]
        host.service.confirms = [.failed(.replyLost)]
        await host.flow.link(phone: phone, code: "482913"); await host.flow.join()
        XCTAssertEqual(host.flow.state.outcome, .signInAgain(maskedPhone: masked))
        await host.flow.join()
        XCTAssertEqual(host.service.tickets.count, 1)
    }

    func testExpiredJoinGoesBackToTheStart() async throws {
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket())]
        host.service.confirms = [.failed(.ticketExpired)]
        await host.flow.link(phone: phone, code: "482913"); await host.flow.join()
        XCTAssertEqual(host.flow.state.outcome, .expired); XCTAssertTrue(host.saved.isEmpty)
    }

    func testNoConnectionWhileJoiningStaysInTheFormAndNeedsANewCode() async throws {
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket())]
        host.service.confirms = [.failed(.network)]
        await host.flow.link(phone: phone, code: "482913"); await host.flow.join()
        XCTAssertEqual(host.flow.state.issue, .network); XCTAssertTrue(host.flow.state.codeSpent)
        XCTAssertNil(host.flow.state.outcome); XCTAssertNil(host.flow.state.question)
    }

    func testSupportWithAnOpenReviewAtTheCheckoutMayPay() async {
        let host = LinkHost(); open(host, from: .checkout)
        host.service.links = [.supportNeeded(reviewOpen: true)]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.flow.state.question, .support(.payOrContact))
        host.flow.continueToPay()
        XCTAssertEqual(host.flow.state.outcome, .payWith(phone: phone)); XCTAssertTrue(host.saved.isEmpty)
    }

    func testSupportFromTheProfileOnlyOffersContact() async {
        let host = LinkHost(); open(host)
        host.service.links = [.supportNeeded(reviewOpen: true)]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.flow.state.question, .support(.contact))
        host.flow.continueToPay()
        XCTAssertNil(host.flow.state.outcome)
        host.flow.contactSupport()
        XCTAssertEqual(host.flow.state.outcome, .contactSupport(reviewOpen: true))
    }

    func testSupportWithoutAReviewNeverOffersToPay() async {
        for start in [AccountPhoneLinkStart.checkout, .profile] {
            let host = LinkHost(); open(host, from: start)
            host.service.links = [.supportNeeded(reviewOpen: false)]
            await host.flow.link(phone: phone, code: "482913")
            XCTAssertEqual(host.flow.state.question, .support(.contactOnly))
            host.flow.continueToPay()
            XCTAssertNil(host.flow.state.outcome)
            host.flow.contactSupport()
            XCTAssertEqual(host.flow.state.outcome, .contactSupport(reviewOpen: false))
        }
    }

    func testFiveWrongCodesLockThatNumberForFiveMinutes() async {
        let host = LinkHost(); open(host)
        host.service.links = Array(repeating: .failed(.wrongCode), count: 6)
        for _ in 1...4 {
            await host.flow.link(phone: phone, code: "000000")
            XCTAssertEqual(host.flow.state.issue, .wrongCode)
            host.flow.codeChanged()
            XCTAssertNil(host.flow.state.issue)
        }
        await host.flow.link(phone: phone, code: "000000")
        XCTAssertEqual(host.flow.state.issue, .tooManyTries); XCTAssertTrue(host.flow.isLocked(at: host.now))
        await host.flow.link(phone: phone, code: "482913"); await host.flow.sendCode(phone: phone)
        XCTAssertEqual(host.service.linked.count, 5); XCTAssertTrue(host.service.sent.isEmpty, "a fresh code would be refused too")
        // Closing the form does not lift the lock; another number is free to try.
        host.flow.close(); open(host); host.flow.phoneChanged(phone)
        XCTAssertEqual(host.flow.state.issue, .tooManyTries)
        host.flow.phoneChanged("13900000000")
        XCTAssertNil(host.flow.state.issue); XCTAssertFalse(host.flow.isLocked(at: host.now))
        host.now += 301
        host.flow.phoneChanged(phone)
        XCTAssertNil(host.flow.state.lockedUntil)
        await host.flow.link(phone: phone, code: "000000")
        XCTAssertEqual(host.flow.state.issue, .wrongCode, "the count starts again")
    }

    func testCodeRequestErrors() async {
        let cases: [(Error, AccountPhoneLinkIssue)] = [
            (AuthChannelError.smsDailyLimit, .dailyLimit), (AuthChannelError.rateLimited, .codeTooSoon), (AuthChannelError.invalidPhone, .invalidPhone),
            (APIError.businessCode(500), .codeNotSent), (URLError(.timedOut), .network), (URLError(.notConnectedToInternet), .network)
        ]
        for (error, issue) in cases {
            let host = LinkHost(); open(host)
            host.service.sendError = error
            await host.flow.sendCode(phone: phone)
            XCTAssertEqual(host.flow.state.issue, issue); XCTAssertFalse(host.flow.state.codeSent)
        }
    }

    func testResendWaitsSixtySecondsAlsoAfterClosing() async {
        let host = LinkHost(); open(host)
        await host.flow.sendCode(phone: phone)
        XCTAssertEqual(host.flow.resendRemaining(at: host.now), 60)
        host.flow.close(); open(host)
        await host.flow.sendCode(phone: phone)
        XCTAssertEqual(host.service.sent.count, 1); XCTAssertEqual(host.flow.state.issue, .codeTooSoon)
        host.now += 60
        await host.flow.sendCode(phone: phone)
        XCTAssertEqual(host.service.sent.count, 2)
    }

    func testAFailedSendWithoutAConnectionCanBeRepeatedAtOnce() async {
        let host = LinkHost(); open(host)
        host.service.sendError = URLError(.notConnectedToInternet)
        await host.flow.sendCode(phone: phone)
        XCTAssertEqual(host.flow.resendRemaining(at: host.now), 0)
    }

    /// The code can arrive although the answer was lost: the form takes it. A refusal or an offline phone sent nothing.
    func testALostSendAnswerTakesTheCodeAndSaysNothingIsSent() async {
        let cases: [(Error, Bool)] = [(URLError(.timedOut), true), (URLError(.networkConnectionLost), true), (APIError.httpStatus(502), true),
                                      (APIError.httpStatus(426), false), (URLError(.notConnectedToInternet), false),
                                      (APIError.businessCode(500), false), (AuthChannelError.smsDailyLimit, false)]
        for (error, expected) in cases {
            let host = LinkHost(); open(host)
            host.service.sendError = error
            await host.flow.sendCode(phone: phone)
            XCTAssertEqual(host.flow.state.codeUnconfirmed, expected, "\(error)"); XCTAssertFalse(host.flow.state.codeSent)
            XCTAssertEqual(host.service.sent.count, 1)
            host.flow.phoneChanged("13800008002")
            XCTAssertFalse(host.flow.state.codeUnconfirmed, "another number starts clean")
        }
    }

    // MARK: every step has a way on and a way back

    func testEveryPhoneLinkStepHasAWayOnAndBack() async throws {
        let sends: [Error?] = [nil, URLError(.timedOut), URLError(.notConnectedToInternet), APIError.businessCode(500), AuthChannelError.smsDailyLimit]
        for error in sends {
            let host = LinkHost(); open(host)
            host.service.sendError = error
            await host.flow.sendCode(phone: phone)
            let label = "send \(String(describing: error))", state = host.flow.state
            XCTAssertFalse(state.isWorking, label); XCTAssertNil(state.outcome, label)
            // On: the code, or another text at once or after the wait.
            host.service.sendError = nil
            if state.codeSent || state.codeUnconfirmed {
                host.service.links = [.alreadyLinked]
                await host.flow.link(phone: phone, code: "482913")
                XCTAssertNotNil(host.flow.state.outcome, label)
            } else {
                host.now += AccountPhoneLinkFlow.resendSeconds
                await host.flow.sendCode(phone: phone)
                XCTAssertTrue(host.flow.state.codeSent, label)
            }
            // Back: 取消 leaves nothing behind.
            open(host); host.flow.close()
            XCTAssertNil(host.flow.state.issue, label); XCTAssertNil(host.flow.state.outcome, label); XCTAssertFalse(host.flow.state.codeSent, label)
        }
        let answers: [AccountPhoneLinkFailure] = [.wrongCode, .invalidPhone, .ticketExpired, .busy, .disabled, .rateLimited, .signInExpired, .network, .replyLost, .refused]
        for failure in answers {
            let host = LinkHost(); open(host)
            host.service.links = [.failed(failure), .alreadyLinked]
            await host.flow.link(phone: phone, code: "482913")
            XCTAssertFalse(host.flow.state.isWorking, "\(failure)"); XCTAssertFalse(host.flow.holdsCredential, "\(failure)")
            if host.flow.state.outcome == nil {
                XCTAssertNotNil(host.flow.state.issue, "\(failure)")
                host.flow.codeChanged()
                XCTAssertNil(host.flow.state.issue, "\(failure)")
                await host.flow.link(phone: phone, code: "482914")
                XCTAssertEqual(host.flow.state.outcome, .linked(maskedPhone: masked, memberChanged: false), "\(failure)")
            }
        }
        // The question closes with either answer.
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket()), .confirmNeeded(try ticket())]
        await host.flow.link(phone: phone, code: "482913"); XCTAssertNotNil(host.flow.state.question)
        host.flow.close(); XCTAssertNil(host.flow.state.question)
        open(host); host.service.confirms = [.failed(.network)]
        await host.flow.link(phone: phone, code: "482913"); await host.flow.join()
        XCTAssertNil(host.flow.state.question); XCTAssertFalse(host.flow.state.isWorking)
    }

    func testClosingWhileLinkingStillSavesTheNewSession() async {
        let host = LinkHost(); open(host)
        host.service.links = [.linked(LoginResult(token: "new-token", account: member(42)))]
        host.service.during = { XCTAssertTrue(host.flow.holdsCredential); host.flow.close() }
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.saved.map(\.token), ["new-token"], "the server already ended the old sign-in")
        XCTAssertNil(host.flow.state.outcome); XCTAssertNil(host.flow.state.work)
    }

    func testClosingWhileLinkingDropsTheQuestion() async throws {
        let host = LinkHost(); open(host)
        host.service.links = [.confirmNeeded(try ticket())]
        host.service.during = { host.flow.close() }
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertNil(host.flow.state.question)
        await host.flow.join()
        XCTAssertTrue(host.service.tickets.isEmpty)
    }

    func testASessionThatChangedMeanwhileIsLeftAlone() async {
        let host = LinkHost(); open(host)
        host.service.links = [.linked(LoginResult(token: "new-token", account: member(42)))]
        host.service.during = { host.snapshot = AuthChannelSessionSnapshot(epoch: 9, accountID: nil) }
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertTrue(host.saved.isEmpty); XCTAssertEqual(host.flow.state.outcome, .signedOut)
    }

    func testRemainingAnswers() async {
        func after(_ failure: AccountPhoneLinkFailure) async -> LinkHost {
            let host = LinkHost(); open(host)
            host.service.links = [.failed(failure)]
            await host.flow.link(phone: phone, code: "482913")
            return host
        }
        let disabled = await after(.disabled)
        XCTAssertEqual(disabled.flow.state.outcome, .disabled); XCTAssertFalse(disabled.flow.isAvailable)
        let signedOut = await after(.signInExpired)
        XCTAssertEqual(signedOut.expired, ["old-token"]); XCTAssertEqual(signedOut.flow.state.outcome, .signedOut)
        let offline = await after(.network)
        XCTAssertEqual(offline.flow.state.issue, .network); XCTAssertFalse(offline.flow.state.codeSpent, "the code can be tried again")
        let busy = await after(.busy)
        XCTAssertEqual(busy.flow.state.issue, .busy)
        let limited = await after(.rateLimited)
        XCTAssertEqual(limited.flow.state.issue, .codeTooSoon)
        for host in [disabled, signedOut, offline, busy, limited] { XCTAssertTrue(host.saved.isEmpty) }
    }

    func testStorageFailureIsShown() async {
        let host = LinkHost(); open(host); host.storageFails = true
        host.service.links = [.linked(LoginResult(token: "new-token", account: member(42)))]
        await host.flow.link(phone: phone, code: "482913")
        XCTAssertEqual(host.flow.state.issue, .storage); XCTAssertNil(host.flow.state.outcome)
    }

    func testWithoutAServiceNothingIsOffered() async {
        let flow = AccountPhoneLinkFlow(service: nil, session: { .init(epoch: 0, accountID: 42) }, token: { "t" }, commit: { _, _ in true })
        XCTAssertFalse(flow.isAvailable)
        await flow.sendCode(phone: phone); await flow.link(phone: phone, code: "482913")
        XCTAssertEqual(flow.state, AccountPhoneLinkState())
    }
}

final class TopicCheckoutPhoneLinkTests: XCTestCase {
    private let draft = TopicCheckoutDraft(ticketID: "standard", name: "Synthetic", promoCode: "CODE10", promoApplied: true, checkingOut: true)

    func testTheInputIsHandedBackOnce() {
        var link = TopicCheckoutPhoneLink()
        XCTAssertNil(link.takeDraft())
        link.keep(draft)
        link.finished(.linked(maskedPhone: masked, memberChanged: true), accountID: 7)
        XCTAssertEqual(link.takeDraft(), draft); XCTAssertNil(link.takeDraft())
    }

    func testAChangedMemberIsCheckedForTheTicket() {
        var link = TopicCheckoutPhoneLink()
        link.finished(.linked(maskedPhone: masked, memberChanged: false), accountID: 42)
        XCTAssertFalse(link.needsOwnershipCheck)
        link.finished(.linked(maskedPhone: masked, memberChanged: true), accountID: 7)
        XCTAssertTrue(link.needsOwnershipCheck)
        link.ownershipChecked(purchased: true)
        XCTAssertTrue(link.alreadyPurchased); XCTAssertFalse(link.needsOwnershipCheck)
    }

    func testAJoinThatFinishedAfterClosingIsNoticedToo() {
        var link = TopicCheckoutPhoneLink()
        link.seen(accountID: 42); link.seen(accountID: 42); link.seen(accountID: nil)
        XCTAssertFalse(link.needsOwnershipCheck)
        link.seen(accountID: 7)
        XCTAssertTrue(link.needsOwnershipCheck)
    }

    func testTheReviewNumberIsForThisMemberAndIsForgottenWhenRefused() {
        var link = TopicCheckoutPhoneLink()
        XCTAssertNil(link.orderPhone(bound: nil, accountID: 42))
        link.finished(.payWith(phone: phone), accountID: 42)
        XCTAssertEqual(link.orderPhone(bound: nil, accountID: 42), phone)
        XCTAssertNil(link.orderPhone(bound: nil, accountID: 7)); XCTAssertNil(link.orderPhone(bound: nil, accountID: nil))
        link.reviewPhoneRefused()
        XCTAssertNil(link.orderPhone(bound: nil, accountID: 42))
        link.finished(.payWith(phone: phone), accountID: 42)
        link.finished(.linked(maskedPhone: masked, memberChanged: false), accountID: 42)
        XCTAssertEqual(link.orderPhone(bound: "13900000000", accountID: 42), "13900000000")
    }

    func testOtherEndingsChangeNothing() {
        for outcome in [AccountPhoneLinkOutcome.contactSupport(reviewOpen: true), .expired, .signInAgain(maskedPhone: masked), .disabled, .signedOut] {
            var link = TopicCheckoutPhoneLink(); link.keep(draft)
            link.finished(outcome, accountID: 42)
            XCTAssertEqual(link.draft, draft); XCTAssertNil(link.reviewPhone); XCTAssertFalse(link.needsOwnershipCheck)
        }
    }
}
