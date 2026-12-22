/// Usage moments only a page can see (a page opened, a search sent, a share done). The app registers the sink with
/// the other live providers; previews, CheinHost and signed-out shells have none, so nothing is recorded there.
/// Pass ids, counts and fixed codes only, never what a person typed or where they are.
@MainActor public protocol CheinUsageData: AnyObject {
    func topicOpened(id: Int)
    /// `results` is nil when the search failed.
    func searchSubmitted(results: Int?, categoryID: Int?)
    func topicPosterSaved(id: Int, saved: Bool)
    func postLinkCopied(id: Int)
    /// G7, the owner's city games. `game` is `monopoly`, `mist` or `orienteering`; `reason` is `load` or `crash`.
    func cityGameStarted(game: String, resumed: Bool)
    func cityGameFinished(game: String)
    func cityGameFailed(game: String, reason: String)
}

@MainActor public enum CheinUsage {
    public static var data: (any CheinUsageData)? { CheinData.resolve((any CheinUsageData).self) }
}
