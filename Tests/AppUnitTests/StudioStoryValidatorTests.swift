import XCTest
@testable import Questify

/// Synthetic graphs and drafts only. No bundled story text or answers.
final class StudioStoryValidatorTests: XCTestCase {
    private typealias Graph = StudioAuthoringGraph
    private typealias Node = StudioAuthoringGraph.Node
    private typealias Edge = StudioAuthoringGraph.Edge
    private typealias Station = StudioStationPlan.Station
    private typealias Code = StudioValidationIssue.Code

    private func end(_ id: String = "end") -> Node { Node(id: id, kind: .ending) }

    private func edges(_ pairs: [(String, String)]) -> [Edge] { pairs.map { Edge(from: $0.0, to: $0.1) } }

    private func codes(_ report: StudioValidationReport, at id: String) -> Set<Code> {
        Set(report.issues.filter { $0.target.id == id }.map(\.code))
    }

    // MARK: Graph

    func testBranchingGraphWithSharedRequiredSceneIsPublishable() throws {
        let graph = Graph(start: "a", nodes: [
            Node(id: "a", required: true), Node(id: "b"), Node(id: "c"),
            Node(id: "d", required: true), end()
        ], edges: edges([("a", "b"), ("a", "c"), ("b", "d"), ("c", "d"), ("d", "end")]))
        let simulation = StudioTrialSimulation(graph: graph)
        XCTAssertEqual(simulation.report.issues, [])
        XCTAssertEqual(simulation.runs.map(\.nodes), [["a", "b", "d", "end"], ["a", "c", "d", "end"]])
        XCTAssertTrue(simulation.publishable)
        XCTAssertEqual(try simulation.markPublishable(version: 3), 3)
    }

    func testUnreachableDeadEndAndMissingEndingPointAtTheirNodes() {
        let graph = Graph(start: "a", nodes: [Node(id: "a"), Node(id: "b"), Node(id: "orphan"), end()],
                          edges: edges([("a", "b"), ("orphan", "end")]))
        let report = StudioStoryValidator.validate(graph)
        XCTAssertEqual(codes(report, at: "orphan"), [.unreachable])
        XCTAssertEqual(codes(report, at: "end"), [.unreachable])
        XCTAssertEqual(codes(report, at: "b"), [.deadEnd])
        XCTAssertEqual(codes(report, at: "a"), [.noEnding])
        XCTAssertFalse(report.publishable)
    }

    func testCycleWithoutExitIsTrapped() {
        let graph = Graph(start: "a", nodes: [Node(id: "a"), Node(id: "b"), Node(id: "c"), end()],
                          edges: edges([("a", "b"), ("b", "c"), ("c", "b"), ("a", "end")]))
        let report = StudioStoryValidator.validate(graph)
        XCTAssertEqual(report.issues.map(\.code), [.trappedCycle])
        XCTAssertEqual(report.issues.first?.target, .node("b"))
    }

    func testLoopExitConditionMustBeGrantableInsideTheLoop() throws {
        let open = Graph(start: "a", nodes: [Node(id: "a"), Node(id: "b"), Node(id: "c", grants: ["key"]), end()],
                         edges: edges([("a", "b"), ("b", "c"), ("c", "b")]) + [Edge(from: "c", to: "end", condition: "key")])
        let passing = StudioTrialSimulation(graph: open)
        XCTAssertEqual(passing.report.issues, [])
        XCTAssertTrue(passing.publishable)

        var closed = open
        closed.nodes[2] = Node(id: "c")
        let report = StudioStoryValidator.validate(closed)
        XCTAssertEqual(codes(report, at: "c"), [.conditionNeverMet])
        XCTAssertEqual(codes(report, at: "b"), [.trappedCycle])
        XCTAssertEqual(codes(report, at: "end"), [.unreachable])
        XCTAssertThrowsError(try StudioTrialSimulation(graph: closed).markPublishable(version: 1))
    }

    func testBranchThatSkipsRequiredSceneNamesTheBypassedNode() {
        let graph = Graph(start: "a", nodes: [Node(id: "a"), Node(id: "gate", required: true), end()],
                          edges: edges([("a", "gate"), ("gate", "end"), ("a", "end")]))
        let report = StudioStoryValidator.validate(graph)
        XCTAssertEqual(report.issues, [StudioValidationIssue(code: .requiredSkipped, target: .node("gate"), related: "end")])
    }

    // MARK: Dependencies

    func testItemUsedBeforeAnyPathGrantsIt() {
        let graph = Graph(start: "a", nodes: [Node(id: "a"), Node(id: "b", requires: ["key"]),
                                              Node(id: "c", grants: ["key"]), end()],
                          edges: edges([("a", "b"), ("b", "c"), ("c", "end")]))
        let report = StudioStoryValidator.validate(graph)
        XCTAssertEqual(report.issues, [StudioValidationIssue(code: .neverGranted, target: .node("b"), token: "key")])
    }

    func testEvidenceShownOnOneBranchOnlyIsMissingOnTheOther() {
        let graph = Graph(start: "a", nodes: [
            Node(id: "a"), Node(id: "left", grants: ["clue"]), Node(id: "right"),
            Node(id: "reveal", requires: ["clue"]), end()
        ], edges: edges([("a", "left"), ("a", "right"), ("left", "reveal"), ("right", "reveal"), ("reveal", "end")]))
        let simulation = StudioTrialSimulation(graph: graph)
        XCTAssertEqual(simulation.report.issues,
                       [StudioValidationIssue(code: .missingOnPath, target: .node("reveal"), token: "clue")])
        XCTAssertEqual(simulation.runs.filter { !$0.completed }.map(\.stoppedAt), ["reveal"])
        XCTAssertFalse(simulation.publishable)
    }

    func testConsumedItemNeededAgainUnlessRegranted() {
        var graph = Graph(start: "a", nodes: [
            Node(id: "a", grants: ["key"]), Node(id: "door", requires: ["key"], consumes: ["key"]),
            Node(id: "mid"), Node(id: "vault", requires: ["key"]), end()
        ], edges: edges([("a", "door"), ("door", "mid"), ("mid", "vault"), ("vault", "end")]))
        XCTAssertEqual(StudioStoryValidator.validate(graph).issues,
                       [StudioValidationIssue(code: .consumedReused, target: .node("vault"), token: "key")])
        graph.nodes[2] = Node(id: "mid", grants: ["key"])
        XCTAssertEqual(StudioStoryValidator.validate(graph).issues, [])
    }

    // MARK: Route feasibility

    private func station(_ id: String, planned: Int? = nil, sampled: Int? = nil) -> Station {
        Station(id: id, hasObject: true, hasPhoto: true, opens: 8 * 60, closes: 20 * 60,
                dwellMinutes: 15, plannedWalkMinutes: planned, sampledWalkMinutes: sampled)
    }

    func testWalkingTimeMustStayWithinTwentyPercentOfSamples() {
        let graph = Graph(start: "end", nodes: [end()], edges: [])
        let near = StudioStationPlan(startMinute: 9 * 60, stations: [
            station("s1"), station("s2", planned: 10, sampled: 11), station("s3", planned: 10, sampled: 13)
        ])
        XCTAssertEqual(StudioStoryValidator.validate(graph, stations: [near]).issues, [])

        var far = near
        far.stations[2].sampledWalkMinutes = 16
        let report = StudioStoryValidator.validate(graph, stations: [far])
        XCTAssertEqual(report.issues.map(\.code), [.walkDeviation])
        XCTAssertEqual(report.issues.first?.target, .station("s3"))

        var unsampled = near
        unsampled.stations[1].sampledWalkMinutes = nil
        XCTAssertEqual(StudioStoryValidator.validate(graph, stations: [unsampled]).issues,
                       [StudioValidationIssue(code: .walkUnsampled, target: .station("s2"))])
    }

    func testStationNeedsRecordsOrAnArchiveAlternative() {
        let graph = Graph(start: "end", nodes: [end()], edges: [])
        var bare = station("s1")
        bare.hasPhoto = false
        bare.opens = nil
        let report = StudioStoryValidator.validate(graph, stations: [StudioStationPlan(startMinute: 540, stations: [bare])])
        XCTAssertEqual(report.issues,
                       [StudioValidationIssue(code: .stationRecordMissing, target: .station("s1"), token: "photo,hours")])
        bare.archiveAlternative = true
        XCTAssertEqual(StudioStoryValidator.validate(graph, stations: [StudioStationPlan(startMinute: 540, stations: [bare])]).issues, [])
    }

    func testStationClosedAtPlannedArrivalBlocksWithoutArchive() {
        let graph = Graph(start: "end", nodes: [end()], edges: [])
        var late = station("s2", planned: 20, sampled: 20)
        late.closes = 9 * 60 + 30
        let plan = StudioStationPlan(startMinute: 9 * 60, stations: [station("s1"), late])
        let report = StudioStoryValidator.validate(graph, stations: [plan])
        XCTAssertEqual(report.issues.map(\.code), [.stationClosed])
        XCTAssertEqual(report.issues.first?.target, .station("s2"))
        XCTAssertFalse(report.publishable)

        var fallback = plan
        fallback.stations[1].archiveAlternative = true
        let softened = StudioStoryValidator.validate(graph, stations: [fallback])
        XCTAssertEqual(softened.issues.map(\.severity), [.warning])
        XCTAssertTrue(softened.publishable)

        var unknown = plan
        unknown.startMinute = nil
        XCTAssertEqual(StudioStoryValidator.validate(graph, stations: [unknown]).issues,
                       [StudioValidationIssue(code: .startTimeMissing, target: .station("s1"))])
    }

    func testEveryIssuePointsAtAKnownNodeOrStation() throws {
        let graph = Graph(start: "a", nodes: [
            Node(id: "a"), Node(id: "a"), Node(id: "b", requires: ["x"]), Node(id: "lost"),
            Node(id: "c", required: true), end()
        ], edges: edges([("a", "b"), ("b", "c"), ("c", "end"), ("a", "end"), ("ghost", "c"), ("b", "ghost")]))
        var bad = station("s2")
        bad.hasObject = false
        let plan = StudioStationPlan(startMinute: nil, stations: [station("s1"), bad, bad])
        let simulation = StudioTrialSimulation(graph: graph, stations: [plan])
        let nodes = Set(graph.nodes.map(\.id)), stations = Set(plan.stations.map(\.id))
        XCTAssertGreaterThan(simulation.report.issues.count, 5)
        for issue in simulation.report.issues {
            switch issue.target {
            case .node(let id): XCTAssertTrue(nodes.contains(id), "\(issue.code) → \(id)")
            case .station(let id): XCTAssertTrue(stations.contains(id), "\(issue.code) → \(id)")
            }
        }
        XCTAssertThrowsError(try simulation.markPublishable(version: 2)) { error in
            XCTAssertEqual(error as? StudioTrialSimulation.Refusal, .blocked(simulation.report.blockers))
        }
    }

    // MARK: Studio drafts

    private typealias Scene = StudioStory.Scene

    private func scene(_ route: StudioStory.Route = .both, game: StudioStory.Game = .quiz) -> Scene {
        Scene(game: game, prompt: "剧情", items: "甲\n乙", payoff: "回应", route: route)
    }

    private func site() -> Scene {
        Scene(game: .field, prompt: "剧情", items: "site", payoff: "回应", clueA: "临江 北门广场", clueB: "门楣上的数字\n答案：3")
    }

    func testValidForkDraftWithEchoProjectsToPublishableGraph() throws {
        let fork = scene(game: .fork)
        var echo = scene()
        echo.echo = .init(source: fork.id, first: "左侧回应", second: "右侧回应")
        let story = StudioStory(title: "校验", style: .paper, scenes: [fork, scene(.first), scene(.second), echo])
        XCTAssertNil(story.issue)
        let graph = StudioAuthoringGraph(story: story)
        XCTAssertTrue(graph.nodes.contains { $0.requires == [StudioAuthoringGraph.forkToken(fork.id)] })
        let simulation = StudioTrialSimulation(story: story)
        XCTAssertEqual(simulation.report.issues, [])
        XCTAssertEqual(simulation.runs.count, 2)
        XCTAssertTrue(simulation.publishable)
        XCTAssertEqual(StudioAuthoringGraph.sceneNumber(echo.id.uuidString, in: story), 4)
        XCTAssertEqual(StudioAuthoringGraph.sceneNumber(StudioAuthoringGraph.endingID, in: story), 0)
    }

    func testRouteSurveyFeedsStationChecksForSiteScenes() throws {
        let first = site(), last = site()
        let story = StudioStory(title: "校验", style: .paper, scenes: [first, scene(), last])
        XCTAssertNil(story.issue)
        var record = try StudioRouteSurveyRecord(story)
        record.start = "0930"
        var stop = StudioRouteSurveyRecord.Sample()
        stop.minutes = "10"
        stop.opens = "0900"
        stop.closes = "1800"
        stop.checks = [.evidence: .yes, .fallback: .yes]
        var walk = StudioRouteSurveyRecord.Sample()
        walk.estimate = .init(seconds: 600, distance: 800)
        walk.minutes = "11"
        walk.measuredAt = Date()
        record.samples = ["1": stop, "2": StudioRouteSurveyRecord.Sample(minutes: "5"), "1-3": walk, "3": stop]

        let plans = StudioStationPlan.plans(for: story, record: record)
        XCTAssertEqual(plans.count, 1)
        XCTAssertEqual(plans.first?.stations.map(\.id), [first.id.uuidString, last.id.uuidString])
        XCTAssertEqual(plans.first?.stations.last?.leadMinutes, 5)
        XCTAssertEqual(plans.first?.stations.last?.plannedWalkMinutes, 10)
        XCTAssertEqual(plans.first?.stations.last?.sampledWalkMinutes, 11)
        XCTAssertEqual(StudioTrialSimulation(story: story, record: record).report.issues, [])

        record.samples["1-3"]?.minutes = "20"
        let slow = StudioTrialSimulation(story: story, record: record)
        XCTAssertEqual(slow.report.issues.map(\.code), [.walkDeviation])
        XCTAssertEqual(slow.report.issues.first.map { StudioAuthoringGraph.sceneNumber($0.target.id, in: story) }, 3)
        XCTAssertFalse(slow.publishable)
    }

    func testLocalBlockersFoldIntoThePreviewReportContract() throws {
        let story = StudioStory(title: "校验", style: .paper, scenes: [site(), scene()])
        let route = try XCTUnwrap(StudioRehearsalPlan(story: story).routes.first)
        let server = StudioRemoteReport(playable: true, issues: [],
                                        paths: [.init(route: route.id, scenes: route.numbers)])
        XCTAssertTrue(server.matches(story))
        XCTAssertTrue(server.applyingLocalChecks(StudioValidationReport(issues: []), for: story).playable)

        let blocker = StudioValidationIssue(code: .stationRecordMissing, target: .station(story.scenes[0].id.uuidString))
        let warning = StudioValidationIssue(code: .stationClosed, target: .station(story.scenes[0].id.uuidString), severity: .warning)
        let merged = server.applyingLocalChecks(StudioValidationReport(issues: [blocker, warning]), for: story)
        XCTAssertFalse(merged.playable)
        XCTAssertTrue(merged.paths.isEmpty)
        XCTAssertEqual(merged.issues.map(\.scene), [1])
        XCTAssertEqual(merged.issues.map(\.code), ["LOCAL_STATION_RECORD_MISSING"])
        XCTAssertTrue(merged.matches(story))
    }
}
