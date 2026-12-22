import Foundation

/// r17-L26: the one next step the chapter reader offers where its flow ends, decided from the same
/// authorized projection the reader paints (`ChapterStoryProjection.segments`) and the same
/// server facts (`PlaySnapshot`). The route play-through harness asserts every route state yields exactly one.
public enum ChapterStoryNextStep: Equatable {
    /// The flow stops at this stop's game card: play it next.
    case station(nodeID: Int)
    /// The flow stops at a stop the server locked; the reader shows the server's reason and waits.
    case lockedStop(nodeID: Int)
    /// Every stop of this chapter is done: the end card's Continue returns to the route for the next one.
    case continueRoute
    /// The flow ended before any stop of this chapter (unknown or another chapter's stop): back to the route.
    case returnToRoute
}

extension ChapterStoryProjection {
    public static func nextStep(chapter: ChapterStoryDocument, snapshot: PlaySnapshot,
                                segments: [ChapterStorySegment]) -> ChapterStoryNextStep {
        if let stop = lockedStop(chapter: chapter, snapshot: snapshot) { return .lockedStop(nodeID: stop.id) }
        // A stop's recorded inner voices may follow its game card; the card is still where the flow stops.
        for segment in segments.reversed() {
            if case .voice = segment.content { continue }
            if case .game(let nodeID) = segment.content,
               let node = snapshot.visibleNodes.first(where: { $0.id == nodeID && $0.chapterID == chapter.chapterID }),
               !snapshot.isDone(node) {
                return .station(nodeID: nodeID)
            }
            break
        }
        let stops = snapshot.visibleNodes.filter { $0.chapterID == chapter.chapterID }
        if !stops.isEmpty, stops.allSatisfy({ snapshot.isDone($0) }) { return .continueRoute }
        return .returnToRoute
    }
}
