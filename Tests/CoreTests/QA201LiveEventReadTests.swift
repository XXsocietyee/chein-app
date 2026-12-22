import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// QA-201: the two reads behind the live `activity-detail` / `official-detail` pages, as a guest sends them.
/// Bodies follow the backend: `ApiActivityController.activityInfo(String id)` (form field `id`, @Anonymous, data =
/// ActivityInfoVO, `success(null)` for an id that is not public) and `ApiOfficialEventController.detail` (`GET
/// /api/official/events/{id}`, data = `OfficialEventServiceImpl.detail` map, `error("活动不存在")` when missing).
private final class QA201Transport: HTTPTransport {
    let body: String
    let status: Int
    private(set) var requests: [URLRequest] = []
    init(_ body: String, status: Int = 200) { self.body = body; self.status = status }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(body.utf8), status)
    }
}

enum QA201ServerExample {
    /// ActivityInfoVO for a guest (no registration names, no sales), the way Jackson writes it (`yyyy-MM-dd HH:mm:ss`).
    static let activityInfo = #"""
    {"code":200,"msg":"操作成功","data":{"id":992031,"name":"外滩夜行","description":"沿江走一圈","imgUrl":"https://cdn.example.com/a.jpg",
     "addressName":"外滩观景平台","address":"中山东一路","startDate":"2026-12-28 19:00:00","endDate":"2026-12-28 21:00:00",
     "categoryIds":"3","sysCategoryList":[{"categoryName":"城市探索"}],"state":1,"stateText":"报名中","merchantClosed":false,
     "collaboratorsList":[{"id":1,"memberId":77,"memberNickname":"阿城","memberAvatar":""}],
     "registrationCount":12,"registrationList":[],"commentCount":0,"averageRating":0.0,"isSignUp":0,"cancelTime":null,
     "omsTicketList":[{"id":5,"name":"标准票","price":68.00,"startTime":"2026-12-28 19:00:00","endTime":"2026-12-28 21:00:00",
       "totalInventory":20,"remainingInventory":6,"signupDeadline":"2026-12-28 18:00:00"}]}}
    """#
    /// `OfficialEventServiceImpl.detail` for a guest: baseVo + story/participants, no `signed`.
    static let officialEvent = #"""
    {"code":200,"msg":"操作成功","data":{"id":992661,"title":"冬至城市寻灯","subtitle":"三晚点亮全城","category":"城市探索",
     "coverImg":"https://cdn.example.com/o.jpg","city":"上海","status":2,"contractVersion":1,"roamEnabled":false,
     "activityStart":1798704000000,"activityEnd":1799308800000,"story":"找到三盏灯","participants":41,
     "missions":[{"missionCode":"m1","title":"点亮第一盏","description":"到外滩","missionType":"CHECKIN"}]}}
    """#
}

final class QA201LiveEventReadTests: XCTestCase {
    private let base = URL(string: "https://api.example.com/prod-api")!

    func testGuestActivityInfoIsAFormPostWithIdAndNoToken() async throws {
        let transport = QA201Transport(QA201ServerExample.activityInfo)
        let service = try ActivityService(configuration: APIConfiguration(baseURL: base), transport: transport)
        guard case .allowed(let detail) = try await service.detail(id: 992031, token: nil) else { return XCTFail("Expected detail") }
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/activity/info")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let body = String(data: try XCTUnwrap(request.httpBody), encoding: .utf8) ?? ""
        // Form field `id` (not a JSON {"id":…} / {"activityId":…} body, which the server refuses with 参数不合规).
        XCTAssertTrue(body.contains("name=\"id\"\r\n\r\n992031"))
        XCTAssertFalse(body.contains("activityId"))
        // The app's guest firewall admits exactly this shape.
        XCTAssertTrue(SignedInContentDetailReadRoute.activity.accepts(request))
        XCTAssertEqual(SignedInContentDetailReadRoute(url: try XCTUnwrap(request.url), baseURL: base), .activity)
        // Decoding the controller's VO.
        XCTAssertEqual(detail.summary.id, 992031)
        XCTAssertEqual(detail.summary.name, "外滩夜行")
        XCTAssertEqual(detail.summary.addressName, "外滩观景平台")
        XCTAssertEqual(detail.summary.categoryNames, ["城市探索"])
        XCTAssertEqual(detail.people.registrationCount, 12)
        XCTAssertEqual(detail.people.host?.name, "阿城")
        XCTAssertEqual(detail.tickets.first?.price, Decimal(68))
        XCTAssertEqual(detail.tickets.first?.remainingInventory, 6)
        XCTAssertEqual(detail.signUpFlag, 0)
        XCTAssertFalse(detail.isCancelled)
    }

    func testActivityIdThatIsNotPublicIsNotFound() async throws {
        // `success(null)`: unknown id, or not visible to a guest.
        let transport = QA201Transport(#"{"code":200,"msg":"操作成功","data":null}"#)
        let service = try ActivityService(configuration: APIConfiguration(baseURL: base), transport: transport)
        do { _ = try await service.detail(id: 1, token: nil); XCTFail("Must be not found") }
        catch { XCTAssertEqual(error as? ActivityDetailFailure, .notFound) }
    }

    func testRefusedParametersAreAFailureNotAnEmptyPage() async throws {
        let transport = QA201Transport(#"{"code":500,"msg":"参数不合规"}"#)
        let service = try ActivityService(configuration: APIConfiguration(baseURL: base), transport: transport)
        do { _ = try await service.detail(id: 1, token: nil); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
    }

    func testGuestOfficialEventIsAGetByPathWithNoToken() async throws {
        let transport = QA201Transport(QA201ServerExample.officialEvent)
        let service = try OfficialEventService(configuration: APIConfiguration(baseURL: base), transport: transport)
        let event = try await service.detail(id: 992661, token: nil)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/official/events/992661")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(event.title, "冬至城市寻灯")
        XCTAssertEqual(event.coverImage, "https://cdn.example.com/o.jpg")
        XCTAssertEqual(event.status, 2)
        XCTAssertEqual(event.participants, 41)
        XCTAssertNil(event.signed)
        XCTAssertEqual(event.missions.map(\.title), ["点亮第一盏"])
        XCTAssertNotNil(event.activityStart?.displayDate)
    }

    func testMissingOfficialEventIsUnavailable() async throws {
        let transport = QA201Transport(#"{"code":500,"msg":"活动不存在"}"#)
        let service = try OfficialEventService(configuration: APIConfiguration(baseURL: base), transport: transport)
        do { _ = try await service.detail(id: 5, token: nil); XCTFail("Must be unavailable") }
        catch { XCTAssertEqual(error as? OfficialReadFailure, .unavailable) }
    }

    func testBothReadsStayReviewedRoutes() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/activity/info"), .liveInProduction)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/official/events/{}"), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/activity/info"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/official/events/992661"))
    }
}
