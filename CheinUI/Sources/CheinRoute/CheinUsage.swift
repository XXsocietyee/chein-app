/// Usage moments only a page can see (a page opened, a search sent, a share done). The app registers the sink with
/// the other live providers; previews, CheinHost and signed-out shells have none, so nothing is recorded there.
/// Pass ids, counts and fixed codes only, never what a person typed or where they are.
@MainActor public protocol CheinUsageData: AnyObject {
    func topicOpened(id: Int)
    /// `results` is nil when the search failed.
    func searchSubmitted(results: Int?, categoryID: Int?)
    func topicPosterSaved(id: Int, saved: Bool)
    func postLinkCopied(id: Int)
}

@MainActor public enum CheinUsage {
    public static var data: (any CheinUsageData)? { CheinData.resolve((any CheinUsageData).self) }
}
