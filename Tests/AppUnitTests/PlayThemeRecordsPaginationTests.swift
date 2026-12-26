import XCTest
@testable import Questify

@MainActor final class PlayThemeRecordsPaginationTests: XCTestCase {
    private func firstPage() -> [PlayWireValue] {
        (0..<PlayExperienceService.themeHistoryPageSize).map { offset in
            .object(["sessionId": .integer(Int64(100 - offset)), "result": .object(["success": .bool(true)])])
        }
    }

    func testRefusalAfterFullPagePreservesRowsButDoesNotOfferMore() async {
        let errors: [PlayExperienceError] = [.unauthorized, .rejected(401, nil), .rejected(403, nil), .rejected(2, nil)]
        for error in errors {
            let reader = PaginationReader(pages: [.success(firstPage()), .failure(error)])
            let model = PlayThemeRecordsCoordinator(topicID: 71, reader: reader)
            await model.open()
            let original = model.rows
            XCTAssertTrue(PlayThemeRecordsPagination.isOffered(model))
            await model.loadMore()
            XCTAssertEqual(model.issue, .refused)
            XCTAssertTrue(model.hasMore, "The original cursor is retained, not rewritten by presentation")
            XCTAssertEqual(model.rows, original)
            XCTAssertEqual(reader.cursors, [nil, 81])
            XCTAssertFalse(PlayThemeRecordsPagination.isOffered(model))
        }
    }

    func testFirstPageRefusalDoesNotBecomeEmptyOrRetry() async {
        let reader = PaginationReader(pages: [.failure(PlayExperienceError.rejected(403, nil))])
        let model = PlayThemeRecordsCoordinator(topicID: 71, reader: reader)
        await model.open()
        XCTAssertEqual(model.issue, .refused)
        XCTAssertTrue(model.rows.isEmpty)
        XCTAssertFalse(PlayThemeRecordsPagination.isOffered(model))
    }

    func testTransientPageFailureStillOffersSameCursorRecovery() async {
        let reader = PaginationReader(pages: [.success(firstPage()), .failure(PlayExperienceError.unknownResult),
            .success([.object(["sessionId": .integer(70)])])])
        let model = PlayThemeRecordsCoordinator(topicID: 71, reader: reader)
        await model.open()
        await model.loadMore()
        XCTAssertEqual(model.issue, .historyFailed)
        XCTAssertTrue(PlayThemeRecordsPagination.isOffered(model))
        await model.loadMore()
        XCTAssertEqual(reader.cursors, [nil, 81, 81])
        XCTAssertEqual(model.rows.count, 21)
        XCTAssertEqual(model.rows.last?.sessionID, 70)
        XCTAssertNil(model.issue)
        XCTAssertFalse(PlayThemeRecordsPagination.isOffered(model), "A short final page remains terminal")
    }

    func testTransientFirstPageFailureCanRecoverToEmpty() async {
        let reader = PaginationReader(pages: [.failure(PlayExperienceError.unknownResult), .success([])])
        let model = PlayThemeRecordsCoordinator(topicID: 71, reader: reader)
        await model.open()
        XCTAssertTrue(PlayThemeRecordsPagination.isOffered(model))
        await model.loadMore()
        XCTAssertEqual(reader.cursors, [nil, nil])
        XCTAssertNil(model.issue)
        XCTAssertTrue(model.rows.isEmpty)
        XCTAssertFalse(PlayThemeRecordsPagination.isOffered(model))
    }

    func testClosingRefusedCardDoesNotReofferRetainedHistoryCursor() async {
        let reader = PaginationReader(pages: [.success(firstPage())])
        let model = PlayThemeRecordsCoordinator(topicID: 71, reader: reader)
        await model.open()
        await model.openCard(sessionID: 100)
        XCTAssertEqual(model.issue, .refused)
        model.closeCard()
        XCTAssertNil(model.cardSessionID)
        XCTAssertEqual(model.rows.count, 20)
        XCTAssertEqual(model.issue, .refused)
        XCTAssertFalse(PlayThemeRecordsPagination.isOffered(model))
        XCTAssertEqual(reader.cursors, [nil])
    }
}

@MainActor private final class PaginationReader: PlayThemeRecordsReading {
    var pages: [Result<[PlayWireValue], Error>]
    var cursors: [Int?] = []
    init(pages: [Result<[PlayWireValue], Error>]) { self.pages = pages }
    func history(topicID: Int, beforeSessionID: Int?) async throws -> [PlayWireValue] {
        cursors.append(beforeSessionID)
        guard !pages.isEmpty else { throw PlayExperienceError.malformed }
        return try pages.removeFirst().get()
    }
    func card(sessionID: Int) async throws -> PlayWireValue { throw PlayExperienceError.rejected(403, nil) }
}

/// Backpack, records and story items of a play: what a tap may promise, and whose words a reason is in.
@MainActor final class PlayItemsPageTests: XCTestCase {
    private final class Replay: PlayThemeReplayBinding {
        var allowed = true, showsUnknown = false, confirms = false, focused: [Int] = []
        func focus(sessionID: Int) async -> Bool { focused.append(sessionID); return allowed }
        func replay() async -> Bool { confirms }
    }

    private func row(operation: String, choices: [PlayThemeQuestChoiceItem] = [], costs: [PlayThemeCostOptionRow] = [], frozen: Int = -1) -> PlayThemeGameplayActionRow {
        PlayThemeGameplayActionRow(id: "r", kind: "QUEST", contentId: "q1", operationKind: nil, operationKey: nil, title: "Tea", statusText: "",
                                   costText: "", costOptions: costs, frozenIndex: frozen, nodeId: 7, choices: choices, operation: operation,
                                   actionLabel: "Go", enabled: true, cancelable: false, minParticipants: 0, maxParticipants: 0, requiredRoles: [])
    }

    func testReplaySaysWhatHappened() async {
        let binding = Replay(), state = PlayThemeReplayState()
        await state.load(sessionID: nil, binding: binding)
        XCTAssertFalse(state.allowed)
        XCTAssertEqual(binding.focused, [])
        await state.load(sessionID: 41, binding: binding)
        XCTAssertTrue(state.allowed)
        await state.replay(binding: binding)
        XCTAssertEqual(state.outcome, .failed)
        binding.showsUnknown = true
        await state.replay(binding: binding)
        XCTAssertEqual(state.outcome, .unconfirmed)
        binding.showsUnknown = false; binding.confirms = true; binding.allowed = false
        await state.replay(binding: binding)
        XCTAssertEqual(state.outcome, .started)
        XCTAssertFalse(state.allowed)
    }

    func testTaskButtonOnlyWhereThePageCanFinishTheAction() {
        let cost = PlayThemeCostOptionRow(index: 0, label: "A", amountText: "1", affordable: true, shortfallText: "")
        XCTAssertTrue(PlayThemeBackpackView.runsHere(row(operation: "QUEST_START")))
        XCTAssertTrue(PlayThemeBackpackView.runsHere(row(operation: "QUEST_RESOLVE", costs: [cost], frozen: 0)))
        XCTAssertFalse(PlayThemeBackpackView.runsHere(row(operation: "QUEST_START", costs: [cost])))
        XCTAssertFalse(PlayThemeBackpackView.runsHere(row(operation: "OPEN_QUEST")))
        XCTAssertFalse(PlayThemeBackpackView.runsHere(row(operation: "OPEN_OPERATION")))
    }

    func testTeamBagIsReadAgainOnlyAfterAnAnswer() {
        for kind in [PlayTeamCommandDisplayKind.applied, .failed, .business] { XCTAssertTrue(PlayTeamBackpackView.rereads(after: kind)) }
        for kind in [PlayTeamCommandDisplayKind.blank, .unknown, .refused] { XCTAssertFalse(PlayTeamBackpackView.rereads(after: kind)) }
    }

    func testServerReasonIsShownInChineseOnlyAndNeverAsACode() {
        XCTAssertEqual(PlayServerReason.line("背包已满", own: "own", chinese: true), "背包已满")
        XCTAssertEqual(PlayServerReason.line("背包已满", own: "own", chinese: false), "own")
        XCTAssertEqual(PlayServerReason.line("GAME_SESSION_NOT_FOUND", own: "own", chinese: true), "own")
        XCTAssertEqual(PlayServerReason.line(nil, own: "own", chinese: true), "own")
    }

    func testCheckReasonIsOnePlainLine() {
        XCTAssertEqual(PlayCheckRuntimeSection.reasonText("原检定结果待确认，请再次查询；未查到不代表未写入", unknown: true, chinese: true), "结果未确认，请再次查询")
        XCTAssertEqual(PlayCheckRuntimeSection.reasonText("今天的次数用完了", unknown: false, chinese: true), "今天的次数用完了")
        XCTAssertEqual(PlayCheckRuntimeSection.reasonText("今天的次数用完了", unknown: false, chinese: false), "The check didn’t go through. Try again.")
        XCTAssertEqual(PlayCheckRuntimeSection.marginText(nil, hidden: false, chinese: false), "")
    }

    func testGameplayActionWithoutAClientSaysSo() async {
        let flow = PlayThemeGameplayFlow()
        await flow.start(operation: "QUEST_START", contentID: "q1", costOption: nil, choiceKey: nil, view: .null, client: nil, applied: { _ in })
        XCTAssertFalse(flow.error.isEmpty)
        XCTAssertFalse(flow.busy)
    }

    private func taskView(_ json: String) throws -> PlayThemeGameplayCoordinator {
        PlayThemeGameplayCoordinator(rawView: try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)))
    }

    func testAStopButtonNeedsAWayToOpenTheStop() throws {
        let tasks = try taskView(#"{"sessionId":61,"version":3,"activeQuest":"q1","quests":[{"questKey":"q1","nodeId":701}],"allowedActions":[]}"#)
        let row = try XCTUnwrap(tasks.actionRows.first)
        XCTAssertEqual(row.operation, "OPEN_QUEST")
        XCTAssertFalse(PlayThemeBackpackView.runsHere(row, opensStops: false))
        XCTAssertTrue(PlayThemeBackpackView.runsHere(row, opensStops: true))
    }

    func testAnOutcomeIsConfirmedOnceAndADisabledOneNever() throws {
        let tasks = try taskView(#"{"sessionId":61,"version":3,"activeQuest":"q1","quests":[{"questKey":"q1","nodeId":701,"choices":[{"choiceKey":"a","label":"A"},{"choiceKey":"b","label":"B"},{"choiceKey":"c","label":"C","disabled":true}]}],"allowedActions":[{"operation":"QUEST_RESOLVE","contentId":"q1"}]}"#)
        XCTAssertNil(tasks.tapGameplayAction(index: 0).immediateOperation)
        XCTAssertEqual(PlayThemeTaskChoice(waitingOn: tasks)?.options.map(\.enabled), [true, true, false])
        XCTAssertNil(PlayThemeTaskChoice.confirm("c", on: tasks))
        XCTAssertEqual(PlayThemeTaskChoice.confirm("b", on: tasks), .init(operation: "QUEST_RESOLVE", contentID: "q1", costOption: nil, choiceKey: "b"))
        XCTAssertNil(PlayThemeTaskChoice.confirm("b", on: tasks), "A second tap finds nothing to send")
    }

    func testAChosenCostIsResentWithTheSameActionID() async throws {
        let tasks = try taskView(#"{"sessionId":61,"version":3,"actions":9,"hp":9,"hpEnabled":true,"quests":[{"questKey":"q1","costOptions":[{"actionCost":1,"affordable":true},{"hpCost":1,"affordable":true}]}],"allowedActions":[{"operation":"QUEST_START","contentId":"q1"}]}"#)
        XCTAssertNil(tasks.tapGameplayAction(index: 0).immediateOperation)
        let option = try XCTUnwrap(PlayThemeTaskChoice(waitingOn: tasks)?.options.last(where: \.enabled))
        let command = try XCTUnwrap(PlayThemeTaskChoice.confirm(option.key, on: tasks))
        XCTAssertEqual(command.operation, "QUEST_START"); XCTAssertEqual(command.costOption, option.id)
        let wire = LostAnswerTransport()
        let client = try PlayRuntimeClient(configuration: .init(baseURL: try XCTUnwrap(URL(string: "https://example.test"))), transport: wire, token: "synthetic-token")
        let flow = PlayThemeGameplayFlow()
        await flow.start(operation: command.operation, contentID: command.contentID, costOption: command.costOption, choiceKey: command.choiceKey,
                         view: tasks.rawView, client: client, applied: { _ in XCTFail("No answer is not a success") })
        XCTAssertTrue(flow.unknown); XCTAssertEqual(wire.bodies.count, 1)
        await flow.retry(client: client, applied: { _ in XCTFail("No answer is not a success") })
        XCTAssertEqual(wire.bodies.count, 2); XCTAssertEqual(wire.bodies[0], wire.bodies[1])
    }

    func testHelpSheetClosesWhileItsListIsRead() {
        let page = PlayTeamBackpackPage()
        XCTAssertFalse(page.closeHelp())
        page.openHelp(PlayCoopHelpFlow(activityID: 5, cooperation: .null, questKey: "gone", client: { nil }))
        XCTAssertNotNil(page.help)
        _ = page.closeHelp()
        XCTAssertNil(page.help)
    }

    func testQuietPhasesSayNothing() {
        for phase in ["idle", "ready", "reviewing", "failed"] { XCTAssertTrue(PlayReadPhaseRow.isSilent(phase)) }
        for phase in ["submitting", "unknown", "stale", "completed"] { XCTAssertFalse(PlayReadPhaseRow.isSilent(phase)) }
    }
}

/// Records each body and never answers, so the command stays unconfirmed.
@MainActor private final class LostAnswerTransport: HTTPTransport {
    var bodies: [Data] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        bodies.append(request.httpBody ?? Data())
        throw URLError(.timedOut)
    }
}
