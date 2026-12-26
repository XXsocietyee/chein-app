import CheinRoute
import L19Games
import XCTest
@testable import Questify

/// The rows of the tools menu for a role and a state of the run, through the real session.
@MainActor final class PlayLiveToolsMenuTests: XCTestCase {
    private let scope = L19PlayScope.activity(41)
    private let core = PlaySessionScope.activity(41)
    private let leadPath = "club/lead/team-progress"

    private func rows(_ bench: PlayLiveBench, _ scope: L19PlayScope? = nil) -> [L19LiveToolID] {
        bench.live.l19Tools(scope: scope ?? self.scope).map(\.id)
    }

    /// The server's answer about the team, read as the live page's team host reads it.
    private func readTeam(_ bench: PlayLiveBench, _ json: String) async throws {
        bench.server.replies[leadPath] = .json("{\"code\":200,\"data\":\(json)}")
        let runtime = try bench.runtime(core)
        await runtime.probeLead(context: runtime.interactionContext)
        XCTAssertFalse(runtime.leadReadFailed)
    }

    private func team(leader: Int) -> String {
        "{\"exists\":true,\"status\":2,\"isLeader\":\(leader == 7),\"leaderMemberId\":\(leader),\"arrived\":1,\"total\":2,"
            + "\"members\":[{\"memberId\":7,\"nickname\":\"A\",\"arrived\":true},{\"memberId\":9,\"nickname\":\"B\",\"arrived\":false}]}"
    }

    /// The menu asks the server in the background; its answers redraw the list.
    private func waitFor(_ done: () -> Bool) async {
        for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    func testAPlayerAloneSeesNoTeamRows() async throws {
        let bench = try await playLiveBench()
        XCTAssertEqual(rows(bench), [], "nothing before the run was read")
        _ = await bench.live.l19Play(scope: scope)
        let alone = rows(bench)
        XCTAssertEqual(Array(alone.prefix(2)), [.journal, .entryCode])
        XCTAssertTrue(Set(alone).isDisjoint(with: [.team, .lead, .trail, .teamBackpack, .trade, .plans]))
        XCTAssertTrue(Set(alone).isDisjoint(with: [.treeBook, .xmasCard, .cast, .score]))
    }

    func testAMemberSeesTheTeamAndOnlyTheLeaderTheLead() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        try await readTeam(bench, team(leader: 9))
        XCTAssertTrue(rows(bench).contains(.team))
        XCTAssertFalse(rows(bench).contains(.lead))
        try await readTeam(bench, team(leader: 7))
        let leading = rows(bench).filter { [.lead, .team].contains($0) }
        XCTAssertEqual(leading, [.lead, .team])
        XCTAssertNotNil(bench.live.l19ToolPage(scope: scope, tool: .lead))
        XCTAssertNotNil(bench.live.l19ToolPage(scope: scope, tool: .team))
    }

    func testALeaderWithoutATeamYetCanStillStartIt() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        try await readTeam(bench, #"{"exists":false,"isLeader":true,"leaderMemberId":7}"#)
        XCTAssertTrue(rows(bench).contains(.lead))
        XCTAssertFalse(rows(bench).contains(.team))
    }

    func testATopicHasNoTeam() async throws {
        let bench = try await playLiveBench()
        let topic = L19PlayScope.topic(PlayLiveRun.topic)
        _ = await bench.live.l19Play(scope: topic)
        XCTAssertTrue(rows(bench, topic).contains(.journal))
        XCTAssertTrue(Set(rows(bench, topic)).isDisjoint(with: [.team, .lead, .trail]))
        XCTAssertNil(bench.live.l19ToolPage(scope: topic, tool: .team))
        XCTAssertTrue(bench.server.sent(leadPath).isEmpty)
    }

    func testTheClockRowFollowsTheClock() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        XCTAssertFalse(rows(bench).contains(.run), "the saved clock is not read yet")
        await waitFor { rows(bench).contains(.run) }
        XCTAssertEqual(rows(bench).first, .run)
        func title() -> String? { bench.live.l19Tools(scope: scope).first { $0.id == .run }?.title.en }
        XCTAssertEqual(title(), "Start the clock")
        try bench.runtime(core).startRun(now: ProcessInfo.processInfo.systemUptime)
        XCTAssertEqual(title(), "Pause this run")
    }

    func testAFinishedRunHasNoClockAndNoReminder() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        _ = await bench.live.l19Play(scope: scope)
        _ = rows(bench)
        await waitFor { !bench.server.sent("play/run-session").isEmpty }
        // The answer lands one turn later.
        for _ in 0..<20 { await Task.yield() }
        XCTAssertTrue(rows(bench).contains(.journal))
        XCTAssertTrue(Set(rows(bench)).isDisjoint(with: [.run, .reminder]))
    }

    func testAChristmasRunHasItsTreeBook() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(rest: #","look":{"style":"STARDUST","palette":"XMAS"}"#))
        _ = await bench.live.l19Play(scope: scope)
        XCTAssertTrue(rows(bench).contains(.treeBook))
        XCTAssertFalse(rows(bench).contains(.xmasCard), "the hunt is not finished")
    }

    func testTheMenuOfTheMemberBeforeIsGone() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        try await readTeam(bench, team(leader: 7))
        XCTAssertTrue(rows(bench).contains(.lead))

        await bench.session.logout()
        XCTAssertEqual(rows(bench), [])
        for tool in L19LiveToolID.allCases {
            XCTAssertNil(bench.live.l19ToolPage(scope: scope, tool: tool), tool.rawValue)
        }
        bench.server.member = 8
        try await bench.signIn()
        XCTAssertEqual(rows(bench), [], "their run was not read yet")
        _ = await bench.live.l19Play(scope: scope)
        XCTAssertTrue(rows(bench).contains(.journal))
        XCTAssertTrue(Set(rows(bench)).isDisjoint(with: [.lead, .team]))
    }
}
