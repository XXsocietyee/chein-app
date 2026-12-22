import XCTest
@testable import Questify

/// Pure state mapping for the roam-walk / play-session Live Activity. No ActivityKit request is made here.
@MainActor final class QuestLiveActivityMappingTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func content(_ update: QuestLiveActivityUpdate) -> QuestLiveActivityContent? {
        switch update {
        case .show(_, let content): return content
        case .end(_, _, let last): return last
        }
    }

    // MARK: Roam

    func testActiveRoamShowsDistancePlacesAndRunningTimer() {
        let update = QuestLiveActivityMapping.roam(phase: .active, hasRecord: true, distanceMeters: 1234.6, placesRevealed: 3,
                                                   elapsedSeconds: 125, now: now, previous: nil)
        guard case .show(let descriptor, let state) = update else { return XCTFail("expected show, got \(update)") }
        XCTAssertEqual(descriptor, QuestLiveActivityDescriptor(kind: .roam, key: QuestLiveActivityMapping.roamKey, title: nil))
        XCTAssertEqual(state.status, .active)
        XCTAssertEqual(state.distanceMeters, 1235)
        XCTAssertEqual(state.placesRevealed, 3)
        XCTAssertEqual(state.elapsedSeconds, 125)
        XCTAssertEqual(state.runningSince, now.addingTimeInterval(-125))
        XCTAssertNotNil(state.timerInterval)
        XCTAssertNil(state.stopName); XCTAssertNil(state.cluesTotal)
    }

    func testBackgroundRoamKeepsPreviousTimerAnchor() {
        let since = now.addingTimeInterval(-600)
        let previous = QuestLiveActivityContent(status: .active, elapsedSeconds: 300, runningSince: since, distanceMeters: 400, placesRevealed: 1)
        let update = QuestLiveActivityMapping.roam(phase: .active, hasRecord: true, distanceMeters: 520, placesRevealed: 2,
                                                   elapsedSeconds: nil, now: now, previous: previous)
        let state = content(update)
        XCTAssertEqual(state?.runningSince, since)
        XCTAssertEqual(state?.elapsedSeconds, 600)
        XCTAssertEqual(state?.distanceMeters, 520)
    }

    func testPausedRoamFreezesTimer() {
        let previous = QuestLiveActivityContent(status: .active, elapsedSeconds: 60, runningSince: now.addingTimeInterval(-90))
        for phase in [RoamLivePhase.paused, .recoveryRequired, .recovering, .finishing] {
            let update = QuestLiveActivityMapping.roam(phase: phase, hasRecord: true, distanceMeters: 10, placesRevealed: 0,
                                                       elapsedSeconds: nil, now: now, previous: previous)
            guard case .show(_, let state) = update else { return XCTFail("\(phase) should keep the activity") }
            XCTAssertEqual(state.status, .paused)
            XCTAssertNil(state.runningSince)
            XCTAssertNil(state.timerInterval)
            XCTAssertEqual(state.elapsedSeconds, 90)
        }
    }

    func testFinishedRoamEndsWithLastValuesAfterRecordClears() {
        let previous = QuestLiveActivityContent(status: .active, elapsedSeconds: 30, runningSince: now.addingTimeInterval(-42),
                                                distanceMeters: 880, placesRevealed: 4)
        let update = QuestLiveActivityMapping.roam(phase: .finished, hasRecord: false, distanceMeters: nil, placesRevealed: nil,
                                                   elapsedSeconds: nil, now: now, previous: previous)
        guard case .end(let kind, let key, let last?) = update else { return XCTFail("expected end with final values") }
        XCTAssertEqual(kind, .roam); XCTAssertEqual(key, QuestLiveActivityMapping.roamKey)
        XCTAssertEqual(last.status, .finished)
        XCTAssertEqual(last.distanceMeters, 880)
        XCTAssertEqual(last.placesRevealed, 4)
        XCTAssertEqual(last.elapsedSeconds, 42)
        XCTAssertNil(last.runningSince)
    }

    func testRoamWithoutWalkEndsImmediately() {
        for phase in [RoamLivePhase.ready, .acquiring, .unavailable, .locationDenied] {
            XCTAssertEqual(QuestLiveActivityMapping.roam(phase: phase, hasRecord: false, distanceMeters: nil, placesRevealed: nil,
                                                         elapsedSeconds: nil, now: now, previous: nil),
                           .end(.roam, key: QuestLiveActivityMapping.roamKey, last: nil))
        }
        XCTAssertEqual(QuestLiveActivityMapping.roam(phase: .active, hasRecord: false, distanceMeters: 5, placesRevealed: 0,
                                                     elapsedSeconds: 1, now: now, previous: nil),
                       .end(.roam, key: QuestLiveActivityMapping.roamKey, last: nil))
    }

    func testRoamRejectsNonFiniteDistance() {
        let previous = QuestLiveActivityContent(status: .active, distanceMeters: 77)
        let state = content(QuestLiveActivityMapping.roam(phase: .active, hasRecord: true, distanceMeters: .nan, placesRevealed: -2,
                                                          elapsedSeconds: 0, now: now, previous: previous))
        XCTAssertEqual(state?.distanceMeters, 77)
        XCTAssertEqual(state?.placesRevealed, 0)
    }

    // MARK: Play

    private func snapshot(_ json: String) throws -> PlaySnapshot {
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8))
        return try PlaySnapshot(scope: .activity(41), result: result)
    }
    private let activeRoute = """
    {"topicId":7,"topicName":" Old Town ","mode":1,"playable":true,"registered":true,"total":3,"doneCount":1,
     "nodes":[{"nodeId":11,"name":"Gate","done":true},{"nodeId":12,"name":"Bell Tower","done":false},
              {"nodeId":13,"name":"Well","done":false,"locked":true}]}
    """

    func testActivePlayShowsCurrentStopCluesAndTimer() throws {
        let update = QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(activeRoute), clockPhase: .running,
                                                   elapsedSeconds: 75, now: now)
        guard case .show(let descriptor, let state) = update else { return XCTFail("expected show, got \(update)") }
        XCTAssertEqual(descriptor, QuestLiveActivityDescriptor(kind: .play, key: "play:a", title: "Old Town"))
        XCTAssertEqual(state.status, .active)
        XCTAssertEqual(state.stopName, "Bell Tower")
        XCTAssertEqual(state.stopIndex, 2)
        XCTAssertEqual(state.stopCount, 3)
        XCTAssertEqual(state.cluesSolved, 1)
        XCTAssertEqual(state.cluesTotal, 3)
        XCTAssertEqual(state.elapsedSeconds, 75)
        XCTAssertEqual(state.runningSince, now.addingTimeInterval(-75))
        XCTAssertNil(state.distanceMeters)
    }

    func testUntimedPlayShowsNoTimer() throws {
        let state = content(QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(activeRoute), clockPhase: .idle,
                                                          elapsedSeconds: 0, now: now))
        XCTAssertEqual(state?.status, .active)
        XCTAssertNil(state?.elapsedSeconds)
        XCTAssertNil(state?.timerInterval)
    }

    func testPausedPlayFreezesTimer() throws {
        let state = content(QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(activeRoute), clockPhase: .paused,
                                                          elapsedSeconds: 300, now: now))
        XCTAssertEqual(state?.status, .paused)
        XCTAssertEqual(state?.elapsedSeconds, 300)
        XCTAssertNil(state?.runningSince)
    }

    func testCompletedPlayEndsWithFinalProgress() throws {
        let done = """
        {"topicId":7,"topicName":"Old Town","mode":1,"playable":true,"registered":true,"total":2,"doneCount":2,
         "nodes":[{"nodeId":11,"name":"Gate","done":true},{"nodeId":12,"name":"Bell Tower","done":true}]}
        """
        let update = QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(done), clockPhase: .idle, elapsedSeconds: 0, now: now)
        guard case .end(.play, let key, let last?) = update else { return XCTFail("expected end with final values, got \(update)") }
        XCTAssertEqual(key, "play:a")
        XCTAssertEqual(last.status, .finished)
        XCTAssertEqual(last.cluesSolved, 2); XCTAssertEqual(last.cluesTotal, 2)
        XCTAssertNil(last.stopName); XCTAssertNil(last.stopIndex)
    }

    func testEndedRunEndsActivity() throws {
        let update = QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(activeRoute), clockPhase: .ended,
                                                   elapsedSeconds: 900, now: now)
        guard case .end(.play, let key, let last?) = update else { return XCTFail("expected end, got \(update)") }
        XCTAssertEqual(key, "play:a")
        XCTAssertEqual(last.elapsedSeconds, 900)
        XCTAssertNil(last.runningSince)
    }

    func testMissingOrUnavailablePlayEndsImmediately() throws {
        XCTAssertEqual(QuestLiveActivityMapping.play(key: "play:a", snapshot: nil, clockPhase: .running, elapsedSeconds: 5, now: now),
                       .end(.play, key: "play:a", last: nil))
        let unregistered = """
        {"topicId":7,"mode":1,"playable":true,"registered":false,"nodes":[{"nodeId":11,"name":"Gate","done":false}]}
        """
        XCTAssertEqual(QuestLiveActivityMapping.play(key: "play:a", snapshot: try snapshot(unregistered), clockPhase: .idle,
                                                     elapsedSeconds: 0, now: now),
                       .end(.play, key: "play:a", last: nil))
    }

    // MARK: Shared content

    func testContentRoundTripsThroughCodable() throws {
        let state = QuestLiveActivityContent(status: .paused, elapsedSeconds: 61, runningSince: nil, stopName: "Gate",
                                             stopIndex: 1, stopCount: 4, cluesSolved: 0, cluesTotal: 4)
        let decoded = try JSONDecoder().decode(QuestLiveActivityContent.self, from: try JSONEncoder().encode(state))
        XCTAssertEqual(decoded, state)
    }

    func testDisplayText() {
        XCTAssertEqual(QuestLiveActivityText.distance(nil), "—")
        XCTAssertEqual(QuestLiveActivityText.distance(850), "850 m")
        XCTAssertEqual(QuestLiveActivityText.distance(1000), "1.0 km")
        XCTAssertEqual(QuestLiveActivityText.distance(1249), "1.2 km")
        XCTAssertEqual(QuestLiveActivityText.elapsed(75), "01:15")
        XCTAssertEqual(QuestLiveActivityText.elapsed(3_725), "1:02:05")
        XCTAssertEqual(QuestLiveActivityText.fraction(5, 3), "3/3")
        XCTAssertEqual(QuestLiveActivityText.fraction(1, 0), "—")
    }

    // MARK: Publisher wiring

    private final class Recorder: QuestLiveActivityPublishing {
        var updates: [QuestLiveActivityUpdate] = []
        func publish(_ update: QuestLiveActivityUpdate) { updates.append(update) }
    }

    private final class MemoryStorage: RoamHistoryDataStoring {
        var data: [String: Data] = [:]
        func read(key: String) throws -> Data? { data[key] }
        func write(_ value: Data, key: String) throws { data[key] = value }
    }

    func testRoamControllerPublishesEndWhenInvalidated() {
        let controller = RoamLiveSessionController(journal: RoamLiveJournal(storage: MemoryStorage()))
        let recorder = Recorder()
        controller.liveActivity = recorder
        controller.invalidate()
        XCTAssertEqual(recorder.updates.last, .end(.roam, key: QuestLiveActivityMapping.roamKey, last: nil))
    }
}

/// ui-1 live-activity: one Live Activity per run, the team line, 20 minutes after the end, the stale time, and
/// content stored by an older build. Pure policy and Codable only; no ActivityKit request is made here.
@MainActor final class QuestLiveActivityRunPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private typealias Policy = QuestLiveActivityPolicy

    private func member(_ id: Int, _ status: PlayPlayerTeamMember.Status) -> PlayPlayerTeamMember {
        PlayPlayerTeamMember(id: id, displayName: nil, roleCode: nil, status: status)
    }

    // MARK: Team

    func testTeamLineNeedsBothValues() {
        XCTAssertNil(QuestLiveActivityContent(status: .active).team)
        XCTAssertNil(QuestLiveActivityContent(status: .active, teamArrived: 2).team)
        XCTAssertNil(QuestLiveActivityContent(status: .active, teamSize: 4).team)
        XCTAssertNil(QuestLiveActivityContent(status: .active, teamArrived: 1, teamSize: 0).team)
        let known = QuestLiveActivityContent(status: .active, teamArrived: 2, teamSize: 4)
        XCTAssertEqual(known.team?.arrived, 2); XCTAssertEqual(known.team?.size, 4)
        XCTAssertEqual(QuestLiveActivityText.team(known), "2/4")
        XCTAssertEqual(QuestLiveActivityText.team(QuestLiveActivityContent(status: .active, teamArrived: 9, teamSize: 4)), "4/4")
        XCTAssertNil(QuestLiveActivityText.team(QuestLiveActivityContent(status: .active)))
    }

    func testTeamMappingWithAndWithoutATeam() {
        XCTAssertNil(Policy.team(nil))
        XCTAssertNil(Policy.team([]))
        XCTAssertNil(Policy.team([member(1, .completed)]), "a solo player shows no team line")
        let team = Policy.team([member(1, .completed), member(2, .inProgress), member(3, .submitted), member(4, .fallbackCompleted)])
        XCTAssertEqual(team?.arrived, 3); XCTAssertEqual(team?.size, 4)
        let none = Policy.team([member(1, .joined), member(2, .assigned)])
        XCTAssertEqual(none?.arrived, 0); XCTAssertEqual(none?.size, 2)
    }

    private func lead(_ json: String) throws -> PlayLeadProgress {
        try PlayLeadProgress(JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)))
    }

    /// The new team panel's source (#757): the server's arrived / total first, else counted from the members.
    func testTeamMappingFromTheLeadProgress() throws {
        XCTAssertNil(Policy.team(lead: nil))
        XCTAssertNil(Policy.team(lead: try lead(#"{"exists":false}"#)))
        XCTAssertNil(Policy.team(lead: try lead(#"{"exists":true,"members":[]}"#)))
        XCTAssertNil(Policy.team(lead: try lead(#"{"exists":true,"members":[{"memberId":1,"arrived":true}]}"#)), "solo")
        let counted = Policy.team(lead: try lead(#"{"exists":true,"members":[{"memberId":1,"arrived":true},{"memberId":2},{"memberId":3,"arrived":true}]}"#))
        XCTAssertEqual(counted?.arrived, 2); XCTAssertEqual(counted?.size, 3)
        let server = Policy.team(lead: try lead(#"{"exists":true,"arrived":7,"total":12,"members":[{"memberId":1,"arrived":true},{"memberId":2}]}"#))
        XCTAssertEqual(server?.arrived, 7); XCTAssertEqual(server?.size, 12)
    }

    func testTeamLineOverloadKeepsTheSameRule() {
        XCTAssertNil(Policy.team(arrived: 1, size: 1))
        XCTAssertNil(Policy.team(arrived: 0, size: 0))
        XCTAssertEqual(Policy.team(arrived: 9, size: 4)?.arrived, 4)
        XCTAssertEqual(Policy.team(arrived: -2, size: 4)?.arrived, 0)
        XCTAssertEqual(Policy.team(arrived: 2, size: 4)?.size, 4)
    }

    func testCompactLeadingStopNeedsIndexAndCount() {
        XCTAssertEqual(QuestLiveActivityText.stop(QuestLiveActivityContent(status: .active, stopIndex: 3, stopCount: 8)), "3/8")
        XCTAssertNil(QuestLiveActivityText.stop(QuestLiveActivityContent(status: .active, stopIndex: 3)))
        XCTAssertNil(QuestLiveActivityText.stop(QuestLiveActivityContent(status: .active, stopCount: 8)))
    }

    // MARK: One activity at a time

    /// Replays what `QuestLiveActivityCenter.show` does with the policy and checks that a run never shares the screen.
    func testOneActivityAtATimeDuringARun() {
        var running: Set<QuestLiveActivityKind> = []
        func show(_ kind: QuestLiveActivityKind) {
            guard Policy.mayShow(kind, running: running) else { return }
            running.subtract(Policy.displaced(by: kind, running: running))
            running.insert(kind)
        }
        show(.event); show(.story)
        XCTAssertEqual(running, [.event, .story], "outside a run nothing changes")
        XCTAssertTrue(Policy.allowsOtherCards(running: running))
        show(.play)
        XCTAssertEqual(running, [.play], "a starting run ends the countdown and the story card")
        XCTAssertFalse(Policy.allowsOtherCards(running: running), "no team, plan or Monopoly card during a run")
        show(.event); show(.story); show(.roam)
        XCTAssertEqual(running, [.play], "nothing else starts while the run is up")
        running.remove(.play)
        show(.roam)
        XCTAssertEqual(running, [.roam])
        show(.story); show(.event)
        XCTAssertEqual(running, [.roam])
        show(.play)
        XCTAssertEqual(running, [.play], "a play run takes the card from a roam walk")
    }

    func testOnlyARunDisplacesOthers() {
        XCTAssertEqual(Policy.displaced(by: .story, running: [.event]), [])
        XCTAssertEqual(Policy.displaced(by: .event, running: [.story]), [])
        XCTAssertEqual(Policy.displaced(by: .roam, running: [.play]), [], "a refused roam walk ends nothing")
        XCTAssertEqual(Policy.displaced(by: .play, running: [.play, .event]), [.event])
        XCTAssertEqual(Policy.run(among: [.roam, .play]), .play)
        XCTAssertNil(Policy.run(among: [.story, .event]))
    }

    // MARK: Times

    func testFinalCardStaysTwentyMinutes() {
        XCTAssertEqual(Policy.finalCardLifetime, 20 * 60)
        XCTAssertEqual(Policy.dismissal(endedAt: now), now.addingTimeInterval(1200))
    }

    func testRunningCardGoesStaleAfterSevenAndAHalfHours() {
        let started = now.addingTimeInterval(-60)
        let running = QuestLiveActivityContent(status: .active, elapsedSeconds: 60, runningSince: started)
        XCTAssertEqual(Policy.staleDate(kind: .play, startedAt: started, content: running), started.addingTimeInterval(27_000))
        XCTAssertEqual(Policy.staleDate(kind: .roam, startedAt: started, content: running), started.addingTimeInterval(27_000))
        XCTAssertLessThan(Policy.runStaleAfter, 8 * 60 * 60, "before the system's eight-hour limit")
        XCTAssertNil(Policy.staleDate(kind: .play, startedAt: started, content: QuestLiveActivityContent(status: .finished)))
        XCTAssertNil(Policy.staleDate(kind: .story, startedAt: started, content: running))
        let event = QuestLiveActivityContent(status: .active, startsAt: now.addingTimeInterval(600))
        XCTAssertEqual(Policy.staleDate(kind: .event, startedAt: started, content: event), now.addingTimeInterval(600))
    }

    /// After a relaunch the old run card is ended (`endOrphanedActivities`); the card requested when the run resumes
    /// counts its own 7.5 h from that request, not from the first card.
    func testNewRequestAfterRelaunchGetsItsOwnStaleDate() {
        let firstCard = now.addingTimeInterval(-5 * 3600)
        let running = QuestLiveActivityContent(status: .active, elapsedSeconds: 5 * 3600, runningSince: firstCard)
        let first = Policy.staleDate(kind: .play, startedAt: firstCard, content: running)
        let resumed = Policy.staleDate(kind: .play, startedAt: now, content: running)
        XCTAssertEqual(first, firstCard.addingTimeInterval(27_000))
        XCTAssertEqual(resumed, now.addingTimeInterval(27_000))
        XCTAssertNotEqual(first, resumed)
    }

    // MARK: Decoding

    func testContentStoredWithoutTeamFieldsStillDecodes() throws {
        let old = Data(#"{"status":"active","elapsedSeconds":30,"stopIndex":2,"stopCount":5,"arrived":true}"#.utf8)
        let state = try JSONDecoder().decode(QuestLiveActivityContent.self, from: old)
        XCTAssertNil(state.teamArrived); XCTAssertNil(state.teamSize); XCTAssertNil(state.team)
        XCTAssertEqual(state.stopIndex, 2); XCTAssertEqual(state.arrived, true)
        let current = QuestLiveActivityContent(status: .paused, elapsedSeconds: 5, teamArrived: 1, teamSize: 3)
        XCTAssertEqual(try JSONDecoder().decode(QuestLiveActivityContent.self, from: JSONEncoder().encode(current)), current)
    }
}
