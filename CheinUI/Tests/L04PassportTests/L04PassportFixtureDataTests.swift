#if DEBUG
import Foundation
import Testing
@testable import L04Passport
import CheinRoute

/// F11: the passport fixture provider reads `handoff/fixtures/fixture-passport-1224.json`.
private let passportFixtureURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // L04PassportTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .deletingLastPathComponent() // repo root
    .appendingPathComponent("handoff/fixtures/fixture-passport-1224.json")

@MainActor
private func passportProvider(_ role: CheinFixtureRole = .member) throws -> L04PassportFixtureData {
    let data = try Data(contentsOf: passportFixtureURL)
    return L04PassportFixtureData(try CheinFixtureWorld.document(json: data, role: role))
}

@MainActor
@Suite struct L04PassportFixtureDataTests {
    @Test func summaryAndHistoryLoad() async throws {
        let p = try passportProvider()
        #expect(p.l04SignedIn)
        guard case .loaded(let summary) = await p.l04Summary() else { Issue.record("summary not loaded"); return }
        #expect(summary.trips == 7)
        #expect(summary.kilometers == 23.6)
        guard case .loaded(let history) = await p.l04History() else { Issue.record("history not loaded"); return }
        #expect(history.runs.count == 7)
        #expect(history.walkInProgress == false)
        #expect(history.runs.contains { $0.syncing })
        #expect(history.runs.allSatisfy { $0.id.hasPrefix("server:fx-") })
        #expect(history.runs.first?.recordedAtMs == 1797851400000)
    }

    @Test func recapMonthsAndKinds() async throws {
        let p = try passportProvider()
        #expect(p.l04RecapMonths() == ["2026-12", "2026-11", "2026-10"])
        guard case .loaded(let routes) = await p.l04MonthlyRecap(month: "2026-12", kind: .routes, beforeID: nil) else {
            Issue.record("recap not loaded"); return
        }
        #expect(routes.counts == [3, 5, 6])
        #expect(routes.rows.count == 3)
        #expect(routes.weeks.count == 5)
        guard case .loaded(let stamps) = await p.l04MonthlyRecap(month: "2026-12", kind: .stamps, beforeID: nil) else {
            Issue.record("recap stamps not loaded"); return
        }
        #expect(stamps.rows.count == 6)
        guard case .loaded(let october) = await p.l04MonthlyRecap(month: "2026-10", kind: .stamps, beforeID: nil) else {
            Issue.record("october not loaded"); return
        }
        #expect(october.rows.isEmpty)
        guard case .failed = await p.l04MonthlyRecap(month: "2020-01", kind: .routes, beforeID: nil) else {
            Issue.record("unknown month should fail"); return
        }
    }

    @Test func anniversaryReadsToday() async throws {
        let p = try passportProvider()
        guard case .loaded(let a) = await p.l04Anniversary(month: nil, day: nil, cursor: nil) else {
            Issue.record("anniversary not loaded"); return
        }
        #expect(a.month == 12 && a.day == 22)
        #expect(a.items.count == 2)
        guard case .empty = await p.l04Anniversary(month: 1, day: 1, cursor: nil) else { Issue.record("other day should be empty"); return }
    }

    @Test func goalsCoverStatesAndWritesSucceed() async throws {
        let p = try passportProvider()
        guard case .loaded(let goals) = await p.l04Goals() else { Issue.record("goals not loaded"); return }
        #expect(goals.count == 5)
        let states = goals.map(\.state)
        for state in [L04LiveGoalState.active, .scheduled, .ended, .achieved, .cancelled] {
            #expect(states.contains(state))
        }
        #expect(p.l04GoalPeriods().count == 3)
        #expect(p.l04GoalPending == false)
        #expect(await p.l04CancelGoal(id: "fx-goal-1") == .done)
        let period = p.l04GoalPeriods()[0]
        #expect(await p.l04CreateGoal(routes: true, target: 3, start: period.start, endExclusive: period.endExclusive) == .done)
        guard case .loaded(let after) = await p.l04Goals() else { Issue.record("goals not loaded"); return }
        #expect(after.count == 6)
        #expect(after.first { $0.id == "fx-goal-1" }?.state == .cancelled)
        #expect(await p.l04RetryGoal() == .done)
    }

    @Test func exportPreparesThenReads() async throws {
        let p = try passportProvider()
        let ranges = p.l04ExportRanges()
        #expect(ranges.count == 3)
        #expect(await p.l04PrepareExport(start: ranges[0].start, endExclusive: ranges[0].endExclusive) == .prepared(read: 0, expected: 12))
        var step = await p.l04ReadExport()
        var guardCount = 0
        while case .prepared = step, guardCount < 10 {
            step = await p.l04ReadExport()
            guardCount += 1
        }
        guard case .ready(let file) = step else { Issue.record("export not ready"); return }
        #expect(file.rows == 12)
        #expect(file.url == nil)
    }

    @Test func cityStampWritesSucceed() async throws {
        let p = try passportProvider()
        #expect(p.l04CityStampEnabled)
        guard case .created(let id) = await p.l04CityStampCreate(jpeg: Data(), caption: "测试") else { Issue.record("create"); return }
        guard case .ticket(let ticket) = await p.l04CityStampExchange(stampID: id) else { Issue.record("exchange"); return }
        #expect(ticket.serial == "NO. 0012")
        #expect(await p.l04CityStampSavePhoto(picture: ticket.picture) == .done)
    }

    /// 去走走: the cards say what the reads answered; a provider without them says nothing.
    @Test func passportCardsSayWhatTheReadsAnswered() async throws {
        #expect(L04Copy.openEvents("外滩夜行", 1).zh == "可参与：外滩夜行")
        #expect(L04Copy.openEvents("外滩夜行", 2).zh == "可参与：外滩夜行 等 2 场")
        #expect(L04Copy.routeCount(3).zh == "3 条路线")
        let p = try passportProvider()
        guard case .empty = await p.l04ActiveEvents() else { Issue.record("events"); return }
        guard case .empty = await p.l04OfficialRoutes() else { Issue.record("routes"); return }
    }

    @Test func rolesShareTheSamePassport() async throws {
        for role in CheinFixtureRole.allCases {
            let p = try passportProvider(role)
            guard case .loaded(let summary) = await p.l04Summary() else { Issue.record("summary \(role)"); return }
            #expect(summary.trips == 7)
        }
    }
}
#endif
