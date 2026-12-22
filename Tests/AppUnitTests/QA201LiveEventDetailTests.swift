import XCTest
import SwiftUI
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

    /// Payment is closed in the first release: an event with paid tickets only never offers a sign-up that cannot finish.
    func testPaidEventHasNoSignUpWhilePaymentIsClosed() throws {
        let notSold = L11LiveAction.unavailable(L11LiveCopy(zh: "App 内暂不售票", en: "Tickets aren’t sold in the app yet"))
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
        XCTAssertEqual(gate, .clubOnly(message: "加入后查看"))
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
        let guest = L11CheckoutLive.official(event, signedIn: false, locale: zh)
        XCTAssertEqual(guest.id, "992661")
        XCTAssertEqual(guest.title, "冬至城市寻灯")
        XCTAssertEqual(guest.city, "上海")
        XCTAssertEqual(guest.stage, .open)
        XCTAssertEqual(guest.participants, 41)
        XCTAssertEqual(guest.missions.map(\.title), ["点亮第一盏"])
        XCTAssertNotNil(guest.dateText)
        XCTAssertEqual(guest.action, .signIn)
        // Signed in: no official sign-up flow here, so the button is disabled with its reason (never a fake success).
        guard case .unavailable = L11CheckoutLive.official(event, signedIn: true, locale: zh).action else {
            return XCTFail("Official sign-up is not offered on this page")
        }
        let ended = try JSONDecoder().decode(OfficialEvent.self, from: Data(#"{"id":3,"title":"旧活动","status":5}"#.utf8))
        let endedValue = L11CheckoutLive.official(ended, signedIn: false, locale: zh)
        XCTAssertEqual(endedValue.stage, .ended)
        XCTAssertNil(endedValue.story); XCTAssertNil(endedValue.participants); XCTAssertNil(endedValue.dateText)
    }

    func testProviderIsRegisteredForEveryLiveSession() {
        let source = (try? String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/AppUnitTests/QA201LiveEventDetailTests.swift", with: "App/CheinDataLiveRegistry.swift"), encoding: .utf8)) ?? ""
        if !source.isEmpty { XCTAssertTrue(source.contains("L11CheckoutLiveRegistration.register(session)")) }
        XCTAssertEqual(L11LiveDetailRoute.pageIDs, ["activity-detail", "official-detail"])
    }
}
