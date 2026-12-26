import XCTest
import SwiftUI
import CheinDesign
import CheinRoute
import L11Checkout
@testable import Questify

/// QA-201: the live event pages' mapping from the server reads.
/// Server examples follow the backend: ApiActivityController.activityInfo → ActivityInfoVO, and
/// OfficialEventServiceImpl.detail (baseVo + story / participants / missions).
@MainActor final class QA201LiveEventDetailTests: XCTestCase {
    private let activityJSON = #"""
    {"id":992031,"name":"外滩夜行","description":"沿江走一圈","imgUrl":"https://cdn.example.com/a.jpg",
     "addressName":"外滩观景平台","startDate":"2026-12-28 19:00:00","endDate":"2026-12-28 21:00:00",
     "sysCategoryList":[{"categoryName":"城市探索"}],"stateText":"报名中",
     "collaboratorsList":[{"id":1,"memberId":77,"memberNickname":"阿城"}],
     "registrationCount":12,"commentCount":0,"averageRating":0.0,"isSignUp":0,
     "omsTicketList":[{"id":5,"name":"标准票","price":68.00,"startTime":"2026-12-28 19:00:00",
       "endTime":"2026-12-28 21:00:00","remainingInventory":6,"signupDeadline":"2026-12-28 18:00:00"}]}
    """#
    /// 2026-12-20 12:00 Beijing: before the session.
    private let now = Date(timeIntervalSince1970: 1_797_739_200)
    private let zh = Locale(identifier: "zh_Hans_CN")

    private func access(_ json: String) throws -> ActivityDetailAccess {
        try JSONDecoder().decode(ActivityDetailAccess.self, from: Data(json.utf8))
    }

    func testGuestActivityShowsServerFieldsAndAsksToSignIn() throws {
        let read = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: false, merchant: false, now: now, locale: zh, paymentOpen: true)
        guard case .loaded(let value) = read else { return XCTFail("Expected loaded, got \(read)") }
        XCTAssertEqual(value.id, "992031")
        XCTAssertEqual(value.name, "外滩夜行")
        XCTAssertEqual(value.coverURL, "https://cdn.example.com/a.jpg")
        XCTAssertEqual(value.place, "外滩观景平台")
        XCTAssertEqual(value.category, "城市探索")
        XCTAssertEqual(value.joined, 12)
        XCTAssertEqual(value.host, "阿城")
        XCTAssertFalse(value.hostIsShop)
        XCTAssertEqual(value.about, "沿江走一圈")
        XCTAssertEqual(value.stage, .open)
        XCTAssertEqual(value.tickets.map(\.price), [68])
        XCTAssertEqual(value.tickets.first?.left, 6)
        XCTAssertNotNil(value.dateText)
        // No reviews behind it: no rating is shown (never a made-up 5.0 or 0.0).
        XCTAssertNil(value.rating)
        XCTAssertEqual(value.action, .signIn)
    }

    /// QA-467: the meeting-point sheet gets the stored address and point; the row keeps the place name.
    func testTheFullAddressAndPointReachTheMeetingPointSheet() throws {
        let json = #"{"id":7,"name":"活动","addressName":"人民广场","address":"中国上海市黄浦区人民广场","latitude":31.2304,"longitude":121.4737}"#
        let read = L11CheckoutLive.activityRead(try access(json), signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let value) = read else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.place, "人民广场")
        XCTAssertEqual(value.address, "中国上海市黄浦区人民广场")
        XCTAssertEqual(value.point?.latitude, 31.2304)
        XCTAssertEqual(value.point?.longitude, 121.4737)
        let bare = L11CheckoutLive.activityRead(try access(#"{"id":7,"name":"活动","addressName":"人民广场"}"#),
                                               signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let bareValue) = bare else { return XCTFail("Expected loaded") }
        XCTAssertNil(bareValue.address)
        XCTAssertNil(bareValue.point)
    }

    func testFieldsTheServerDoesNotSendStayHidden() throws {
        let read = L11CheckoutLive.activityRead(try access(#"{"id":7,"name":"只有名字"}"#), signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let value) = read else { return XCTFail("Expected loaded") }
        XCTAssertNil(value.coverURL); XCTAssertNil(value.place); XCTAssertNil(value.category)
        XCTAssertNil(value.joined); XCTAssertNil(value.host); XCTAssertNil(value.about)
        XCTAssertNil(value.dateText); XCTAssertNil(value.rating)
        XCTAssertTrue(value.tickets.isEmpty)
        // A ticket without a price or stock shows neither.
        let ticketOnly = L11CheckoutLive.activityRead(try access(#"{"id":7,"name":"票","omsTicketList":[{"id":9,"name":"票"}]}"#),
                                                     signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let ticketValue) = ticketOnly else { return XCTFail("Expected loaded") }
        XCTAssertNil(ticketValue.tickets.first?.price)
        XCTAssertNil(ticketValue.tickets.first?.left)
        XCTAssertFalse(ticketValue.tickets.first?.soldOut ?? true)
    }

    func testThemeIDComesOnlyFromAPositiveTopicId() throws {
        let themed = activityJSON.replacingOccurrences(of: #""id":992031,"#, with: #""id":992031,"topicId":38,"#)
        guard case .loaded(let value) = L11CheckoutLive.activityRead(try access(themed), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.topicID, "38")
        guard case .loaded(let plain) = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertNil(plain.topicID)
        let zero = activityJSON.replacingOccurrences(of: #""id":992031,"#, with: #""id":992031,"topicId":0,"#)
        guard case .loaded(let zeroValue) = L11CheckoutLive.activityRead(try access(zero), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertNil(zeroValue.topicID)
    }

    /// u3-allin14: 主理人 opens the first collaborator's page (MP `goUserInfo`); no member id leaves the row a label.
    func testHostRowCarriesTheFirstCollaboratorsMemberID() throws {
        guard case .loaded(let value) = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.hostMemberID, "77")
        let noID = #"{"id":7,"name":"活动","collaboratorsList":[{"id":1,"memberNickname":"阿城"}]}"#
        guard case .loaded(let bare) = L11CheckoutLive.activityRead(try access(noID), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(bare.host, "阿城")
        XCTAssertNil(bare.hostMemberID)
    }

    /// u3-allin14: the review rows of `api/activity/info` reach the page; a blocked author's row stays out.
    func testReviewRowsComeFromTheReadAndBlockedAuthorsStayOut() throws {
        let json = #"{"id":7,"name":"活动","averageRating":4.5,"commentCount":2,"commentList":[{"memberNickname":"甲","createTime":"2026-12-20","rating":5,"contents":"好"},{"memberNickname":"乙","rating":3,"contents":"一般"}]}"#
        guard case .loaded(let value) = L11CheckoutLive.activityRead(try access(json), signedIn: false, merchant: false, now: now, locale: zh,
                                                                    hidesAuthor: { $0 == "乙" })
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.rating, "4.5")
        XCTAssertEqual(value.reviewCount, 2)
        XCTAssertEqual(value.reviews.map(\.author), ["甲"])
        XCTAssertEqual(value.reviews.first?.rating, 5)
        XCTAssertEqual(value.reviews.first?.when, "2026-12-20")
    }

    /// u3-allin14: a cancelled event keeps its reason; a viewer with an order is led to the orders.
    func testCancelledEventCarriesReasonAndTheWayToTheOrder() throws {
        XCTAssertEqual(L11CheckoutLive.activityRead(.cancelled(canViewOwnOrders: true), signedIn: true, merchant: false, now: now, locale: zh),
                       .cancelledWithOrder)
        let json = #"{"id":7,"name":"活动","isSignUp":1,"cancelTime":"2026-12-19 10:00:00","cancelReason":"场地临时封闭"}"#
        guard case .loaded(let mine) = L11CheckoutLive.activityRead(try access(json), signedIn: true, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(mine.stage, .cancelled)
        XCTAssertEqual(mine.cancelReason, "场地临时封闭")
        XCTAssertTrue(mine.hasOwnOrder)
        guard case .loaded(let guest) = L11CheckoutLive.activityRead(try access(json), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertFalse(guest.hasOwnOrder)
        guard case .loaded(let open) = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: true, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertNil(open.cancelReason)
    }

    /// u3-allin14: a ticket's own text and 报名截止 reach the page; missing ones draw nothing.
    func testTicketDescriptionAndDeadline() throws {
        let json = activityJSON.replacingOccurrences(of: #""name":"标准票","#, with: #""name":"标准票","description":"含一杯热饮","#)
        guard case .loaded(let value) = L11CheckoutLive.activityRead(try access(json), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.tickets.first?.detail, "含一杯热饮")
        XCTAssertTrue(value.tickets.first?.deadline?.contains("18:00") ?? false)
        let bare = L11CheckoutLive.activityRead(try access(#"{"id":7,"name":"票","omsTicketList":[{"id":9,"name":"票"}]}"#),
                                               signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let plain) = bare else { return XCTFail("Expected loaded") }
        XCTAssertNil(plain.tickets.first?.detail)
        XCTAssertNil(plain.tickets.first?.deadline)
    }

    /// u3-allin14: 关联玩法模板 from `memberTemplateList`; a row without a positive id stays a label.
    func testLinkedPlayTemplates() throws {
        let json = #"{"id":7,"name":"活动","memberTemplateList":[{"id":12,"title":"寻光","players":"4-6人","duration":60},{"id":0,"title":"无编号"},{"id":3}]}"#
        guard case .loaded(let value) = L11CheckoutLive.activityRead(try access(json), signedIn: false, merchant: false, now: now, locale: zh)
        else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.plays.map(\.title), ["寻光", "无编号"])
        XCTAssertEqual(value.plays.first?.templateID, "12")
        XCTAssertEqual(value.plays.first?.players, "4-6")
        XCTAssertEqual(value.plays.first?.minutes, 60)
        XCTAssertNil(value.plays.last?.templateID)
    }

    func testSignedInViewerGetsTheExistingSignUpFlowAndEndedOrFullAreHonest() throws {
        let open = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: true, merchant: false, now: now, locale: zh, paymentOpen: true)
        guard case .loaded(let value) = open else { return XCTFail("Expected loaded") }
        XCTAssertEqual(value.action, .signUp)
        let merchant = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: true, merchant: true, now: now, locale: zh, paymentOpen: true)
        guard case .loaded(let merchantValue) = merchant else { return XCTFail("Expected loaded") }
        guard case .unavailable = merchantValue.action else { return XCTFail("A merchant cannot sign up") }

        let later = Date(timeIntervalSince1970: 1_799_000_000) // after 2026-12-28
        let ended = L11CheckoutLive.activityRead(try access(activityJSON), signedIn: false, merchant: false, now: later, locale: zh)
        guard case .loaded(let endedValue) = ended else { return XCTFail("Expected loaded") }
        XCTAssertEqual(endedValue.stage, .ended)
        XCTAssertEqual(endedValue.action, .unavailable(L11LiveCopy(zh: "活动已结束", en: "Event ended")))

        let full = activityJSON.replacingOccurrences(of: #""remainingInventory":6"#, with: #""remainingInventory":0"#)
        let fullRead = L11CheckoutLive.activityRead(try access(full), signedIn: false, merchant: false, now: now, locale: zh)
        guard case .loaded(let fullValue) = fullRead else { return XCTFail("Expected loaded") }
        XCTAssertEqual(fullValue.stage, .full)
        XCTAssertEqual(fullValue.action, .unavailable(L11LiveCopy(zh: "已满员", en: "Full")))
    }

    /// QA-489: the host's own event offers 取消活动并退款, or only says whose it is while refunds are closed; never a sign-up.
    func testTheHostNeverSignsUpToTheOwnEvent() throws {
        let hosted = activityJSON.replacingOccurrences(of: #""isSignUp":0"#, with: #""isSignUp":0,"memberId":9004"#)
        XCTAssertNotEqual(hosted, activityJSON)
        func action(_ account: Int?, cancels: Bool, merchant: Bool = false, at date: Date) throws -> L11LiveAction? {
            let read = L11CheckoutLive.activityRead(try access(hosted), signedIn: account != nil, merchant: merchant, now: date, locale: zh,
                                                    paymentOpen: true, accountID: account, hostCancels: cancels)
            guard case .loaded(let value) = read else { return nil }
            return value.action
        }
        XCTAssertEqual(try action(9004, cancels: true, at: now), .hostCancel)
        XCTAssertEqual(try action(9004, cancels: false, at: now), .notice(L11LiveCopy(zh: "你主办的活动", en: "You host this event")))
        XCTAssertEqual(try action(9004, cancels: true, merchant: true, at: now), .notice(L11LiveCopy(zh: "你主办的活动", en: "You host this event")))
        XCTAssertEqual(try action(9005, cancels: true, at: now), .signUp)
        XCTAssertEqual(try action(nil, cancels: false, at: now), .signIn)
        let later = Date(timeIntervalSince1970: 1_799_000_000)
        XCTAssertEqual(try action(9004, cancels: true, at: later), .unavailable(L11LiveCopy(zh: "活动已结束", en: "Event ended")))
    }

    private final class Waitlist: RegistrationWaitlistServing {
        var answers: [Int: String] = [:]
        private(set) var asked: [Int] = []
        func status(_ scope: RegistrationWaitlistScope) async throws -> RegistrationWaitlistStatus {
            asked.append(scope.ticketID)
            guard let answer = answers[scope.ticketID] else { throw URLError(.timedOut) }
            return try JSONDecoder().decode(RegistrationWaitlistStatus.self, from: Data(
                #"{"activityId":\#(scope.activityID),"ticketId":\#(scope.ticketID),"memberId":9004,\#(answer)}"#.utf8))
        }
        func join(_ scope: RegistrationWaitlistScope) async throws -> RegistrationWaitlistStatus { throw URLError(.badURL) }
        func cancel(_ scope: RegistrationWaitlistScope) async throws -> RegistrationWaitlistStatus { throw URLError(.badURL) }
    }
    private let joinable = #""state":"NONE","eligibilityState":"ELIGIBLE","waitlistJoinAllowed":true"#
    private let waiting = #""id":3,"state":"WAITING","eligibilityState":"ELIGIBLE","waitlistJoinAllowed":false"#
    private let offered = #""id":3,"state":"OFFERED","eligibilityState":"ELIGIBLE","waitlistJoinAllowed":false,"offerToken":"t","offerExpiresAt":"2099-01-01 00:00:00""#
    private let noWaitlist = #""state":"NONE","eligibilityState":"NO_SERIES","waitlistJoinAllowed":false"#

    /// The ticket and place the page offers, asked as `activity(id:)` asks it.
    private func waitlist(_ tickets: String, _ service: Waitlist, signedIn: Bool = true, merchant: Bool = false, host: Bool = false,
                          at date: Date? = nil, paymentOpen: Bool = false) async throws -> (ticketID: Int, place: L11LiveWaitlist)? {
        let json = #"{"id":7,"name":"活动","memberId":\#(host ? 9004 : 1),"startDate":"2026-12-28 19:00:00","endDate":"2026-12-28 21:00:00","isSignUp":0,"omsTicketList":[\#(tickets)]}"#
        let date = date ?? now
        guard case .allowed(let detail) = try access(json),
              case .loaded(let value) = L11CheckoutLive.activityRead(.allowed(detail), signedIn: signedIn, merchant: merchant, now: date, locale: zh,
                                                                     paymentOpen: paymentOpen, accountID: signedIn ? 9004 : nil)
        else { XCTFail("Expected loaded"); return nil }
        return await L11CheckoutLive.waitlist(detail, action: value.action, now: date, service: service, paymentOpen: paymentOpen)
    }
    private func ticket(_ id: Int, left: Int = 0, price: Int = 0) -> String {
        #"{"id":\#(id),"name":"票","price":\#(price),"remainingInventory":\#(left),"startTime":"2026-12-28 19:00:00"}"#
    }

    func testAFullEventWithAWaitlistOffersIt() async throws {
        let service = Waitlist()
        for (answer, place) in [(joinable, L11LiveWaitlist.join), (waiting, .waiting), (offered, .offered)] {
            service.answers = [5: answer]
            let found = try await waitlist(ticket(5), service)
            XCTAssertEqual(found?.ticketID, 5)
            XCTAssertEqual(found?.place, place)
        }
        // A place in the queue goes before joining another one.
        service.answers = [5: joinable, 6: waiting]
        let found = try await waitlist(ticket(5) + "," + ticket(6), service)
        XCTAssertEqual(found?.ticketID, 6)
    }

    func testAFullEventWithoutAWaitlistStaysFull() async throws {
        let service = Waitlist()
        service.answers = [5: noWaitlist]
        let none = try await waitlist(ticket(5), service)
        XCTAssertNil(none)
        service.answers = [:]
        let unread = try await waitlist(ticket(5), service)
        XCTAssertNil(unread)
        XCTAssertEqual(service.asked, [5, 5])
    }

    func testAHeldPlaceOpensEvenWhileAnotherTicketHasPlaces() async throws {
        let service = Waitlist()
        service.answers = [5: offered]
        let held = try await waitlist(ticket(5) + "," + ticket(6, left: 3), service)
        XCTAssertEqual(held?.ticketID, 5)
        service.answers = [5: joinable]
        let open = try await waitlist(ticket(5) + "," + ticket(6, left: 3), service)
        XCTAssertNil(open)
    }

    func testGuestMerchantHostEndedAndUnpayableTicketsNeverAskTheWaitlist() async throws {
        let service = Waitlist()
        service.answers = [5: joinable]
        let guest = try await waitlist(ticket(5), service, signedIn: false)
        let merchant = try await waitlist(ticket(5), service, merchant: true)
        let host = try await waitlist(ticket(5), service, host: true)
        let ended = try await waitlist(ticket(5), service, at: Date(timeIntervalSince1970: 1_799_000_000))
        let paid = try await waitlist(ticket(5, price: 68), service)
        XCTAssertNil(guest); XCTAssertNil(merchant); XCTAssertNil(host); XCTAssertNil(ended); XCTAssertNil(paid)
        XCTAssertEqual(service.asked, [])
    }

    /// Payment is closed in the first release: an event with paid tickets only never offers a sign-up that cannot finish.
    func testPaidEventHasNoSignUpWhilePaymentIsClosed() throws {
        let notSold = L11LiveAction.unavailable(L11LiveCopy(zh: "暂不可购票", en: "Tickets unavailable"))
        func action(_ json: String, signedIn: Bool, paymentOpen: Bool) throws -> L11LiveAction? {
            let read = L11CheckoutLive.activityRead(try access(json), signedIn: signedIn, merchant: false, now: now, locale: zh, paymentOpen: paymentOpen)
            guard case .loaded(let value) = read else { return nil }
            return value.action
        }
        XCTAssertEqual(try action(activityJSON, signedIn: false, paymentOpen: false), notSold)
        XCTAssertEqual(try action(activityJSON, signedIn: true, paymentOpen: false), notSold)
        XCTAssertEqual(try action(activityJSON, signedIn: true, paymentOpen: true), .signUp)
        // A free ticket still signs up, and someone who already signed up keeps 已报名.
        let free = activityJSON.replacingOccurrences(of: #""price":68.00"#, with: #""price":0.00"#)
        XCTAssertEqual(try action(free, signedIn: false, paymentOpen: false), .signIn)
        XCTAssertEqual(try action(free, signedIn: true, paymentOpen: false), .signUp)
        let joined = activityJSON.replacingOccurrences(of: #""isSignUp":0"#, with: #""isSignUp":1"#)
        XCTAssertEqual(try action(joined, signedIn: true, paymentOpen: false), .signedUp)
    }

    func testNotFoundGateCancelledAndOfflineStates() throws {
        XCTAssertEqual(L11CheckoutLive.activityFailure(ActivityDetailFailure.notFound), .notFound)
        XCTAssertEqual(L11CheckoutLive.activityFailure(APIError.httpStatus(404)), .notFound)
        XCTAssertEqual(L11CheckoutLive.activityFailure(URLError(.notConnectedToInternet)), .failed)
        XCTAssertEqual(L11CheckoutLive.activityFailure(APIError.businessCode(500)), .failed)
        XCTAssertEqual(L11CheckoutLive.officialFailure(OfficialReadFailure.unavailable), .notFound)
        XCTAssertEqual(L11CheckoutLive.officialFailure(URLError(.timedOut)), .failed)
        let gate = L11CheckoutLive.activityRead(try access(#"{"gate":true,"clubId":3,"message":"加入后查看"}"#),
                                               signedIn: false, merchant: false, now: now, locale: zh)
        XCTAssertEqual(gate, .clubOnly(message: "加入后查看", clubID: "3"))
        XCTAssertEqual(L11CheckoutLive.activityRead(.cancelled(canViewOwnOrders: false), signedIn: false, merchant: false, now: now, locale: zh),
                       .cancelled)
    }

    func testOfficialEventMapping() throws {
        let json = #"""
        {"id":992661,"title":"冬至城市寻灯","subtitle":"三晚点亮全城","coverImg":"https://cdn.example.com/o.jpg","city":"上海",
         "status":2,"activityStart":1798704000000,"activityEnd":1799308800000,"story":"找到三盏灯","participants":41,
         "missions":[{"missionCode":"m1","title":"点亮第一盏","description":"到外滩"},{"missionCode":"m2","title":" "}]}
        """#
        let event = try JSONDecoder().decode(OfficialEvent.self, from: Data(json.utf8))
        let guest = L11CheckoutLive.official(event, signedIn: false, merchant: false, canSignUp: false, locale: zh)
        XCTAssertEqual(guest.id, "992661")
        XCTAssertEqual(guest.title, "冬至城市寻灯")
        XCTAssertEqual(guest.city, "上海")
        XCTAssertEqual(guest.stage, .open)
        XCTAssertEqual(guest.participants, 41)
        XCTAssertEqual(guest.missions.map(\.title), ["点亮第一盏"])
        XCTAssertNotNil(guest.dateText)
        XCTAssertEqual(guest.action, .signIn)
        XCTAssertFalse(guest.signedUp)
        let signedIn = L11CheckoutLive.official(event, signedIn: true, merchant: false, canSignUp: true, locale: zh)
        XCTAssertEqual(signedIn.action, .signUp)
        let ended = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":3,"title":"旧活动","status":5}"#.utf8))
        let endedValue = L11CheckoutLive.official(ended, signedIn: false, merchant: false, canSignUp: false, locale: zh)
        XCTAssertEqual(endedValue.stage, .ended)
        XCTAssertNil(endedValue.story); XCTAssertNil(endedValue.participants); XCTAssertNil(endedValue.dateText)
    }

    // MARK: Official sign-up

    private let signupPath = "api/official/signup-command"

    /// Answers the signup command. `state` nil loses the reply (no connection).
    private final class SignupWire: HTTPTransport {
        var state: String? = "APPLIED"
        var message: String?
        var errorCode: String?
        private(set) var paths: [String] = []
        private(set) var requestIDs: [String] = []

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let body = (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
            let id = body["requestId"] as? String ?? ""
            paths.append(String((request.url?.path ?? "").drop(while: { $0 == "/" })))
            requestIDs.append(id)
            guard let state else { throw URLError(.networkConnectionLost) }
            var receipt: [String: Any] = ["requestId": id, "state": state]
            if let message { receipt["message"] = message }
            if let errorCode { receipt["errorCode"] = errorCode }
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": receipt] as [String: Any]), 200)
        }
    }

    /// One official-event page: an account that can change, the event the server would send, and the page's re-read.
    @MainActor private final class SignupPage {
        let wire = SignupWire()
        let store = OfficialSignupCommandDefaultsStore(defaults: UserDefaults(suiteName: "l11-official-signup-\(UUID().uuidString)")!)
        var account: Int?
        var merchant = false
        var hasService = true
        var event: OfficialEvent
        var readable = true
        var reads = 0
        var asked = 0
        /// Runs inside the next re-read, while the page waits for it.
        var duringRead: (() -> Void)?

        init(account: Int?, event: OfficialEvent) {
            self.account = account
            self.event = event
        }

        func open() -> L11OfficialSignup {
            let page = self
            let model = L11OfficialSignup(eventID: event.id, source: L11OfficialSignup.Source(
                accountID: { page.account },
                isMerchant: { page.merchant },
                service: {
                    guard page.hasService, let account = page.account else { return nil }
                    return PlayerGapService(baseURL: URL(string: "https://example.test")!, accountID: account,
                                            token: { "synthetic-token" }, transport: page.wire)
                },
                store: store,
                askNotifications: { page.asked += 1 }))
            model.update(event, account: account)
            return model
        }

        func refresh(_ model: L11OfficialSignup) -> L11OfficialSignup.Refresh {
            let page = self
            return {
                page.reads += 1
                page.duringRead?()
                guard page.readable else { return false }
                model.update(page.event, account: page.account)
                return true
            }
        }
    }

    private func officialEvent(_ fields: String = "") throws -> OfficialEvent {
        try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":71,"title":"寻灯","status":2\#(fields)}"#.utf8))
    }

    /// ui-3 all-in 14 official: 榜单 · 奖励 · 全城点亮 come only from the decoded answer; nothing configured draws nothing.
    func testOfficialStandingsComeFromTheDecodedAnswer() throws {
        let json = #"{"id":72,"title":"寻灯","status":2,"rewardJson":"{\"settleBadge\":true,\"settleXp\":\"80\",\"collectiveCouponId\":9}","collective":{"enabled":true,"current":128,"threshold":400,"pct":32},"leaderboard":{"enabled":true,"myRank":2,"final":false,"rows":[{"rank":1,"name":"北岛","done":4,"total":4},{"rank":2,"name":"","done":3,"total":4}]}}"#
        let event = try JSONDecoder().decode(OfficialEvent.self, from: Data(json.utf8))
        let value = L11OfficialOpsLive.standings(event)
        XCTAssertEqual(value.board?.rows.map(\.rank), [1, 2])
        XCTAssertEqual(value.board?.rows.first?.name, "北岛")
        XCTAssertNil(value.board?.rows.last?.name)
        XCTAssertEqual(value.board?.myRank, 2)
        XCTAssertEqual(value.board.flatMap(L11OfficialStandingsCopy.chip)?.zh, "暂列第 2 名")
        XCTAssertEqual(value.rewards, [.badge, .experience("80"), .collective(goalOn: true)])
        XCTAssertEqual(value.collective, L11OfficialStandings.Collective(percent: 32, current: 128, threshold: 400, hasReward: true))

        let plain = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":73,"title":"旧活动","status":2,"leaderboard":{"enabled":false}}"#.utf8))
        XCTAssertTrue(L11OfficialOpsLive.standings(plain).isEmpty)
    }

    func testOpenEventSignsUpOnceAndEndsSignedUp() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let model = page.open()
        XCTAssertEqual(model.step, .ready)
        page.event = try officialEvent(#","signed":true"#)
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths, [signupPath])
        XCTAssertEqual(page.reads, 1)
        XCTAssertEqual(page.asked, 1)
        XCTAssertEqual(model.step, .signedUp)
        XCTAssertFalse(model.showsRecovery)
        let shown = L11CheckoutLive.official(page.event, signedIn: true, merchant: false, canSignUp: true, locale: zh)
        XCTAssertTrue(shown.signedUp)
        XCTAssertEqual(shown.action, .unavailable(L11LiveCopy(zh: "已报名", en: "Signed up")))
        // Signed up already: nothing more to send.
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths.count, 1)
    }

    func testSignedUpStaysWhenTheEventCannotBeReadAgain() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let model = page.open()
        page.readable = false
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(model.step, .signedUp)
        XCTAssertEqual(page.wire.paths.count, 1)
    }

    func testDoubleTapSendsOneRequest() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let model = page.open()
        let refresh = page.refresh(model)
        async let first: Void = model.signUp(refresh: refresh)
        async let second: Void = model.signUp(refresh: refresh)
        _ = await (first, second)
        XCTAssertEqual(page.wire.paths, [signupPath])
    }

    func testKeptRequestShowsRecoveryAndIsNeverReplaced() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let kept = OfficialSignupCommand.newRequestID()
        XCTAssertTrue(page.store.save(try XCTUnwrap(OfficialSignupCommand(eventID: 71, requestID: kept)),
                                      key: "cy-team-event-command-v1:7:SIGNUP:71"))
        let model = page.open()
        XCTAssertEqual(model.step, .recovery)
        XCTAssertTrue(model.showsRecovery)
        await model.signUp(refresh: page.refresh(model))
        XCTAssertTrue(page.wire.paths.isEmpty)
        XCTAssertEqual(model.step, .recovery)
        // Asking about it, with no connection, keeps the same request.
        page.wire.state = nil
        await model.recover(.query, refresh: page.refresh(model))
        XCTAssertEqual(model.step, .recovery)
        // Stopping it ends in a result to confirm, and then a new sign-up may start.
        page.wire.state = "CANCELLED"
        await model.recover(.cancel, refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths, [signupPath + "/query", signupPath + "/cancel"])
        XCTAssertEqual(page.wire.requestIDs, [kept, kept])
        XCTAssertEqual(model.step, .result)
        model.confirmResult()
        XCTAssertEqual(model.step, .ready)
    }

    func testLostReplyIsKeptAndResentUnchanged() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let model = page.open()
        page.wire.state = nil
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(model.step, .recovery)
        XCTAssertEqual(page.asked, 0)
        page.wire.state = "APPLIED"
        page.event = try officialEvent(#","signed":true"#)
        await model.recover(.retry, refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths, [signupPath, signupPath])
        XCTAssertEqual(Set(page.wire.requestIDs).count, 1)
        XCTAssertEqual(model.step, .signedUp)
    }

    func testGuestContinuesOnceAfterSignIn() async throws {
        let page = SignupPage(account: nil, event: try officialEvent())
        let model = page.open()
        XCTAssertEqual(model.step, .signIn)
        await model.signUp(refresh: page.refresh(model))
        XCTAssertTrue(model.asksSignIn)
        XCTAssertTrue(page.wire.paths.isEmpty)
        page.account = 7
        await model.signInClosed(refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths, [signupPath])
        await model.signInClosed(refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths.count, 1)
    }

    func testClosedSignInOrLeavingThePageSendsNothingLater() async throws {
        let closed = SignupPage(account: nil, event: try officialEvent())
        let closedModel = closed.open()
        await closedModel.signUp(refresh: closed.refresh(closedModel))
        await closedModel.signInClosed(refresh: closed.refresh(closedModel))
        closed.account = 7
        await closedModel.signInClosed(refresh: closed.refresh(closedModel))
        XCTAssertTrue(closed.wire.paths.isEmpty)

        let left = SignupPage(account: nil, event: try officialEvent())
        let leftModel = left.open()
        await leftModel.signUp(refresh: left.refresh(leftModel))
        leftModel.leave()
        left.account = 7
        await leftModel.signInClosed(refresh: left.refresh(leftModel))
        XCTAssertTrue(left.wire.paths.isEmpty)

        // Left while the event is being read again for the new account.
        let midway = SignupPage(account: nil, event: try officialEvent())
        let midwayModel = midway.open()
        await midwayModel.signUp(refresh: midway.refresh(midwayModel))
        midway.account = 7
        midway.duringRead = { midwayModel.leave() }
        await midwayModel.signInClosed(refresh: midway.refresh(midwayModel))
        XCTAssertEqual(midway.reads, 1)
        XCTAssertTrue(midway.wire.paths.isEmpty)
        XCTAssertFalse(midwayModel.working)
    }

    /// What a guest read says nothing about this account: the event is read again first.
    func testSignInOfAPlayerWhoCannotSignUpSendsNothing() async throws {
        for fields in [#","signed":true"#, #","contractVersion":2,"participation":{"state":"REVOKED"}"#, #","paused":true"#] {
            let page = SignupPage(account: nil, event: try officialEvent())
            let model = page.open()
            await model.signUp(refresh: page.refresh(model))
            page.account = 7
            page.event = try officialEvent(fields)
            await model.signInClosed(refresh: page.refresh(model))
            XCTAssertEqual(page.reads, 1, fields)
            XCTAssertTrue(page.wire.paths.isEmpty, fields)
        }
        let offline = SignupPage(account: nil, event: try officialEvent())
        let model = offline.open()
        await model.signUp(refresh: offline.refresh(model))
        offline.account = 7
        offline.readable = false
        await model.signInClosed(refresh: offline.refresh(model))
        XCTAssertTrue(offline.wire.paths.isEmpty)
        XCTAssertEqual(model.note, .reread)
        XCTAssertEqual(model.step, .ready)
    }

    func testSafetyNoticeMustBeAgreedFirst() async throws {
        let page = SignupPage(account: 7, event: try officialEvent(#","safetyNotice":{"title":"夜行安全须知"}"#))
        let model = page.open()
        XCTAssertEqual(model.safetyTitle, "夜行安全须知")
        XCTAssertFalse(model.agreed)
        await model.signUp(refresh: page.refresh(model))
        XCTAssertTrue(page.wire.paths.isEmpty)
        XCTAssertEqual(model.note, .safety)
        XCTAssertEqual(model.step, .ready)
        model.agreed = true
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(page.wire.paths, [signupPath])
        // The next visit asks again.
        model.leave()
        XCTAssertFalse(model.agreed)
    }

    func testClosedEventsAndMerchantsSendNothing() async throws {
        let cases: [(String, L11LiveCopy)] = [
            (#","paused":true"#, L11LiveCopy(zh: "活动已暂停", en: "Event paused")),
            (#","status":5"#, L11LiveCopy(zh: "活动已结束", en: "Event ended")),
            (#","status":1"#, L11LiveCopy(zh: "报名即将开放", en: "Opens soon"))
        ]
        for (fields, copy) in cases {
            // The last value of a repeated JSON key is not defined, so the status is replaced instead.
            let json = #"{"id":71,"title":"寻灯""# + (fields.contains("status") ? "" : #","status":2"#) + fields + "}"
            let event = try JSONDecoder().decode(OfficialEvent.self, from: Data(json.utf8))
            for signedIn in [false, true] {
                XCTAssertEqual(L11CheckoutLive.officialAction(event, signedIn: signedIn, merchant: false, canSignUp: true),
                               .unavailable(copy), fields)
            }
            let page = SignupPage(account: 7, event: event)
            let model = page.open()
            await model.signUp(refresh: page.refresh(model))
            XCTAssertTrue(page.wire.paths.isEmpty, fields)
        }
        // The merchant mark does not stop a player.
        let marked = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":71,"title":"寻灯","status":2,"recruitmentBlocked":true}"#.utf8))
        XCTAssertEqual(L11CheckoutLive.officialAction(marked, signedIn: true, merchant: false, canSignUp: true), .signUp)
        XCTAssertEqual(L11CheckoutLive.officialAction(marked, signedIn: false, merchant: false, canSignUp: true), .signIn)
        let merchant = SignupPage(account: 7, event: try officialEvent())
        merchant.merchant = true
        let model = merchant.open()
        await model.signUp(refresh: merchant.refresh(model))
        XCTAssertTrue(merchant.wire.paths.isEmpty)
        XCTAssertEqual(L11CheckoutLive.officialAction(merchant.event, signedIn: true, merchant: true, canSignUp: false),
                       .unavailable(L11LiveCopy(zh: "商家账号不可报名", en: "Unavailable for merchant accounts")))
    }

    func testAccountWithoutTheServiceGetsASentenceAndNoButton() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        page.hasService = false
        let model = page.open()
        XCTAssertFalse(model.hasService)
        guard case .notice = L11CheckoutLive.officialAction(page.event, signedIn: true, merchant: false, canSignUp: model.hasService) else {
            return XCTFail("Expected a sentence instead of a button")
        }
        await model.signUp(refresh: page.refresh(model))
        XCTAssertTrue(page.wire.paths.isEmpty)
    }

    func testRefusalShowsTheServerSentence() async throws {
        let page = SignupPage(account: 7, event: try officialEvent())
        let model = page.open()
        page.wire.state = "REJECTED"
        page.wire.message = "报名人数已满"
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(model.step, .result)
        XCTAssertEqual(model.flow?.phase, .settled(.rejected, message: "报名人数已满"))
        XCTAssertEqual(model.flow?.safetyBlocked, false)
        XCTAssertEqual(page.asked, 0)
        model.confirmResult()
        XCTAssertEqual(model.step, .ready)

        page.wire.errorCode = "ORIENT_SAFETY_BLOCKED"
        await model.signUp(refresh: page.refresh(model))
        XCTAssertEqual(model.step, .result)
        XCTAssertEqual(model.flow?.safetyBlocked, true)
        XCTAssertEqual(page.wire.paths, [signupPath, signupPath])
    }

    func testProviderIsRegisteredForEveryLiveSession() {
        let source = (try? String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/AppUnitTests/QA201LiveEventDetailTests.swift", with: "App/CheinDataLiveRegistry.swift"), encoding: .utf8)) ?? ""
        if !source.isEmpty { XCTAssertTrue(source.contains("L11CheckoutLiveRegistration.register(session)")) }
        XCTAssertEqual(L11LiveDetailRoute.pageIDs, ["activity-detail", "official-detail"])
    }

    // MARK: An event without a zone of its own (batch 26)

    private let newYork = TimeZone(identifier: "America/New_York")!
    private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

    /// Phone in New York: the event's start (China text 2026-12-21 08:30) reads 19:30 on the 20th, as in the club
    /// calendar and on the place card; a session (ticket) start too.
    func testEventTimeOnAPhoneInNewYorkIsThePhonesTime() {
        let start = L11CheckoutLive.dateRange("2026-12-21 08:30:00", nil, .event, locale: zh, phone: newYork, market: "US") ?? ""
        XCTAssertTrue(start.contains("20日") && start.contains("19:30"), start)
        let range = L11CheckoutLive.dateRange("2026-12-21 08:30:00", "2026-12-21 10:30:00", .event, locale: zh, phone: newYork, market: "US") ?? ""
        XCTAssertTrue(range.contains("19:30") && range.contains("21:30"), range)
        let official = L11CheckoutLive.officialDates(.milliseconds(1_797_813_000_000), nil, .event, locale: zh, phone: newYork, market: "US") ?? ""
        XCTAssertTrue(official.contains("20日"), official)
    }

    /// Phone in Shanghai: as before.
    func testEventTimeOnAPhoneInShanghaiIsUnchanged() {
        let start = L11CheckoutLive.dateRange("2026-12-21 08:30:00", nil, .event, locale: zh, phone: shanghai) ?? ""
        XCTAssertTrue(start.contains("21日") && start.contains("08:30"), start)
        let official = L11CheckoutLive.officialDates(.milliseconds(1_797_813_000_000), nil, .event, locale: zh, phone: shanghai) ?? ""
        XCTAssertTrue(official.contains("21日"), official)
    }

    /// A sale window and a day without a time of day keep the China day on a phone in New York.
    func testChinaDatesKeepTheChinaDayOnAPhoneInNewYork() {
        let sale = L11CheckoutLive.dateRange("2026-12-21 08:30:00", nil, .china, locale: zh, phone: newYork) ?? ""
        XCTAssertTrue(sale.contains("21日") && sale.contains("08:30"), sale)
        let day = L11CheckoutLive.dateRange("2026-12-21", nil, .event, locale: zh, phone: newYork, market: "US") ?? ""
        XCTAssertTrue(day.contains("21日"), day)
        XCTAssertTrue(L11CheckoutLive.isDay("2026-12-21") && L11CheckoutLive.isDay("2026/12/21"))
        XCTAssertFalse(L11CheckoutLive.isDay("2026-12-21 08:30:00") || L11CheckoutLive.isDay("1797813000"))
        let officialDay = L11CheckoutLive.officialDates(.text("2026-12-21"), nil, .event, locale: zh, phone: newYork, market: "US") ?? ""
        XCTAssertTrue(officialDay.contains("21日"), officialDay)
    }

    // MARK: The HTML date form (ui-3 standard 12-23)

    /// a-common.js:50 `12月12日 周六 19:30 – 22:00`: the day once on one day, both days when they differ; English as
    /// zzz-r2-1219f.js:37 (`Sat, Dec 12, 19:30`).
    func testEventDateFollowsTheHTMLForm() {
        let en = Locale(identifier: "en_US")
        let sameDay = L11CheckoutLive.dateRange("2026-12-12 19:30:00", "2026-12-12 22:00:00", .event, locale: zh, phone: shanghai)
        XCTAssertEqual(sameDay, "12月12日 周六 19:30 – 22:00")
        let twoDays = L11CheckoutLive.dateRange("2026-12-12 19:30:00", "2026-12-13 01:00:00", .event, locale: zh, phone: shanghai)
        XCTAssertEqual(twoDays, "12月12日 周六 19:30 – 12月13日 周日 01:00")
        let english = L11CheckoutLive.dateRange("2026-12-12 19:30:00", "2026-12-12 22:00:00", .event, locale: en, phone: shanghai)
        XCTAssertEqual(english, "Sat, Dec 12, 19:30 – 22:00")
        let dayOnly = L11CheckoutLive.dateRange("2026-12-12", nil, .event, locale: zh, phone: newYork, market: "US")
        XCTAssertEqual(dayOnly, "12月12日 周六")
    }

    /// u3-allin 1226: the sign-up sheet shows a refusal's sentence only as a short Chinese one; the English page only
    /// a sentence the app translates, else its own line.
    func testSignUpSheetServerLineFollowsTheSentenceRule() {
        let zhCopy = CoreLoopCopy(locale: Locale(identifier: "zh-Hans"))
        let enCopy = CoreLoopCopy(locale: Locale(identifier: "en"))
        XCTAssertEqual(RegistrationSheetView.serverLine("名额已满", zhCopy), "名额已满")
        XCTAssertNil(RegistrationSheetView.serverLine("名额已满", enCopy))
        XCTAssertEqual(RegistrationSheetView.serverLine("场次已开始，不可取消报名", enCopy),
                       "The session has started; registration can no longer be canceled")
        XCTAssertNil(RegistrationSheetView.serverLine("java.lang.NullPointerException", zhCopy))
        XCTAssertNil(RegistrationSheetView.serverLine("系统 Error 500", zhCopy))
        XCTAssertNil(RegistrationSheetView.serverLine(String(repeating: "满", count: 81), zhCopy))
        XCTAssertNil(RegistrationSheetView.serverLine("  ", zhCopy))
    }

    /// u3 allin2 signupsheet: the kept waitlist refusal, as is on the Chinese page, our own line on English.
    func testWaitlistRefusalLineIsChineseOnlyAndEnglishHasItsOwn() {
        let zhCopy = CoreLoopCopy(locale: Locale(identifier: "zh-Hans"))
        let enCopy = CoreLoopCopy(locale: Locale(identifier: "en"))
        XCTAssertEqual(RegistrationSheetView.waitlistRefusalLine("当前仍有名额，请直接报名", zhCopy), "当前仍有名额，请直接报名")
        XCTAssertEqual(RegistrationSheetView.waitlistRefusalLine("当前仍有名额，请直接报名", enCopy),
                       "The waitlist didn’t accept this. Try again later.")
        XCTAssertNil(RegistrationSheetView.waitlistRefusalLine(nil, zhCopy))
        XCTAssertNil(RegistrationSheetView.waitlistRefusalLine(nil, enCopy))
    }

    /// u3 allin2 signupsheet: a paused official event has our own English line and the MP fallback in Chinese;
    /// a blocked recruitment shows only a short Chinese reason, only on the Chinese page.
    func testOfficialStatusNoteFollowsTheSentenceRule() throws {
        let en = Locale(identifier: "en")
        func event(_ fields: String) throws -> OfficialEvent {
            try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":71,"title":"寻灯","status":2\#(fields)}"#.utf8))
        }
        let paused = try event(#","paused":true,"pausedReason":"场地临时检修""#)
        XCTAssertEqual(L11CheckoutLive.official(paused, signedIn: true, merchant: false, canSignUp: true, locale: zh).notice, "场地临时检修")
        XCTAssertEqual(L11CheckoutLive.official(paused, signedIn: true, merchant: false, canSignUp: true, locale: en).notice,
                       "This event is paused for now.")
        let pausedBare = try event(#","paused":true"#)
        XCTAssertEqual(L11CheckoutLive.official(pausedBare, signedIn: true, merchant: false, canSignUp: true, locale: zh).notice,
                       "活动暂时暂停，等待运营处理后恢复")
        let blocked = try event(#","recruitmentBlocked":true,"recruitmentBlockedReason":"关键承接方缺失，待补位""#)
        XCTAssertEqual(L11CheckoutLive.official(blocked, signedIn: true, merchant: false, canSignUp: true, locale: zh).notice,
                       "关键承接方缺失，待补位")
        XCTAssertNil(L11CheckoutLive.official(blocked, signedIn: true, merchant: false, canSignUp: true, locale: en).notice)
        let blockedRaw = try event(#","recruitmentBlocked":true,"recruitmentBlockedReason":"NullPointerException""#)
        XCTAssertNil(L11CheckoutLive.official(blockedRaw, signedIn: true, merchant: false, canSignUp: true, locale: zh).notice)
    }

    /// u3-allin 1226: a gate without a club id keeps none, so the page offers 看看其他活动 instead of 查看俱乐部.
    func testGateWithoutClubIDOpensNoClub() throws {
        let gate = L11CheckoutLive.activityRead(try access(#"{"gate":true,"message":"加入后查看"}"#),
                                               signedIn: false, merchant: false, now: now, locale: zh)
        XCTAssertEqual(gate, .clubOnly(message: "加入后查看", clubID: nil))
    }
    // MARK: ui-3 all-in 5 officialplayer

    private func v2Event(_ fields: String) throws -> OfficialEvent {
        try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":81,"title":"城市寻灯","contractVersion":2\#(fields)}"#.utf8))
    }

    /// A task tap follows MP onMissionTap: arrival → roam with its code, a bound theme → that theme, an unknown type is
    /// unsupported, a verified task and every task of an old event do nothing.
    func testOfficialTasksCarryWhatTheirTapOpens() throws {
        let event = try v2Event(#"""
,"status":3,"signed":true,"missions":[
          {"missionCode":"m1","title":"到达集合点","missionType":"EVENT_POINT_ARRIVAL","canVerifyArrival":true},
          {"missionCode":"m2","title":"完成主题","missionType":"THEME_VERIFIED_FINISH","binding":{"bindingType":"THEME","sourceRefId":"5021"}},
          {"missionCode":"m3","title":"完成另一主题","missionType":"THEME_VERIFIED_FINISH"},
          {"missionCode":"m4","title":"覆盖区域","missionType":"ROAM_SESSION_AREA"},
          {"missionCode":"m5","title":"已到达","missionType":"EVENT_POINT_ARRIVAL","complete":true}]
"""#)
        let live = L11CheckoutLive.official(event, signedIn: true, merchant: false, canSignUp: true, locale: zh)
        XCTAssertEqual(live.missions.map(\.kind), [.arrival(code: "m1"), .theme(topicID: "5021"), .automatic, .unsupported, .plain])
        XCTAssertEqual(live.next, .roam(light: false))
        XCTAssertTrue(live.hasAttendance)
        // A guest gets no next step; the dock keeps its own sign-in button.
        XCTAssertNil(L11CheckoutLive.official(event, signedIn: false, merchant: false, canSignUp: true, locale: zh).next)

        let theme = try v2Event(#"""
,"status":3,"signed":true,"missions":[
          {"missionCode":"t1","title":"完成主题","missionType":"THEME_VERIFIED_FINISH","binding":{"bindingType":"THEME","sourceRefId":77}}]
"""#)
        XCTAssertEqual(L11CheckoutLive.official(theme, signedIn: true, merchant: false, canSignUp: true, locale: zh).next, .theme(topicID: "77"))

        let old = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":9,"title":"旧活动","status":3,"signed":true,"missions":[{"missionCode":"a","title":"任务"}]}"#.utf8))
        let oldLive = L11CheckoutLive.official(old, signedIn: true, merchant: false, canSignUp: true, locale: zh)
        // The server refuses every 完成任务 of an old event, so no button is offered.
        XCTAssertNil(oldLive.next)
        XCTAssertFalse(oldLive.hasAttendance)
        XCTAssertTrue(oldLive.missions.allSatisfy { $0.kind == .plain })
        let oldRoam = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":9,"title":"旧活动","status":3,"signed":true,"roamEnabled":true}"#.utf8))
        XCTAssertEqual(L11CheckoutLive.official(oldRoam, signedIn: true, merchant: false, canSignUp: true, locale: zh).next, .roam(light: true))
        let paused = try v2Event(#","status":3,"signed":true,"paused":true"#)
        XCTAssertNil(L11CheckoutLive.official(paused, signedIn: true, merchant: false, canSignUp: true, locale: zh).next)
    }

    /// 集合与联系 / 到场签到 from the attendance read; a command without a receipt is not confirmed.
    func testAttendanceMapsMeetingCallAndCheckIn() {
        let open = OfficialAttendanceSnapshot(raw: [
            "activeParticipation": true, "serverNow": 1_797_760_000_000.0,
            "config": ["meetingName": "外滩源", "meetingAddress": "中山东一路33号", "latitude": 31.24, "longitude": 121.49,
                       "meetingAt": 1_797_766_800_000.0, "checkinOpenAt": 1_797_750_000_000.0, "checkinCloseAt": 1_797_780_000_000.0],
            "mine": ["bib": 12, "credential": String(repeating: "a", count: 64), "qrImage": "https://cdn.example.com/qr.png"]])
        let value = L11CheckoutLive.attendance(open, contact: OfficialPlayContact(name: "城瘾主办", phone: "021-6000 1234"), now: Date())
        XCTAssertEqual(value.meetName, "外滩源")
        XCTAssertEqual(value.address, "中山东一路33号")
        XCTAssertNotNil(value.point)
        XCTAssertEqual(value.hostName, "城瘾主办")
        XCTAssertEqual(value.dial?.absoluteString, "tel:02160001234")
        XCTAssertEqual(value.checkIn, .open)
        XCTAssertEqual(value.bib, "12")
        XCTAssertTrue(value.hasCode)
        XCTAssertEqual(value.codePicture, "https://cdn.example.com/qr.png")

        let noPhone = L11CheckoutLive.attendance(OfficialAttendanceSnapshot(meetingName: "外滩源"), contact: nil, now: Date())
        XCTAssertNil(noPhone.dial)
        XCTAssertNil(noPhone.checkIn)
        XCTAssertFalse(noPhone.hasCode)

        XCTAssertEqual(L11CheckoutLive.attendanceResult(nil), .unconfirmed)
        XCTAssertEqual(L11CheckoutLive.attendanceResult(OfficialOrganizerReceipt(requestId: "r1", state: .applied, message: "")), .done)
        XCTAssertEqual(L11CheckoutLive.attendanceResult(OfficialOrganizerReceipt(requestId: "r2", state: .rejected, message: "签到已截止")),
                       .refused("签到已截止"))
    }
}

// ui-3 allin5 officialhost: 官方活动邀约 and 我发布的 over the server (`L11OfficialOpsLive`, `ReviewedOrientOfficialRoute`).
@MainActor
final class OfficialHostLivePagesTests: XCTestCase {
    private let base = URL(string: "https://api.example.test/")!
    private let token = "unit-test-token"

    private func get(_ path: String, query: String? = nil) -> URLRequest {
        var parts = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        parts.query = query
        var request = URLRequest(url: parts.url!)
        request.httpMethod = "GET"
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func testReleaseAdmitsTheSignedInInboxReadOnly() {
        XCTAssertEqual(ReviewedOrientOfficialRoute.kind(get("api/official/v2/party-inbox"), baseURL: base, token: token), .read)
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/v2/party-inbox", query: "status=1"), baseURL: base, token: token))
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/v2/party-inbox"), baseURL: base, token: nil))
    }

    func testReleaseAdmitsOneNoticesStatsOnly() {
        XCTAssertEqual(ReviewedOrientOfficialRoute.kind(get("api/official/broadcast/42/stats"), baseURL: base, token: token), .read)
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/broadcast/0/stats"), baseURL: base, token: token))
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/broadcast/abc/stats"), baseURL: base, token: token))
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/broadcast/42/stats", query: "x=1"), baseURL: base, token: token))
        XCTAssertNil(ReviewedOrientOfficialRoute.kind(get("api/official/broadcast/42/recover"), baseURL: base, token: token))
    }

    func testReplyOutcomes() {
        // Refused by the server: its sentence reaches the card.
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(OfficialActionFailure.rejected(500, "邀约已失效"), state: .rejected, signedIn: true),
                       .refused("邀约已失效"))
        // Sent, no answer that proves anything: not confirmed, never failed.
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(OfficialActionFailure.unknown, state: .unknown, signedIn: true), .unconfirmed)
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(URLError(.timedOut), state: .unknown, signedIn: true), .unconfirmed)
        // An earlier reply of this party still open: a second request is never sent.
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(OfficialActionFailure.locked, state: .idle, signedIn: true), .unconfirmed)
        // The read before the send failed: nothing went out, 重试 is safe.
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(URLError(.notConnectedToInternet), state: .checking, signedIn: true), .notSent)
        // Not allowed in this build: refused with our own line, no retry loop.
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(OfficialActionFailure.disabled, state: .reviewing, signedIn: true), .refused(nil))
        XCTAssertEqual(L11OfficialOpsLive.replyFailure(OfficialActionFailure.unknown, state: .unknown, signedIn: false), .signedOut)
    }

    func testInviteRowsFollowTheMiniProgram() throws {
        let json = """
        [{"partyId": 7, "partyType": "CLUB", "role": "FULFILLMENT_CLUB", "status": "INVITED", "targetType": "NODE",
          "eventTitle": "外滩夜行", "capacity": 2, "controlState": "PAUSED"},
         {"partyId": 8, "partyType": "OFFICIAL", "role": "ORGANIZER", "status": "ACTIVE"},
         {"partyId": 9, "partyType": "MERCHANT", "role": "SOMETHING", "status": "ODD", "targetType": "ZONE"}]
        """
        let rows = try JSONDecoder().decode([OfficialPartyInvite].self, from: Data(json.utf8)).map(L11OfficialOpsLive.invite)
        XCTAssertEqual(rows[0].role, .fulfillmentClub)
        XCTAssertEqual(rows[0].scope, .node)
        XCTAssertEqual(rows[0].actions, [.decline, .accept])
        XCTAssertEqual(rows[0].capacity, 2)
        XCTAssertTrue(rows[0].paused)
        XCTAssertNil(rows[0].city)
        XCTAssertEqual(rows[0].window.zh, "未限定服务时段")
        // An accepted organizer hands over first: no withdraw.
        XCTAssertEqual(rows[1].actions, [])
        XCTAssertTrue(rows[1].transferNotice)
        XCTAssertEqual(rows[1].scope, .event)
        // Unknown values stay unknown and offer nothing.
        XCTAssertEqual(rows[2].role, .unknown)
        XCTAssertEqual(rows[2].status, .unknown)
        XCTAssertEqual(rows[2].scope, .other)
        XCTAssertEqual(rows[2].actions, [])
    }

    func testPublishedRowsFollowTheMiniProgram() throws {
        let json = """
        {"events": [{"id": 3, "title": " ", "city": "上海", "category": "城市探索", "status": 2}, {"id": 0, "title": "x"}],
         "broadcasts": [{"id": 5, "title": "集合提醒", "copyMode": 1, "audience": "player,merchant", "status": 2, "reachedCount": 12},
                        {"id": 6, "title": "", "status": 7}]}
        """
        let value = L11OfficialOpsLive.published(try JSONDecoder().decode(OfficialPublished.self, from: Data(json.utf8)))
        XCTAssertEqual(value.events.map(\.id), [3])
        XCTAssertEqual(value.events[0].title, "未命名官方活动")
        XCTAssertEqual(value.events[0].meta.zh, "上海 · 城市探索")
        XCTAssertEqual(value.events[0].status, L11LiveCopy(zh: "报名中", en: "Registration open"))
        XCTAssertEqual(value.notices[0].line.zh, "一起发 · 发给 玩家 / 商家 · —")
        XCTAssertEqual(value.notices[0].reach.zh, "站内触达 12 人")
        XCTAssertTrue(value.notices[0].sent)
        XCTAssertEqual(value.notices[1].title, "未命名官方通知")
        XCTAssertEqual(value.notices[1].status.zh, "状态待确认")
        XCTAssertEqual(value.notices[1].reach.zh, "站内触达 0 人")
    }
}

// MARK: - allin7 organizer: 主办控制台 over the old console's model

@MainActor private final class OrganizerFakeAccess: OfficialOrganizerAccess {
    var accountID: Int? = 7
    var enabled = true
    var check: OfficialOrganizerCheckResult = .allowed(OfficialOrganizerCheck(known: true, blockers: [], risks: [], risksKnown: true))
    var state: OfficialOrganizerEventState? = OfficialOrganizerEventState(status: 0, control: .normal, title: "Synthetic event")
    /// The receipt state of each next command; nil is no proving answer.
    var answers: [OfficialOrganizerReceipt.State?] = []
    var sent: [(requestID: String, mode: OfficialOrganizerCommandMode, fields: [String: String])] = []
    /// Thrown before anything is sent, as `OfficialOrganizerHTTPAccess.command` does; nil sends.
    var notSent: OfficialOrganizerFailure?

    func publishCheck(eventID: Int) async throws -> OfficialOrganizerCheckResult { check }
    func eventState(eventID: Int) async throws -> OfficialOrganizerEventState? { state }
    func command(_ command: OfficialOrganizerCommand, mode: OfficialOrganizerCommandMode) async throws -> OfficialOrganizerReceipt? {
        if let notSent { throw notSent }
        sent.append((command.requestId, mode, command.fields))
        let next: OfficialOrganizerReceipt.State? = answers.isEmpty ? nil : answers.removeFirst()
        guard let next else { return nil }
        if next == .applied, command.action == .schedule { state = OfficialOrganizerEventState(status: 1, control: .normal, title: "Synthetic event") }
        return OfficialOrganizerReceipt(requestId: command.requestId, state: next, message: next == .rejected ? "活动时间已过" : "原请求已执行")
    }
}

@MainActor final class OrganizerConsoleLiveTests: XCTestCase {
    private func model(_ access: OrganizerFakeAccess) -> OfficialOrganizerConsoleModel {
        OfficialOrganizerConsoleModel(eventID: 5, access: access, defaults: UserDefaults(suiteName: "organizer-" + UUID().uuidString)!)
    }

    func testConsoleOffersOnlyWhatTheStateAndTheCheckAllow() async {
        let access = OrganizerFakeAccess()
        let draft = model(access)
        await draft.load()
        guard case .loaded(let console, let pending) = L11OrganizerLive.load(draft) else { return XCTFail("loaded") }
        XCTAssertEqual(console.allowed, [.schedule])
        XCTAssertNil(pending)
        XCTAssertEqual(console.paused, false)

        access.check = .allowed(OfficialOrganizerCheck(known: true, blockers: ["缺少任务"], risks: [], risksKnown: true))
        let blocked = model(access)
        await blocked.load()
        guard case .loaded(let held, _) = L11OrganizerLive.load(blocked) else { return XCTFail("loaded") }
        XCTAssertFalse(held.allowed.contains(.schedule))
        XCTAssertEqual(held.blockers, ["缺少任务"])

        access.check = .denied("无官方发布权限")
        let denied = model(access)
        await denied.load()
        XCTAssertEqual(L11OrganizerLive.load(denied), .denied("无官方发布权限"))
    }

    /// Publish without an answer: one request, kept on the device; 查询 with the same id settles it from the receipt.
    func testUnconfirmedPublishKeepsItsRequestUntilAReceipt() async {
        let access = OrganizerFakeAccess()
        let console = model(access)
        await console.load()
        await console.start(.schedule)
        XCTAssertEqual(L11OrganizerLive.result(console), .unconfirmed)
        XCTAssertEqual(access.sent.count, 1)
        guard case .loaded(_, let pending?) = L11OrganizerLive.load(console) else { return XCTFail("pending") }
        XCTAssertEqual(pending.action, .schedule)
        XCTAssertEqual(pending.requestID, access.sent[0].requestID)
        // A second tap sends nothing while the request is open.
        XCTAssertFalse(console.canStart(.schedule))

        access.answers = [.applied]
        await console.send(.query)
        XCTAssertEqual(L11OrganizerLive.result(console), .applied("原请求已执行", seen: true))
        XCTAssertEqual(access.sent.map(\.mode), [.submit, .query])
        XCTAssertEqual(access.sent[1].requestID, access.sent[0].requestID)
        XCTAssertNil(L11OrganizerLive.pending(console))
    }

    /// eventops 12-26: a publish that never left (console switched off, no valid token) is not "unknown": no request id
    /// is kept, the controls stay free, and a missing token is the sign-in state.
    func testPublishThatNeverLeftIsNotKeptAsUnknown() async {
        let access = OrganizerFakeAccess()
        let defaults: UserDefaults = UserDefaults(suiteName: "organizer-" + UUID().uuidString)!
        let console = OfficialOrganizerConsoleModel(eventID: 5, access: access, defaults: defaults)
        await console.load()
        access.notSent = .disabled
        await console.start(.schedule)
        XCTAssertTrue(access.sent.isEmpty)
        XCTAssertEqual(L11OrganizerLive.result(console), .notSent)
        XCTAssertNil(L11OrganizerLive.pending(console))
        XCTAssertNil(console.unconfirmedMessage)
        XCTAssertEqual(console.outcome, .notSent)
        XCTAssertTrue(console.canStart(.schedule))

        access.notSent = .unauthorized
        await console.start(.schedule)
        XCTAssertEqual(L11OrganizerLive.result(console), .signedOut)
        XCTAssertFalse(console.hasPendingIntent)

        // A fresh model on the same device finds no stored request either.
        access.notSent = nil
        let again = OfficialOrganizerConsoleModel(eventID: 5, access: access, defaults: defaults)
        XCTAssertNil(again.intent)
    }

    /// An earlier send without an answer stays open when a later query cannot leave: that query proves nothing.
    func testQueryThatNeverLeftKeepsTheEarlierRequestOpen() async {
        let access = OrganizerFakeAccess()
        let console = model(access)
        await console.load()
        await console.start(.schedule)
        XCTAssertEqual(access.sent.count, 1)
        access.notSent = .invalid
        await console.send(.query)
        XCTAssertEqual(access.sent.count, 1)
        XCTAssertEqual(L11OrganizerLive.result(console), .unconfirmed)
        XCTAssertEqual(L11OrganizerLive.pending(console)?.requestID, access.sent[0].requestID)
        XCTAssertFalse(console.canStart(.schedule))
    }

    /// A refused repeat asks what became of the earlier send: applied stays applied, no answer stays open.
    func testARefusedRepeatIsSettledByTheEarlierRequest() async {
        for (query, open) in [(OfficialOrganizerReceipt.State.applied, false), (.rejected, false), (nil, true)] as [(OfficialOrganizerReceipt.State?, Bool)] {
            let access = OrganizerFakeAccess()
            let console = model(access)
            await console.load()
            await console.start(.schedule)
            access.answers = [.rejected, query]
            await console.send(.submit)
            XCTAssertEqual(access.sent.map(\.mode), [.submit, .submit, .query])
            XCTAssertEqual(Set(access.sent.map(\.requestID)).count, 1)
            XCTAssertEqual(console.hasPendingIntent, open)
            switch query {
            case .applied: XCTAssertEqual(L11OrganizerLive.result(console), .applied("原请求已执行", seen: true))
            case .rejected: XCTAssertEqual(L11OrganizerLive.result(console), .refused("活动时间已过"))
            default: XCTAssertEqual(L11OrganizerLive.result(console), .unconfirmed)
            }
        }
    }

    func testRefusedPauseKeepsTheServersSentenceAndFreesTheForm() async {
        let access = OrganizerFakeAccess()
        access.state = OfficialOrganizerEventState(status: 2, control: .normal, title: "Synthetic event")
        access.answers = [.rejected]
        let console = model(access)
        await console.load()
        for field in OfficialOrganizerRules.pauseFields { console.pause[field] = OfficialOrganizerPauseEntry(preset: "天气或安全原因") }
        await console.start(.pause)
        XCTAssertEqual(L11OrganizerLive.result(console), .refused("活动时间已过"))
        XCTAssertNil(L11OrganizerLive.pending(console))
        XCTAssertEqual(access.sent.first?.fields["reason"], "天气或安全原因")
    }

    func testAttendanceFormIsSentAsTheMiniProgramSendsIt() throws {
        var fields: [String: String] = [:]
        for field in L11OrganizerRule.attendanceFields { fields[field.key] = "值" }
        fields["dutyStart"] = "2026-12-20T18:00"; fields["dutyEnd"] = "2026-12-20T22:00"
        fields["checkinOpenAt"] = "2026-12-20T18:30"; fields["checkinCloseAt"] = "2026-12-20T19:30"
        fields["latitude"] = "31.2304"; fields["longitude"] = "121.4737"
        XCTAssertNil(L11OrganizerLive.configBody(fields, publicConfirmed: false, configVersion: 3))
        let body = try XCTUnwrap(L11OrganizerLive.configBody(fields, publicConfirmed: true, configVersion: 3))
        XCTAssertEqual(body["configVersion"], "3")
        let config = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(body["attendanceConfig"]).utf8)) as? [String: Any])
        // 2026-12-20 18:00 Beijing is 10:00 UTC.
        XCTAssertEqual((config["dutyStart"] as? NSNumber)?.int64Value, 1_797_760_800_000)
        XCTAssertEqual(config["latitude"] as? Double, 31.2304)
        XCTAssertEqual(config["publicConfirmed"] as? Bool, true)
        XCTAssertEqual(config["phone"] as? String, "值")
        fields["dutyEnd"] = "2026-02-30T22:00"
        XCTAssertNil(L11OrganizerLive.configBody(fields, publicConfirmed: true, configVersion: 3))
    }

    /// A save without an answer, then a new visit with other input: nothing goes out under the open request, so the new
    /// input is never reported as saved. The same input may be sent again.
    func testAnotherInputIsNeverSentUnderAnOpenSave() {
        let open = L11OrganizerOpenSave(fields: ["phone": "13800001234"], publicConfirmed: true)
        XCTAssertFalse(L11OrganizerLive.maySend(L11OrganizerOpenSave(fields: ["phone": "13900005678"], publicConfirmed: true), open: open))
        XCTAssertFalse(L11OrganizerLive.maySend(L11OrganizerOpenSave(fields: ["phone": "13800001234"], publicConfirmed: false), open: open))
        XCTAssertTrue(L11OrganizerLive.maySend(open, open: open))
        XCTAssertTrue(L11OrganizerLive.maySend(open, open: nil))
    }

    func testAttendanceReadShowsBeijingWindowsAndTheForm() {
        var snapshot = OfficialAttendanceSnapshot(dutyState: "ON_DUTY", configVersion: 4, meetingName: "老码头广场", phone: "13800001234")
        snapshot.checkinOpenAtMs = 1_797_762_600_000
        snapshot.checkinCloseAtMs = 1_797_766_200_000
        snapshot.publicConfirmed = true
        let view = L11OrganizerLive.attendance(snapshot)
        XCTAssertEqual(view.duty, L11LiveCopy(zh: "配置的值班时段内", en: "Within the set duty hours"))
        XCTAssertEqual(view.checkinWindow, "2026-12-20T18:30 至 2026-12-20T19:30")
        XCTAssertNil(view.dutyWindow)
        XCTAssertEqual(view.fields["checkinOpenAt"], "2026-12-20T18:30")
        XCTAssertEqual(view.fields["phone"], "13800001234")
        XCTAssertEqual(view.configVersion, 4)
        XCTAssertTrue(view.publicConfirmed)
    }
}
