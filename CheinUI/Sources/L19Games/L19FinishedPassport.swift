import Foundation
import SRCore
import SRStory

public typealias L19StoryTrail = StoryTrail
public typealias L19TripNode = StoryTrip.Node
public typealias L19WalkingVoice = StoryWalkingVoice
public typealias L19StoryJSON = JSONValue
public typealias L19StoryEvent = StoryBagBlock

/// Both the menu and the reader receive the same station facts. Never zip a stale
/// tool response from one fork with the stations of the next fork.
enum L19FinishedPassport {
    static func bind(_ source: StoryToolsRead, stations: [Int], numbers: [Int: Int],
                     session: String?, run: RunState?) -> StoryToolsRead? {
        let expected = run?.sessionId ?? session
        guard source.stops.count == stations.count, expected == nil || source.sessionID == expected,
              Set(source.stops.map(\.id)).count == stations.count else { return nil }
        var result = source
        result.run = run
        result.tripNodes = [:]
        result.roadPickups = [:]
        result.stops = []
        var seen = Set<Int>()
        for (old, node) in zip(source.stops, stations) {
            guard let id = numbers[node], id > 0, seen.insert(id).inserted else { return nil }
            result.roadPickups[id] = source.roadPickups[old.id]
            result.tripNodes[id] = source.tripNodes[old.id]
            result.stops.append(StoryToolsStop(id: id, name: old.name, chapterID: old.chapterID,
                done: old.done, answer: old.answer, pass: old.pass, photo: old.photo,
                hints: old.hints, score: old.score, claimed: old.claimed))
        }
        return result
    }

    static func usesReader(story: Bool, carol: Bool, playable: Bool, completed: Bool) -> Bool {
        story && !carol && (playable || completed)
    }
}

public struct L19StoryFacts {
    public struct Stop {
        public var hidden: Bool, method: Int?, required: Bool?
        public init(hidden: Bool, method: Int?, required: Bool?) {
            self.hidden = hidden
            self.method = method
            self.required = required
        }
    }
    public var session: String?, carol: Bool, mode: String?, stops: [Int: Stop]
    public init(session: String? = nil, carol: Bool = false, mode: String? = nil, stops: [Int: Stop] = [:]) {
        self.session = session
        self.carol = carol
        self.mode = mode
        self.stops = stops
    }
}
