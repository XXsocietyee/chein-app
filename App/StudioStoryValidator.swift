import Foundation

/// Authoring-only graph for pre-publish checks. It holds ids and dependency tokens only:
/// never prompts, answers, place names or coordinates.
struct StudioAuthoringGraph: Equatable {
    struct Node: Equatable {
        enum Kind: Equatable { case scene, ending }
        let id: String
        var kind: Kind = .scene
        /// Every complete path must pass through a required node.
        var required = false
        /// Items or evidence the player holds after finishing this node.
        var grants: Set<String> = []
        /// Items or evidence that must already be held on entry.
        var requires: Set<String> = []
        /// Items used up by this node. A consumed token is an item, not evidence.
        var consumes: Set<String> = []
    }

    struct Edge: Equatable {
        let from: String
        let to: String
        /// A token the player must hold to take this edge. nil means the edge is always open.
        var condition: String? = nil
    }

    var start: String
    var nodes: [Node]
    var edges: [Edge]
}

/// One ordered walking route. Times are minutes after midnight; durations are minutes.
struct StudioStationPlan: Equatable {
    struct Station: Equatable {
        let id: String
        /// The graph node played at this station, if any.
        var node: String? = nil
        var hasObject = false
        var hasPhoto = false
        var opens: Int? = nil
        var closes: Int? = nil
        var archiveAlternative = false
        /// Non-walking time spent since the previous station (other scenes), before arrival.
        var leadMinutes = 0
        var dwellMinutes = 0
        /// Walk from the previous station. Ignored for the first station.
        var plannedWalkMinutes: Int? = nil
        var sampledWalkMinutes: Int? = nil

        var hasHours: Bool {
            guard let opens, let closes else { return false }
            return opens >= 0 && closes <= 1440 && opens < closes
        }
    }

    var startMinute: Int? = nil
    var stations: [Station]
}

struct StudioValidationIssue: Hashable {
    enum Severity: Hashable { case blocker, warning }
    enum Code: String, Hashable, CaseIterable {
        case duplicateNode = "LOCAL_DUPLICATE_NODE"
        case unknownNode = "LOCAL_UNKNOWN_NODE"
        case unreachable = "LOCAL_UNREACHABLE"
        case deadEnd = "LOCAL_DEAD_END"
        case noEnding = "LOCAL_NO_ENDING"
        case trappedCycle = "LOCAL_CYCLE_WITHOUT_EXIT"
        case conditionNeverMet = "LOCAL_CONDITION_NEVER_MET"
        case requiredSkipped = "LOCAL_REQUIRED_SKIPPED"
        case neverGranted = "LOCAL_USED_BEFORE_GRANTED"
        case missingOnPath = "LOCAL_EVIDENCE_MISSING_ON_PATH"
        case consumedReused = "LOCAL_CONSUMED_ITEM_REUSED"
        case duplicateStation = "LOCAL_DUPLICATE_STATION"
        case startTimeMissing = "LOCAL_START_TIME_MISSING"
        case walkUnsampled = "LOCAL_WALK_UNSAMPLED"
        case walkDeviation = "LOCAL_WALK_DEVIATION"
        case stationRecordMissing = "LOCAL_STATION_RECORD_MISSING"
        case stationClosed = "LOCAL_STATION_CLOSED"

        var message: String {
            switch self {
            case .duplicateNode: return "场景编号重复"
            case .unknownNode: return "引用了不存在的场景"
            case .unreachable: return "所有路径均不可达"
            case .deadEnd: return "此处没有后续，也不是结局"
            case .noEnding: return "没有任何路径能到达结局"
            case .trappedCycle: return "循环没有可满足的出口条件"
            case .conditionNeverMet: return "分支条件在此处永远无法满足"
            case .requiredSkipped: return "有分支可以绕过这一必经场景"
            case .neverGranted: return "所需道具或证据在任何路径上都未提前获得"
            case .missingOnPath: return "部分路径到此时尚未出示所需证据"
            case .consumedReused: return "道具已在前面被消耗，此处再次需要"
            case .duplicateStation: return "站点编号重复"
            case .startTimeMissing: return "出发时刻未知，无法核对开放时段"
            case .walkUnsampled: return "步行段缺少计划或实测时长"
            case .walkDeviation: return "计划步行总时长与实测相差超过 20%"
            case .stationRecordMissing: return "站点缺实物、照片或开放时段记录，且没有查档替代"
            case .stationClosed: return "按计划时刻到达时站点不在开放时段"
            }
        }
    }
    enum Target: Hashable {
        case node(String)
        case station(String)

        var id: String {
            switch self {
            case .node(let id), .station(let id): return id
            }
        }
    }

    let code: Code
    /// The editor jumps here. Every issue names exactly one node or station.
    let target: Target
    var severity: Severity = .blocker
    /// The dependency token or missing record, for the editor only. Never shown to players.
    var token: String? = nil
    /// A second id that explains the issue, such as the ending reached around a required node.
    var related: String? = nil
}

struct StudioValidationReport: Equatable {
    let issues: [StudioValidationIssue]
    var blockers: [StudioValidationIssue] { issues.filter { $0.severity == .blocker } }
    var publishable: Bool { blockers.isEmpty }

    func issues(at target: StudioValidationIssue.Target) -> [StudioValidationIssue] {
        issues.filter { $0.target == target }
    }
}

enum StudioStoryValidator {
    static func validate(_ graph: StudioAuthoringGraph, stations plans: [StudioStationPlan] = []) -> StudioValidationReport {
        var issues = graphIssues(graph)
        let ids = Set(graph.nodes.map(\.id))
        for plan in plans { issues += stationIssues(plan, nodes: ids) }
        var seen = Set<StudioValidationIssue>()
        return StudioValidationReport(issues: issues.filter { seen.insert($0).inserted })
    }

    // MARK: Graph and dependencies

    private struct Flow {
        var reached = Set<String>()
        var mayIn = [String: Set<String>]()
        var everIn = [String: Set<String>]()
        var consumedIn = [String: Set<String>]()
        var mustIn = [String: Set<String>]()
    }

    private static func graphIssues(_ graph: StudioAuthoringGraph) -> [StudioValidationIssue] {
        var issues = [StudioValidationIssue]()
        var nodes = [String: StudioAuthoringGraph.Node]()
        var order = [String]()
        for node in graph.nodes {
            if nodes[node.id] != nil {
                issues.append(.init(code: .duplicateNode, target: .node(node.id)))
            } else {
                nodes[node.id] = node
                order.append(node.id)
            }
        }
        guard nodes[graph.start] != nil else {
            issues.append(.init(code: .unknownNode, target: .node(graph.start)))
            return issues
        }
        var outgoing = [String: [StudioAuthoringGraph.Edge]]()
        for edge in graph.edges {
            guard nodes[edge.from] != nil else {
                // Point at the side the editor can open.
                issues.append(.init(code: .unknownNode, target: .node(nodes[edge.to] == nil ? graph.start : edge.to),
                                    related: edge.from))
                continue
            }
            guard nodes[edge.to] != nil else {
                issues.append(.init(code: .unknownNode, target: .node(edge.from), related: edge.to))
                continue
            }
            outgoing[edge.from, default: []].append(edge)
        }

        let flow = analyse(graph.start, nodes: nodes, outgoing: outgoing)
        func mayOut(_ id: String) -> Set<String> {
            guard let node = nodes[id] else { return [] }
            return (flow.mayIn[id, default: []].subtracting(node.consumes)).union(node.grants)
        }
        // Only edges whose condition can be held on some path are playable.
        func feasible(_ id: String) -> [StudioAuthoringGraph.Edge] {
            let held = mayOut(id)
            return outgoing[id, default: []].filter { edge in edge.condition.map { held.contains($0) } ?? true }
        }

        var endingReached = false
        for id in order {
            guard let node = nodes[id] else { continue }
            guard flow.reached.contains(id) else {
                issues.append(.init(code: .unreachable, target: .node(id)))
                continue
            }
            if node.kind == .ending { endingReached = true }
            let held = mayOut(id)
            for edge in outgoing[id, default: []] {
                if let condition = edge.condition, !held.contains(condition) {
                    issues.append(.init(code: .conditionNeverMet, target: .node(id), token: condition, related: edge.to))
                }
            }
            if node.kind == .scene && feasible(id).isEmpty {
                issues.append(.init(code: .deadEnd, target: .node(id)))
            }
            for token in node.requires.sorted() where !(flow.mustIn[id]?.contains(token) ?? false) {
                let code: StudioValidationIssue.Code
                if flow.consumedIn[id, default: []].contains(token) { code = .consumedReused }
                else if !flow.everIn[id, default: []].contains(token) { code = .neverGranted }
                else { code = .missingOnPath }
                issues.append(.init(code: code, target: .node(id), token: token))
            }
        }
        if !endingReached { issues.append(.init(code: .noEnding, target: .node(graph.start))) }

        // Strongly connected parts of the playable graph. Small authoring graphs, so plain closure.
        let live = order.filter { flow.reached.contains($0) }
        var closure = [String: Set<String>]()
        for id in live {
            var seen = Set<String>()
            var queue = feasible(id).map(\.to)
            while let next = queue.popLast() {
                guard seen.insert(next).inserted else { continue }
                queue += feasible(next).map(\.to)
            }
            closure[id] = seen
        }
        var reported = Set<String>()
        for id in live where closure[id, default: []].contains(id) && !reported.contains(id) {
            let part = Set(live.filter { $0 == id || (closure[id, default: []].contains($0) && closure[$0, default: []].contains(id)) })
            reported.formUnion(part)
            let escapes = part.contains { member in
                nodes[member]?.kind == .ending || feasible(member).contains { !part.contains($0.to) }
            }
            if !escapes { issues.append(.init(code: .trappedCycle, target: .node(id))) }
        }

        // A required node is skipped when an ending stays reachable with that node removed.
        for id in live where nodes[id]?.required == true && id != graph.start {
            var seen: Set<String> = [graph.start]
            var queue = [graph.start]
            var bypass: String?
            while let current = queue.popLast(), bypass == nil {
                if nodes[current]?.kind == .ending { bypass = current; break }
                for edge in feasible(current) where edge.to != id && seen.insert(edge.to).inserted {
                    queue.append(edge.to)
                }
            }
            if let bypass { issues.append(.init(code: .requiredSkipped, target: .node(id), related: bypass)) }
        }
        return issues
    }

    /// Forward dataflow to a fixpoint. Order inside a node: check requires, consume, then grant.
    /// Taking a conditional edge proves the player held its token.
    private static func analyse(_ start: String, nodes: [String: StudioAuthoringGraph.Node],
                                outgoing: [String: [StudioAuthoringGraph.Edge]]) -> Flow {
        var flow = Flow()
        flow.reached = [start]
        flow.mustIn[start] = []
        var changed = true
        var rounds = 0
        while changed && rounds < 4 * (nodes.count + 2) * (nodes.count + 2) {
            changed = false
            rounds += 1
            for id in flow.reached.sorted() {
                guard let node = nodes[id] else { continue }
                let mayOut = flow.mayIn[id, default: []].subtracting(node.consumes).union(node.grants)
                let everOut = flow.everIn[id, default: []].union(node.grants)
                let consumedOut = flow.consumedIn[id, default: []].union(node.consumes).subtracting(node.grants)
                let mustOut = (flow.mustIn[id] ?? []).subtracting(node.consumes).union(node.grants)
                for edge in outgoing[id, default: []] {
                    if let condition = edge.condition, !mayOut.contains(condition) { continue }
                    let to = edge.to
                    if flow.reached.insert(to).inserted { changed = true }
                    let lanes: [(WritableKeyPath<Flow, [String: Set<String>]>, Set<String>)] =
                        [(\Flow.mayIn, mayOut), (\Flow.everIn, everOut), (\Flow.consumedIn, consumedOut)]
                    for (key, value) in lanes {
                        let before = flow[keyPath: key][to, default: []]
                        let after = before.union(value)
                        if after != before { flow[keyPath: key][to] = after; changed = true }
                    }
                    var must = mustOut
                    if let condition = edge.condition { must.insert(condition) }
                    if let before = flow.mustIn[to] {
                        let after = before.intersection(must)
                        if after != before { flow.mustIn[to] = after; changed = true }
                    } else if to != start {
                        flow.mustIn[to] = must
                        changed = true
                    }
                }
            }
        }
        return flow
    }

    // MARK: Route feasibility

    private static func stationIssues(_ plan: StudioStationPlan, nodes: Set<String>) -> [StudioValidationIssue] {
        var issues = [StudioValidationIssue]()
        var ids = Set<String>()
        for station in plan.stations {
            if !ids.insert(station.id).inserted {
                issues.append(.init(code: .duplicateStation, target: .station(station.id)))
            }
            if let node = station.node, !nodes.contains(node) {
                issues.append(.init(code: .unknownNode, target: .station(station.id), related: node))
            }
            var missing = [String]()
            if !station.hasObject { missing.append("object") }
            if !station.hasPhoto { missing.append("photo") }
            if !station.hasHours { missing.append("hours") }
            if !missing.isEmpty && !station.archiveAlternative {
                issues.append(.init(code: .stationRecordMissing, target: .station(station.id),
                                    token: missing.joined(separator: ",")))
            }
        }

        var planned = 0, sampled = 0, complete = true
        var worst: (station: String, gap: Int)?
        for station in plan.stations.dropFirst() {
            guard let p = station.plannedWalkMinutes, let s = station.sampledWalkMinutes, p >= 0, s >= 0 else {
                issues.append(.init(code: .walkUnsampled, target: .station(station.id)))
                complete = false
                continue
            }
            planned += p
            sampled += s
            let gap = abs(p - s)
            if worst.map({ gap > $0.gap }) ?? true { worst = (station.id, gap) }
        }
        if complete, let worst, abs(planned - sampled) * 5 > sampled {
            issues.append(.init(code: .walkDeviation, target: .station(worst.station),
                                token: "\(planned)/\(sampled)"))
        }

        guard let first = plan.stations.first else { return issues }
        guard var clock = plan.startMinute else {
            issues.append(.init(code: .startTimeMissing, target: .station(first.id)))
            return issues
        }
        for (index, station) in plan.stations.enumerated() {
            if index > 0 {
                guard let walk = station.plannedWalkMinutes, walk >= 0 else { break }
                clock += walk
            }
            clock += max(0, station.leadMinutes)
            let arrival = clock
            clock += max(0, station.dwellMinutes)
            if station.hasHours, let opens = station.opens, let closes = station.closes,
               arrival < opens || clock > closes {
                issues.append(.init(code: .stationClosed, target: .station(station.id),
                                    severity: station.archiveAlternative ? .warning : .blocker,
                                    token: "\(arrival)-\(clock)"))
            }
        }
        return issues
    }
}

/// End-to-end trial: walks every playable path with the player's held items and only then
/// may call a version publishable. Any validator blocker refuses publication outright.
struct StudioTrialSimulation: Equatable {
    struct Run: Equatable {
        let nodes: [String]
        let completed: Bool
        /// The node where the run could not continue: a missing token or a dead end.
        let stoppedAt: String?
    }
    enum Refusal: Error, Equatable { case blocked([StudioValidationIssue]) }

    let start: String
    let report: StudioValidationReport
    let runs: [Run]
    let truncated: Bool

    var publishable: Bool {
        report.publishable && !runs.isEmpty && runs.allSatisfy(\.completed)
    }

    init(graph: StudioAuthoringGraph, stations: [StudioStationPlan] = [], limit: Int = 512) {
        start = graph.start
        report = StudioStoryValidator.validate(graph, stations: stations)
        var nodes = [String: StudioAuthoringGraph.Node]()
        for node in graph.nodes where nodes[node.id] == nil { nodes[node.id] = node }
        var outgoing = [String: [StudioAuthoringGraph.Edge]]()
        for edge in graph.edges where nodes[edge.to] != nil { outgoing[edge.from, default: []].append(edge) }
        var found = [Run]()
        var cut = false

        // A run that comes back to a node holding exactly the same items makes no progress,
        // so that branch is dropped rather than counted. Loops may repeat while state changes.
        func walk(_ id: String, path: [String], held: Set<String>, states: Set<String>) {
            guard found.count < limit else { cut = true; return }
            guard let node = nodes[id] else { return }
            let state = id + "|" + held.sorted().joined(separator: ",")
            guard !states.contains(state) else { return }
            let trail = path + [id]
            guard node.requires.isSubset(of: held) else {
                found.append(Run(nodes: trail, completed: false, stoppedAt: id))
                return
            }
            let next = held.subtracting(node.consumes).union(node.grants)
            if node.kind == .ending {
                found.append(Run(nodes: trail, completed: true, stoppedAt: nil))
                return
            }
            let open = outgoing[id, default: []].filter { edge in edge.condition.map { next.contains($0) } ?? true }
            guard !open.isEmpty else {
                found.append(Run(nodes: trail, completed: false, stoppedAt: id))
                return
            }
            let seen = states.union([state])
            for edge in open { walk(edge.to, path: trail, held: next, states: seen) }
        }
        if nodes[graph.start] != nil { walk(graph.start, path: [], held: [], states: []) }
        runs = found
        truncated = cut
    }

    /// The only way to mark a version publishable from a local trial.
    func markPublishable(version: Int) throws -> Int {
        guard publishable else {
            let blockers = report.blockers
            if !blockers.isEmpty { throw Refusal.blocked(blockers) }
            let stops = runs.compactMap(\.stoppedAt).map {
                StudioValidationIssue(code: .deadEnd, target: .node($0))
            }
            throw Refusal.blocked(stops.isEmpty ? [StudioValidationIssue(code: .noEnding, target: .node(start))] : stops)
        }
        return version
    }
}

// MARK: Studio manuscripts

extension StudioAuthoringGraph {
    static let endingID = "studio.end"

    static func forkToken(_ id: UUID) -> String { "fork:" + id.uuidString }

    /// Project a linear fork manuscript. Shared scenes are required; a fork grants its choice,
    /// which every echo of that fork requires. All path ends lead to one ending node.
    init(story: StudioStory) {
        let routes = StudioRehearsalPlan(story: story).routes
        let ids = story.scenes.map { $0.id.uuidString }
        var edges = [Edge]()
        var seen = Set<String>()
        func link(_ from: String, _ to: String) {
            if seen.insert(from + ">" + to).inserted { edges.append(Edge(from: from, to: to)) }
        }
        for route in routes {
            let numbers = route.numbers.filter { ids.indices.contains($0 - 1) }
            for (from, to) in zip(numbers, numbers.dropFirst()) { link(ids[from - 1], ids[to - 1]) }
            if let last = numbers.last { link(ids[last - 1], Self.endingID) }
        }
        var nodes = story.scenes.map { scene -> Node in
            var node = Node(id: scene.id.uuidString, required: scene.route == .both)
            if scene.game == .fork { node.grants.insert(Self.forkToken(scene.id)) }
            if let echo = scene.echo { node.requires.insert(Self.forkToken(echo.source)) }
            return node
        }
        nodes.append(Node(id: Self.endingID, kind: .ending))
        self.init(start: ids.first ?? Self.endingID, nodes: nodes, edges: edges)
    }

    /// Original 1-based scene number for an id, or 0 for the work as a whole.
    static func sceneNumber(_ id: String, in story: StudioStory) -> Int {
        story.scenes.firstIndex { $0.id.uuidString == id }.map { $0 + 1 } ?? 0
    }
}

extension StudioStationPlan {
    /// One plan per path from the author's local route survey. Planned walks prefer the map
    /// estimate, then an unmeasured author entry; only a measured entry counts as sampled.
    init(path: StudioRehearsalPlan.Path, story: StudioStory, record: StudioRouteSurveyRecord) {
        typealias Record = StudioRouteSurveyRecord
        var stations = [Station]()
        var lead = 0
        var walk: (planned: Int?, sampled: Int?) = (nil, nil)
        for row in Record.rows(path) where story.scenes.indices.contains(row.number - 1) {
            let sample = record.samples[row.id] ?? Record.Sample()
            let manual = Record.quantity(sample.minutes)
            if row.from != nil {
                walk = (sample.estimate?.minutes ?? (sample.measuredAt == nil ? manual : nil),
                         sample.measuredAt == nil ? nil : manual)
                continue
            }
            guard row.field else {
                lead += manual ?? 0
                continue
            }
            let scene = story.scenes[row.number - 1]
            let checked = sample.checks[.evidence] == .yes
            stations.append(Station(
                id: scene.id.uuidString, node: scene.id.uuidString,
                hasObject: checked, hasPhoto: checked,
                opens: Record.clock(sample.opens), closes: Record.clock(sample.closes, end: true),
                archiveAlternative: sample.checks[.fallback] == .yes && StudioSitePuzzle(scene: scene) != nil,
                leadMinutes: lead, dwellMinutes: manual ?? 0,
                plannedWalkMinutes: walk.planned, sampledWalkMinutes: walk.sampled))
            lead = 0
            walk = (nil, nil)
        }
        self.init(startMinute: Record.clock(record.start), stations: stations)
    }

    static func plans(for story: StudioStory, record: StudioRouteSurveyRecord) -> [StudioStationPlan] {
        StudioRehearsalPlan(story: story).routes.map { Self(path: $0, story: story, record: record) }
            .filter { !$0.stations.isEmpty }
    }
}

extension StudioTrialSimulation {
    /// Graph and dependency checks always run. Route feasibility runs once a survey exists.
    init(story: StudioStory, record: StudioRouteSurveyRecord? = nil) {
        self.init(graph: StudioAuthoringGraph(story: story),
                  stations: record.map { StudioStationPlan.plans(for: story, record: $0) } ?? [])
    }
}
