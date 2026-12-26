import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

private final class CityRetentionRecordingTransport: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        let body = replies.first(where: { path.hasSuffix($0.key) })?.value ?? #"{"code":200,"data":{}}"#
        return (Data(body.utf8), status)
    }
}

private func wire(_ json: String) throws -> PlayWireValue {
    try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
}

final class CityRetentionContractTests: XCTestCase {
    func testCalendarReadsTheContractSampleAndChristmasFailsOpen() throws {
        let calendar = try XCTUnwrap(FestivalCalendar.read(try wire(#"""
        {"now":"2026-12-22T16:11:00+08:00","active":{"key":"xmas2026","name":"圣诞","startAt":"2026-12-01T00:00:00+08:00","endAt":"2027-01-04T00:00:00+08:00","endsInSec":1036740},
         "upcoming":[{"key":"yuanxiao2027","name":"元宵","startAt":"2027-02-17T00:00:00+08:00","endAt":"2027-02-22T00:00:00+08:00"}],
         "xmasRetired":false,"xmasEndsAt":"2027-01-04T00:00:00+08:00"}
        """#)))
        XCTAssertEqual(calendar.active?.key, "xmas2026")
        XCTAssertEqual(calendar.active?.endsInSec, 1036740)
        XCTAssertEqual(calendar.upcoming.map(\.key), ["yuanxiao2027"])
        XCTAssertFalse(calendar.xmasRetired)
        XCTAssertTrue(FestivalCalendar.showsChristmasEntry(calendar))
        XCTAssertTrue(FestivalCalendar.showsChristmasEntry(nil), "a failed calendar read keeps the Christmas entry")
        let retired = try XCTUnwrap(FestivalCalendar.read(try wire(#"{"active":null,"upcoming":[],"xmasRetired":true}"#)))
        XCTAssertFalse(FestivalCalendar.showsChristmasEntry(retired))
        XCTAssertNil(retired.active)
    }

    func testFestivalDaysAreShanghaiDatesWithAnExclusiveEnd() throws {
        let yuanxiao = FestivalWindow(key: "yuanxiao2027", name: "元宵", startAt: "2027-02-17T00:00:00+08:00", endAt: "2027-02-22T00:00:00+08:00")
        XCTAssertEqual(FestivalCalendarFormatter.dayRange(yuanxiao), "2/17–2/21")
        let xmas = FestivalWindow(key: "xmas2026", name: "圣诞", startAt: "2026-12-01T00:00:00+08:00", endAt: "2027-01-04T00:00:00+08:00", endsInSec: 1036740)
        XCTAssertEqual(FestivalCalendarFormatter.dayRange(xmas), "12/1–1/3")
        XCTAssertEqual(FestivalCalendarFormatter.daysLeft(xmas), 12)
        XCTAssertNil(FestivalCalendarFormatter.daysLeft(yuanxiao))
        XCTAssertNil(FestivalCalendarFormatter.dayRange(FestivalWindow(key: "x", name: "x", startAt: "", endAt: "")))
    }

    func testOverlayLinesOnlyWhileTheRouteIsCovered() throws {
        let covered = try XCTUnwrap(FestivalOverlay.read(try wire(#"""
        {"active":{"key":"yuanxiao2027","name":"元宵","startAt":"2027-02-17T00:00:00+08:00","endAt":"2027-02-22T00:00:00+08:00"},
         "lines":{"enter":["  灯会开始了 ",""],"checkin_success":["猜中一盏灯"],"finish":[]}}
        """#)))
        XCTAssertEqual(covered.lines(for: .enter), ["灯会开始了"])
        XCTAssertEqual(covered.lines(for: .checkinSuccess), ["猜中一盏灯"])
        XCTAssertEqual(covered.lines(for: .finish), [])
        let outside = try XCTUnwrap(FestivalOverlay.read(try wire(#"{"active":null,"lines":{"enter":["不该出现"]}}"#)))
        XCTAssertEqual(outside.lines(for: .enter), [])
        XCTAssertNil(FestivalOverlay.read(.null))
    }

    func testStreakDecodesEightWeeksAndClampsFreezes() throws {
        let streak = try XCTUnwrap(RetentionStreak.read(try wire(#"""
        {"weekKey":"2026-W52","current":3,"best":5,"freezes":4,"freezeMax":2,"thisWeekDone":true,
         "weeks":[{"weekKey":"2026-W45","state":"DONE"},{"weekKey":"2026-W46","state":"FROZEN"},{"weekKey":"2026-W47","state":"MISS"},
                  {"weekKey":"2026-W48","state":"BOGUS"},{"weekKey":"2026-W52","state":"OPEN"}]}
        """#)))
        XCTAssertEqual(streak.current, 3)
        XCTAssertEqual(streak.best, 5)
        XCTAssertEqual(streak.freezes, 2)
        XCTAssertEqual(streak.weeks.map(\.state), [.done, .frozen, .miss, .open])
        XCTAssertEqual(RetentionStreakFormatter.freezeText(streak), "❄ 2/2")
        let row = RetentionStreakFormatter.row(streak)
        XCTAssertEqual(row.count, 8)
        XCTAssertEqual(Array(row.prefix(4)), [nil, nil, nil, nil])
        XCTAssertEqual(Array(row.suffix(4)), [.done, .frozen, .miss, .open])
        XCTAssertNil(RetentionStreak.read(try wire(#"{"best":5}"#)), "current is required")
        let defaults = try XCTUnwrap(RetentionStreak.read(try wire(#"{"current":0}"#)))
        XCTAssertEqual(defaults.freezeMax, 2)
        XCTAssertEqual(RetentionStreakFormatter.freezeText(defaults), "❄ 0/2")
    }

    func testDailyQuestionNeverInventsAnAnswerBeforeAnswering() throws {
        let question = try XCTUnwrap(DailyQuestion.read(try wire(#"""
        {"date":"2026-12-22","no":7,"city":"深圳","prompt":"哪座塔最高？","options":[{"id":"a","text":"甲"},{"id":"b","text":"乙"},{"id":"a","text":"重复"}],
         "answered":false,"result":null}
        """#)))
        XCTAssertEqual(question.no, 7)
        XCTAssertEqual(question.options.map(\.id), ["a", "b"])
        XCTAssertFalse(question.answered)
        XCTAssertNil(question.result)
        let result = try XCTUnwrap(DailyAnswerResult.read(try wire(#"""
        {"correct":true,"correctOptionId":"b","teaseTopicId":123,"grid":{"text":"城瘾日课 #7 · 连签3周\n🟩🟥⬜🟩🟩⬜⬜","cells":["HIT","MISS","NONE","HIT","HIT","NONE","NONE"],"streak":3}}
        """#)))
        XCTAssertTrue(result.correct)
        XCTAssertEqual(result.correctOptionID, "b")
        XCTAssertEqual(result.teaseTopicID, 123)
        let answered = question.answering(result)
        XCTAssertTrue(answered.answered)
        XCTAssertEqual(answered.result, result)
        XCTAssertNil(DailyQuestion.read(try wire(#"{"date":"2026-12-22","prompt":"x","options":[{"id":"a","text":"甲"}]}"#)))
        XCTAssertNil(DailyAnswerResult.read(try wire(#"{"correctOptionId":"b"}"#)), "correct is required")
    }

    func testGridTextMatchesTheServerFormatAndCarriesNoQuestion() throws {
        let cells: [DailyGridCell] = [.hit, .miss, .blank, .hit, .hit, .blank, .blank]
        XCTAssertEqual(DailyGridFormatter.text(no: 7, streak: 3, cells: cells), "城瘾日课 #7 · 连签3周\n🟩🟥⬜🟩🟩⬜⬜")
        XCTAssertEqual(DailyGridFormatter.row([.hit]), "🟩⬜⬜⬜⬜⬜⬜")
        XCTAssertEqual(DailyGridFormatter.normalized(Array(repeating: .miss, count: 9)).count, 7)
        let grid = try XCTUnwrap(DailyGrid.read(try wire(#"{"text":"","cells":["HIT","WHAT"],"streak":2}"#)))
        XCTAssertEqual(grid.cells, [.hit, .blank])
        XCTAssertEqual(DailyGridFormatter.shareText(grid, no: 9), "城瘾日课 #9 · 连签2周\n🟩⬜⬜⬜⬜⬜⬜")
        let server = DailyGrid(text: "城瘾日课 #7 · 连签3周\n🟩", cells: [.hit], streak: 3)
        XCTAssertEqual(DailyGridFormatter.shareText(server, no: 1), server.text)
    }

    func testFunnelOrdersStopsAndFindsTheLargestDrop() throws {
        let funnel = try XCTUnwrap(AuthorFunnel.read(try wire(#"""
        {"topicId":1,"runs":120,"finished":40,"nodes":[
          {"nodeId":12,"title":"二","order":2,"reached":110,"passed":60,"hintUsed":30,"dropAfter":50},
          {"nodeId":11,"title":"一","order":1,"reached":120,"passed":110,"hintUsed":12,"dropAfter":10},
          {"nodeId":11,"title":"重复","order":3}]}
        """#)))
        XCTAssertEqual(funnel.nodes.map(\.nodeID), [11, 12])
        XCTAssertEqual(funnel.nodes.first?.hintUsed, 12)
        XCTAssertEqual(AuthorFunnelFormatter.largestDrop(funnel), 12)
        XCTAssertEqual(AuthorFunnelFormatter.percent(40, of: 120), "33%")
        XCTAssertNil(AuthorFunnelFormatter.percent(1, of: 0))
        let flat = AuthorFunnel(topicID: 1, runs: 0, finished: 0, nodes: [AuthorFunnelNode(nodeID: 1, title: "", order: 1, reached: 0, passed: 0, hintUsed: 0, dropAfter: 0)])
        XCTAssertNil(AuthorFunnelFormatter.largestDrop(flat))
    }

    func testAuthorClearRequiredKeepsTheServerSentence() throws {
        let refused = try wire(#"{"code":500,"msg":"请先自己完整玩一遍这条路线再发布","data":{"code":"AUTHOR_CLEAR_REQUIRED"}}"#)
        XCTAssertEqual(AuthorClearRequirement.message(in: refused), "请先自己完整玩一遍这条路线再发布")
        let bare = try wire(#"{"code":500,"data":{"code":"AUTHOR_CLEAR_REQUIRED"}}"#)
        XCTAssertEqual(AuthorClearRequirement.message(in: bare), AuthorClearRequirement.defaultMessage)
        XCTAssertNil(AuthorClearRequirement.message(in: try wire(#"{"code":500,"msg":"其他","data":{"code":"SEASON_ENDED"}}"#)))
        XCTAssertNil(AuthorClearRequirement.message(in: try wire(#"{"code":200,"data":{"code":"AUTHOR_CLEAR_REQUIRED"}}"#)))
    }

    func testIssueTicketCarriesTheRouteIdsAndTheSentence() {
        XCTAssertEqual(PlayIssueReport.ticketContent(category: .place, text: "  门关了 ", topicID: 1, chapterID: 2, nodeID: 3),
                       "【遇到问题·地点】门关了\ntopicId=1 chapterId=2 nodeId=3")
        XCTAssertEqual(PlayIssueReport.ticketContent(category: .question, text: "题目有误", topicID: 1, chapterID: nil, nodeID: 0),
                       "【遇到问题·题目】题目有误\ntopicId=1")
        XCTAssertEqual(PlayIssueReport.ticketContent(category: .other, text: "x", topicID: nil, chapterID: nil, nodeID: nil), "【遇到问题·其他】x")
        XCTAssertEqual(PlayIssueReport.ticketType, "consult")
    }

    func testHeaderClocksAreAtMostThreeClampedRings() {
        let clocks = (1...4).map { CharacterRpgClock(key: "counter.c\($0)", label: "钟\($0)", value: $0, segments: 4) }
        XCTAssertEqual(PlayHeaderClocks.shown(clocks).map(\.key), ["counter.c1", "counter.c2", "counter.c3"])
        XCTAssertEqual(PlayHeaderClocks.fraction(clocks[1]), 0.5)
        XCTAssertEqual(PlayHeaderClocks.fraction(CharacterRpgClock(key: "k", label: "l", value: 9, segments: 4)), 1)
    }

    func testStoryGameCrossfadeIsInstantUnderReduceMotion() {
        XCTAssertEqual(StoryGameTransition.duration(reduceMotion: true), 0)
        XCTAssertEqual(StoryGameTransition.duration(reduceMotion: false), StoryGameTransition.crossfadeSeconds)
        XCTAssertGreaterThan(StoryGameTransition.crossfadeSeconds, 0)
    }
}

final class HeadsUpSafetyLayerTests: XCTestCase {
    func testWalkingTapReminderShowsOnceOnlyWhileWalking() {
        var layer = HeadsUpSafetyLayer(walkingReminderShown: false)
        XCTAssertFalse(layer.tap(), "no speed yet")
        layer.observe(speed: 0.5)
        XCTAssertFalse(layer.tap(), "standing still")
        layer.observe(speed: 0.8)
        XCTAssertTrue(layer.tap())
        XCTAssertTrue(layer.walkingReminderShown)
        XCTAssertFalse(layer.tap(), "only once")
        var remembered = HeadsUpSafetyLayer(walkingReminderShown: true)
        remembered.observe(speed: 1.4)
        XCTAssertFalse(remembered.tap())
    }

    func testTwoFastSamplesPauseAndAskOnce() {
        var layer = HeadsUpSafetyLayer(walkingReminderShown: true)
        XCTAssertNil(layer.observe(speed: 7))
        XCTAssertFalse(layer.triggersPaused)
        XCTAssertNil(layer.observe(speed: 6.94), "exactly 25 km/h is not faster")
        XCTAssertNil(layer.observe(speed: 7.5))
        XCTAssertEqual(layer.observe(speed: 8), .askPassenger)
        XCTAssertTrue(layer.triggersPaused)
        XCTAssertTrue(layer.askingPassenger)
        XCTAssertNil(layer.observe(speed: 9), "asked once")
    }

    func testPassengerResumesForTheRunAndNotStaysPausedUntilSlow() {
        var passenger = HeadsUpSafetyLayer(walkingReminderShown: true)
        passenger.observe(speed: 10); passenger.observe(speed: 10)
        passenger.answerPassenger(true)
        XCTAssertFalse(passenger.triggersPaused)
        XCTAssertNil(passenger.observe(speed: 12)); XCTAssertNil(passenger.observe(speed: 12))
        XCTAssertFalse(passenger.triggersPaused, "a confirmed passenger is not asked again this run")
        passenger.resetRun()
        passenger.observe(speed: 12)
        XCTAssertEqual(passenger.observe(speed: 12), .askPassenger, "a new run asks again")

        var walker = HeadsUpSafetyLayer(walkingReminderShown: true)
        walker.observe(speed: 10); walker.observe(speed: 10)
        walker.answerPassenger(false)
        XCTAssertTrue(walker.triggersPaused)
        XCTAssertFalse(walker.askingPassenger)
        XCTAssertNil(walker.observe(speed: 9))
        XCTAssertTrue(walker.triggersPaused)
        XCTAssertEqual(walker.observe(speed: 5), .resumed)
        XCTAssertFalse(walker.triggersPaused)
    }

    func testUnknownSpeedChangesNothing() {
        var layer = HeadsUpSafetyLayer(walkingReminderShown: false)
        layer.observe(speed: 10)
        XCTAssertNil(layer.observe(speed: -1))
        XCTAssertNil(layer.observe(speed: nil))
        XCTAssertNil(layer.observe(speed: .nan))
        XCTAssertEqual(layer.fastSamples, 1)
        XCTAssertEqual(layer.observe(speed: 10), .askPassenger)
    }

    func testReminderMemoryIsADeviceFlag() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "HeadsUpSafetyLayerTests.\(UUID().uuidString)"))
        XCTAssertFalse(HeadsUpReminderMemory.shown(defaults))
        HeadsUpReminderMemory.markShown(defaults)
        XCTAssertTrue(HeadsUpReminderMemory.shown(defaults))
    }
}

final class CityRetentionServiceTests: XCTestCase {
    private let base = URL(string: "https://example.com/prod-api")!

    private func service(_ wire: CityRetentionRecordingTransport) throws -> CityRetentionService {
        CityRetentionService(configuration: try APIConfiguration(baseURL: base), transport: CityRetentionTransport(underlying: wire))
    }

    func testReadsUseGetWithOptionalTokenAndQuery() async throws {
        let wire = CityRetentionRecordingTransport()
        wire.replies = [
            "festival/calendar": #"{"code":200,"data":{"active":null,"upcoming":[],"xmasRetired":false}}"#,
            "festival/overlay": #"{"code":200,"data":{"active":null,"lines":{}}}"#,
            "retention/streak": #"{"code":200,"data":{"current":1}}"#,
            "funnel": #"{"code":200,"data":{"topicId":5,"runs":0,"finished":0,"nodes":[]}}"#,
            "rpg/status": #"{"code":200,"data":{"topicId":5,"running":true,"rpg":{"enabled":true,"clocks":[{"var":"counter.alarm","label":"警报","value":2,"segments":4}]}}}"#
        ]
        let api = try service(wire)
        _ = try await api.calendar(city: nil, token: nil)
        _ = try await api.overlay(topicID: 5, city: "深圳", token: "synthetic-token")
        _ = try await api.streak(token: "synthetic-token")
        _ = try await api.funnel(topicID: 5, token: "synthetic-token")
        let clocks = try await api.progressClocks(topicID: 5, activityID: nil, token: "synthetic-token")
        XCTAssertEqual(clocks.map(\.label), ["警报"])
        XCTAssertEqual(wire.requests.map(\.httpMethod), ["GET", "GET", "GET", "GET", "GET"])
        XCTAssertEqual(wire.requests.map { $0.url?.path }, ["/prod-api/api/festival/calendar", "/prod-api/api/festival/overlay",
                                                         "/prod-api/api/retention/streak", "/prod-api/api/author/topic/5/funnel",
                                                         "/prod-api/api/play/rpg/status"])
        XCTAssertNil(wire.requests[0].url?.query)
        XCTAssertNil(wire.requests[0].value(forHTTPHeaderField: "Authorization"))
        let overlayQuery = URLComponents(url: try XCTUnwrap(wire.requests[1].url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(overlayQuery, [URLQueryItem(name: "topicId", value: "5"), URLQueryItem(name: "city", value: "深圳")])
        XCTAssertEqual(wire.requests[1].value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        XCTAssertEqual(wire.requests[4].url?.query, "topicId=5")
    }

    func testStoppedRunHasNoClocks() async throws {
        let wire = CityRetentionRecordingTransport()
        wire.replies = ["rpg/status": #"{"code":200,"data":{"topicId":5,"running":false}}"#]
        let clocks = try await service(wire).progressClocks(topicID: 5, activityID: 41, token: "synthetic-token")
        XCTAssertEqual(clocks, [])
        XCTAssertEqual(wire.requests.first?.url?.query, "topicId=5&activityId=41")
    }

    func testAnswerPostsTheContractJSONOnce() async throws {
        let wire = CityRetentionRecordingTransport()
        wire.replies = ["daily-question/answer": #"{"code":200,"data":{"correct":false,"correctOptionId":"b","teaseTopicId":123}}"#]
        let result = try await service(wire).answer(date: "2026-12-22", optionID: "a", token: "synthetic-token")
        XCTAssertFalse(result.correct)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(String(data: try XCTUnwrap(request.httpBody), encoding: .utf8), #"{"date":"2026-12-22","optionId":"a"}"#)
    }

    func testRefusalsKeepServerCodeAndMessage() async throws {
        let wire = CityRetentionRecordingTransport()
        wire.replies = ["funnel": #"{"code":500,"msg":"无权查看"}"#,
                        "daily-question/answer": #"{"code":500,"msg":"圣诞季已结束","data":{"code":"SEASON_ENDED"}}"#]
        let api = try service(wire)
        do { _ = try await api.funnel(topicID: 9, token: "synthetic-token"); XCTFail() }
        catch { XCTAssertEqual(error as? CityRetentionFailure, .refused(code: nil, message: "无权查看")) }
        do { _ = try await api.answer(date: "2026-12-22", optionID: "a", token: "synthetic-token"); XCTFail() }
        catch {
            XCTAssertEqual(error as? CityRetentionFailure, .refused(code: "SEASON_ENDED", message: "圣诞季已结束"))
            XCTAssertEqual((error as? CityRetentionFailure)?.serverMessage, "圣诞季已结束")
        }
        wire.replies = [:]; wire.status = 401
        do { _ = try await api.streak(token: "synthetic-token"); XCTFail() }
        catch { XCTAssertEqual(error as? CityRetentionFailure, .unauthorized) }
    }

    func testSignedInReadsNeverSendWithoutAToken() async throws {
        let wire = CityRetentionRecordingTransport()
        let api = try service(wire)
        do { _ = try await api.streak(token: ""); XCTFail() }
        catch { XCTAssertEqual(error as? CityRetentionFailure, .unauthorized) }
        do { _ = try await api.funnel(topicID: 0, token: "synthetic-token"); XCTFail() }
        catch { XCTAssertEqual(error as? CityRetentionFailure, .invalidRequest) }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testIssueReportSendsFeedbackJSONAndAConsultTicket() async throws {
        let wire = CityRetentionRecordingTransport()
        wire.replies = ["feedback/submit": #"{"code":200,"data":{"state":"RECEIVED","feedbackId":77}}"#,
                        "support/ticket": #"{"code":200,"msg":"工单提交成功","data":{"ticketNo":"CS1"}}"#]
        let api = try service(wire)
        let draft = PostGameFeedbackDraft(runID: "501", nodeID: "701", category: .place, content: "门关了")
        let feedback = try await api.submitPlayFeedback(draft, token: "synthetic-token")
        XCTAssertEqual(feedback, "77")
        let content = PlayIssueReport.ticketContent(category: .place, text: "门关了", topicID: 71, chapterID: nil, nodeID: 701)
        let ticket = try await api.submitSupportTicket(content: content, token: "synthetic-token")
        XCTAssertEqual(ticket, "CS1")
        XCTAssertEqual(wire.requests.map { $0.url?.path }, ["/prod-api/api/play/feedback/submit", "/prod-api/api/support/ticket"])
        let feedbackBody = try JSONDecoder().decode([String: String].self, from: try XCTUnwrap(wire.requests[0].httpBody))
        XCTAssertEqual(feedbackBody["runId"], "501")
        XCTAssertEqual(feedbackBody["nodeId"], "701")
        XCTAssertEqual(feedbackBody["category"], "PLACE")
        XCTAssertEqual(feedbackBody["content"], "门关了")
        XCTAssertTrue(JourneyLoopSource.isRequestID(try XCTUnwrap(feedbackBody["requestId"])))
        let ticketBody = String(data: try XCTUnwrap(wire.requests[1].httpBody), encoding: .utf8) ?? ""
        XCTAssertTrue(ticketBody.contains("name=\"type\"\r\n\r\nconsult\r\n"))
        XCTAssertTrue(ticketBody.contains(content))
        XCTAssertTrue(wire.requests[1].value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
    }

    /// games-1226 L: a retry of the same report goes out under the same id until the server has answered.
    func testFeedbackRetryKeepsItsRequestIDUntilTheServerAnswers() async throws {
        let wire = CityRetentionRecordingTransport()
        let requests = PlayFeedbackRequestID()
        // A new service for each try, as `CityRetentionClient` makes one for each call.
        func submit(_ text: String, category: PostGameFeedbackCategory = .place, token: String = "synthetic-token") async throws -> String {
            let api = CityRetentionService(configuration: try APIConfiguration(baseURL: base), transport: wire, feedbackRequest: requests)
            let draft = PostGameFeedbackDraft(runID: "501", nodeID: "701", category: category, content: text)
            _ = try? await api.submitPlayFeedback(draft, token: token)
            let body = try JSONDecoder().decode([String: String].self, from: try XCTUnwrap(wire.requests.last?.httpBody))
            return try XCTUnwrap(body["requestId"])
        }
        wire.status = 503
        let first = try await submit("门关了")
        let retry = try await submit(" 门关了 ")
        XCTAssertEqual(first, retry, "no answer yet: same id")
        wire.status = 200
        wire.replies = ["feedback/submit": #"{"code":500,"msg":"系统繁忙"}"#]
        let busy = try await submit("门关了")
        wire.replies = ["feedback/submit": #"{"code":200,"data":{}}"#]
        let unreadable = try await submit("门关了")
        XCTAssertEqual([busy, unreadable], [first, first], "a server error or an unreadable receipt is not a final answer")

        let changedText = try await submit("门锁了")
        let changedChoice = try await submit("门锁了", category: .other)
        let otherSignIn = try await submit("门锁了", category: .other, token: "synthetic-token-2")
        XCTAssertEqual(Set([first, changedText, changedChoice, otherSignIn]).count, 4)

        wire.replies = ["feedback/submit": #"{"code":200,"data":{"state":"RECEIVED","feedbackId":77}}"#]
        let accepted = try await submit("门锁了", category: .other, token: "synthetic-token-2")
        XCTAssertEqual(accepted, otherSignIn)
        wire.replies = ["feedback/submit": #"{"code":409,"msg":"请求编号已使用"}"#]
        let next = try await submit("门锁了", category: .other, token: "synthetic-token-2")
        XCTAssertNotEqual(next, accepted, "an accepted report is closed")
        let afterRefusal = try await submit("门锁了", category: .other, token: "synthetic-token-2")
        XCTAssertNotEqual(afterRefusal, next, "a final refusal is an answer")
    }

    func testTransportForwardsOnlyTheRetentionRoutes() async throws {
        XCTAssertTrue(CityRetentionRoute.isAllowed(method: "GET", path: "/prod-api/api/festival/calendar"))
        XCTAssertTrue(CityRetentionRoute.isAllowed(method: "GET", path: "/api/author/topic/12/funnel"))
        XCTAssertFalse(CityRetentionRoute.isAllowed(method: "GET", path: "/api/author/topic/012/funnel"))
        XCTAssertFalse(CityRetentionRoute.isAllowed(method: "GET", path: "/api/author/topic/x/funnel"))
        XCTAssertFalse(CityRetentionRoute.isAllowed(method: "POST", path: "/api/festival/calendar"))
        XCTAssertFalse(CityRetentionRoute.isAllowed(method: "GET", path: "/api/retention/daily-question/answer"))
        XCTAssertTrue(CityRetentionRoute.isAllowed(method: "POST", path: "/api/retention/daily-question/answer"))
        XCTAssertFalse(CityRetentionRoute.isAllowed(method: "POST", path: "/api/retention/freeze/buy"), "freezes have no purchase route")
        let wire = CityRetentionRecordingTransport()
        let transport = CityRetentionTransport(underlying: wire)
        var other = URLRequest(url: base.appendingPathComponent("api/cart/order/settlement"))
        other.httpMethod = "POST"
        do { _ = try await transport.send(other); XCTFail() }
        catch { XCTAssertEqual(error as? APIError, .notConfigured) }
        XCTAssertTrue(wire.requests.isEmpty)
    }
}

@available(macOS 14.0, *)
@MainActor private final class OfflineNodesWire: HTTPTransport {
    var requests: [URLRequest] = []
    var offline = false
    var body = PlayExperienceSyntheticFixtures.classic
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        if offline { throw URLError(.notConnectedToInternet) }
        return (PlayExperienceSyntheticFixtures.envelope(body), 200)
    }
}

@available(macOS 14.0, *)
@MainActor final class PlayNodesOfflineCacheTests: XCTestCase {
    private func model(_ wire: OfflineNodesWire, cache: PlayNodesMemoryCache?) throws -> PlayExperienceCoordinator {
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!),
                                            transport: wire, enabled: [.reads, .classicCompletion])
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        model.nodesOfflineCache = cache
        return model
    }

    func testOfflineCityOrientationOpensTheKeptCopyReadOnly() async throws {
        let wire = OfflineNodesWire(), cache = PlayNodesMemoryCache()
        let model = try model(wire, cache: cache)
        await model.load()
        XCTAssertEqual(model.phase, .ready)
        XCTAssertTrue(model.canWrite)
        XCTAssertFalse(model.offlineCached)
        XCTAssertEqual(cache.values.count, 1)
        wire.offline = true
        await model.load()
        XCTAssertTrue(model.offlineCached)
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.snapshot?.visibleNodes.map(\.id), [701])
        XCTAssertNil(model.issue)
        XCTAssertFalse(model.canWrite, "the kept copy is read-only")
        XCTAssertFalse(model.canSubmitArrival)
        await model.restoreRun()
        model.startRun(now: 10)
        XCTAssertEqual(model.clock.phase, .idle)
        wire.offline = false
        await model.load()
        XCTAssertFalse(model.offlineCached)
        XCTAssertTrue(model.canWrite)
    }

    func testWithoutACopyOfflineStaysFailedAndFreeExplorationIsNotKept() async throws {
        let wire = OfflineNodesWire()
        wire.offline = true
        let bare = try model(wire, cache: PlayNodesMemoryCache())
        await bare.load()
        XCTAssertFalse(bare.offlineCached)
        XCTAssertNil(bare.snapshot)
        XCTAssertEqual(bare.phase, .failed)

        let storeWire = OfflineNodesWire(), cache = PlayNodesMemoryCache()
        storeWire.body = PlayExperienceSyntheticFixtures.mode2
        let store = try model(storeWire, cache: cache)
        await store.load()
        XCTAssertEqual(store.phase, .ready)
        XCTAssertTrue(cache.values.isEmpty, "only mode 1 keeps an offline copy")
    }

    func testFileCacheIsKeyedAndChecksTheStoredKey() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PlayNodesOfflineCacheTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = PlayNodesFileCache(directory: directory)
        let value = try PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.classic)
        XCTAssertNil(cache.read(key: "a"))
        cache.write(value, key: "a")
        XCTAssertEqual(cache.read(key: "a"), value)
        XCTAssertNil(cache.read(key: "b"))
        cache.write(.string("not an object"), key: "c")
        XCTAssertNil(cache.read(key: "c"))
        XCTAssertEqual(PlayNodesFileCache.fileName(for: "a"), PlayNodesFileCache.fileName(for: "a"))
        XCTAssertNotEqual(PlayNodesFileCache.fileName(for: "a"), PlayNodesFileCache.fileName(for: "b"))
        XCTAssertEqual(PlayNodesFileCache.fileName(for: "a").count, 21)
    }

    func testFileCacheRemoveAllDeletesOnlyItsFolderAndDropsQueuedWrites() throws {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent("PlayNodesOfflineCacheTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: parent) }
        let directory = parent.appendingPathComponent("play-nodes-offline", isDirectory: true)
        let sibling = parent.appendingPathComponent("other-cache", isDirectory: true)
        try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: sibling.appendingPathComponent("keep.json"))
        let queue = DispatchQueue(label: "PlayNodesOfflineCacheTests")
        let cache = PlayNodesFileCache(directory: directory, queue: queue)
        let value = try PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.classic)

        cache.write(value, key: "a")
        cache.waitForQueuedWrites()
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent(PlayNodesFileCache.fileName(for: "a")).path))
        cache.removeAll()
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
        XCTAssertNil(cache.read(key: "a"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sibling.appendingPathComponent("keep.json").path), "only this cache's folder goes")

        // A write still queued when removeAll() runs never brings a file back.
        queue.suspend()
        cache.write(value, key: "b")
        XCTAssertEqual(cache.read(key: "b"), value, "a queued write reads from memory")
        let removal = Thread { cache.removeAll() }
        removal.start()
        Thread.sleep(forTimeInterval: 0.05)
        queue.resume()
        cache.waitForQueuedWrites()
        while !removal.isFinished { Thread.sleep(forTimeInterval: 0.01) }
        cache.waitForQueuedWrites()
        XCTAssertNil(cache.read(key: "b"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent(PlayNodesFileCache.fileName(for: "b")).path))

        // A write after removeAll() lands as usual.
        cache.write(value, key: "c")
        cache.waitForQueuedWrites()
        XCTAssertEqual(cache.read(key: "c"), value)
    }
}
