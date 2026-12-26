import Foundation
import XCTest
@testable import Questify

@MainActor final class OrientScoreModelLoadTests: XCTestCase {
    private struct LoaderFailure: Error {}

    private func score() throws -> OrientSessionScore {
        let json = "{\"sessionId\":9,\"topicId\":3,\"activityId\":0,\"status\":1,\"totalCenti\":1700,"
            + "\"byDimension\":{\"TASK\":2000,\"PUZZLE\":0,\"BONUS\":0,\"PENALTY\":-300,\"ADJUSTMENT\":0},"
            + "\"timeline\":[],\"settlement\":null,\"appeals\":[],\"disputes\":[]}"
        return try JSONDecoder().decode(OrientSessionScore.self, from: Data(json.utf8))
    }

    func testLoadShowsReadyOnlyForServerScoreAndFailureIsNeverReady() async throws {
        let value = try score()
        let ready = OrientScoreModel(loader: { value })
        XCTAssertTrue(ready.state.isLoading)
        await ready.load()
        guard case .ready(let summary) = ready.state else { return XCTFail("expected ready") }
        XCTAssertEqual(summary.total, "17.00")

        let empty = OrientScoreModel(loader: { nil })
        await empty.load()
        XCTAssertEqual(empty.state, .empty)

        let failing = OrientScoreModel(loader: { throw LoaderFailure() })
        await failing.load()
        guard case .failed(_, let retryable) = failing.state else { return XCTFail("expected failed") }
        XCTAssertTrue(retryable)
    }

    func testSeveralRoundsBecomeAChoiceAndAChosenRoundLoadsItsScore() async throws {
        let value = try score()
        let rounds = try JSONDecoder().decode([OrientSessionView].self, from: Data((
            "[{\"sessionId\":9,\"topicId\":3,\"activityId\":0,\"phase\":\"FINISHED\",\"status\":1,\"configVersion\":1,\"startedAt\":1,\"elapsedMs\":1,\"serverNow\":2},"
            + "{\"sessionId\":10,\"topicId\":3,\"activityId\":0,\"phase\":\"FINISHED\",\"status\":1,\"configVersion\":1,\"startedAt\":1,\"elapsedMs\":1,\"serverNow\":2}]").utf8))
        var asked: [Int?] = []
        let model = OrientScoreModel(rounds: { chosen in
            asked.append(chosen)
            return chosen == 9 ? .score(value) : .choose(rounds)
        })
        await model.load()
        XCTAssertEqual(model.state, .empty)
        XCTAssertEqual(model.choices?.map(\.sessionID), [9, 10])
        await model.choose(9)
        guard case .ready = model.state else { return XCTFail("expected ready") }
        XCTAssertNil(model.choices)
        XCTAssertTrue(model.canChooseOther)
        await model.chooseAnother()
        XCTAssertEqual(model.choices?.count, 2)
        XCTAssertEqual(asked, [nil, 9, nil])
    }

    func testMissingSessionAsksToSignIn() async {
        let model = OrientScoreModel(loader: { throw APIError.unauthorized })
        await model.load()
        XCTAssertTrue(model.needsSignIn)
        XCTAssertEqual(model.readIssue, .signIn)
    }

    func testServerRefusalsUseTheMiniProgramTitles() async {
        let missing = OrientScoreModel(loader: { throw self.failure(code: "ORIENT_NOT_FOUND", status: 404) })
        await missing.load()
        XCTAssertEqual(missing.state, .empty)
        XCTAssertFalse(missing.needsSignIn)

        let disabled = OrientScoreModel(loader: { throw self.failure(code: "ORIENT_SCORING_DISABLED", status: 200) })
        await disabled.load()
        XCTAssertEqual(disabled.readIssue, .disabled)
        guard case .failed(_, let retryable) = disabled.state else { return XCTFail("expected failed") }
        XCTAssertTrue(retryable)

        let otherAccount = OrientScoreModel(loader: { throw self.failure(code: "ORIENT_LOGIN_REQUIRED", status: 401) })
        await otherAccount.load()
        XCTAssertEqual(otherAccount.readIssue, .ownAccount)
        XCTAssertFalse(otherAccount.needsSignIn)

        let badLink = OrientScoreModel(loader: { throw self.failure(code: "ORIENT_BAD_REQUEST", status: 400) })
        await badLink.load()
        XCTAssertEqual(badLink.readIssue, .badEntry)

        let offline = OrientScoreModel(loader: { throw self.failure(code: "ORIENT_UNKNOWN", status: 500) })
        await offline.load()
        XCTAssertEqual(offline.readIssue, .offline)
    }

    func testClockPaintsTheMiniProgramDateAndLeavesAStringUntouched() {
        let chinese = Locale(identifier: "zh-Hans")
        let epoch = 1_764_380_000_000
        let date = Date(timeIntervalSince1970: TimeInterval(epoch) / 1000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day, .weekday, .hour, .minute], from: date)
        let weeks = ["", "周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let hour = String(format: "%02d", parts.hour ?? 0)
        let minute = String(format: "%02d", parts.minute ?? 0)
        let expected = "\(parts.year ?? 0)年\(parts.month ?? 0)月\(parts.day ?? 0)日 \(weeks[parts.weekday ?? 1]) \(hour):\(minute)"
        XCTAssertEqual(OrientScoreClock.display(epochMilliseconds: epoch, locale: chinese), expected)
        XCTAssertEqual(OrientScoreClock.display(.string("2026-12-06 18:20"), locale: chinese), "2026-12-06 18:20")
        XCTAssertEqual(OrientScoreClock.display(.null, locale: chinese), "")
    }

    func testARereadKeepsTheScoreWithoutAnAnswerAndARefusalReplacesIt() async throws {
        let value = try score()
        var next: Error?
        let model = OrientScoreModel(loader: {
            if let next { throw next }
            return value
        })
        await model.refresh()
        guard case .ready = model.state else { return XCTFail("the first read loads") }

        next = URLError(.notConnectedToInternet)
        await model.refresh()
        guard case .ready = model.state else { return XCTFail("a lost network must not take the score away") }
        XCTAssertEqual(model.loadedScore, value)
        XCTAssertTrue(model.rereadFailed)

        next = nil
        await model.refresh()
        XCTAssertFalse(model.rereadFailed)

        next = URLError(.cancelled)
        await model.refresh()
        XCTAssertFalse(model.rereadFailed)

        next = APIError.unauthorized
        await model.refresh()
        XCTAssertNil(model.loadedScore)
        XCTAssertTrue(model.needsSignIn)
    }

    func testALedgerRowNeverShowsAReasonCode() {
        let chinese = Locale(identifier: "zh-Hans"), english = Locale(identifier: "en")
        XCTAssertEqual(OrientScoreTimelineLine.text(reason: "TASK_DONE", when: "18:20", locale: chinese), "18:20")
        XCTAssertEqual(OrientScoreTimelineLine.text(reason: "任务超时", when: "18:20", locale: chinese), "任务超时 · 18:20")
        XCTAssertEqual(OrientScoreTimelineLine.text(reason: "任务超时", when: "18:20", locale: english), "18:20")
        XCTAssertEqual(OrientScoreTimelineLine.text(reason: "LATE", when: "", locale: english), "")
    }

    /// 申诉漏记任务 lists the stops the play shows, by name; a hidden one stays out and a nameless one is counted.
    func testTheMissedTaskFormListsTheRunsVisibleStops() throws {
        let raw = "{\"topicId\":3,\"mode\":1,\"playable\":true,\"nodes\":[{\"nodeId\":41,\"name\":\"钟楼\"},"
            + "{\"nodeId\":42,\"name\":\"暗门\",\"routeNodeState\":\"HIDDEN\"},{\"nodeId\":43}]}"
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(raw.utf8))
        let snapshot = try PlaySnapshot(scope: .topic(3), result: result)
        let stops = try XCTUnwrap(OrientScoreStops.list(snapshot, topicID: 3))
        XCTAssertEqual(stops.map(\.id), [41, 43])
        XCTAssertEqual(stops.first?.name, "钟楼")
        XCTAssertEqual(stops.last?.name, W8Text.t("第 2 站", "Stop 2"))
        XCTAssertNil(OrientScoreStops.list(snapshot, topicID: 4))
    }

    private func failure(code: String, status: Int) -> OrientSessionFailure {
        OrientSessionFailure(httpStatus: status, code: status, err: code, errorCode: code, message: nil, data: nil)
    }
}
