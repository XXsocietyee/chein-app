/// The pass row on the player's own page. The app answers only while the pass is for sale to this member; previews,
/// CheinHost and every other country have no answer, so no row is drawn.
public struct CheinPassEntry: Equatable, Sendable {
    public let active: Bool
    /// The last day of an active pass, ready to show.
    public let validTo: String?

    public init(active: Bool, validTo: String?) {
        self.active = active
        self.validTo = validTo
    }
}

@MainActor public protocol CheinPassEntryData: AnyObject {
    func passEntry() async -> CheinPassEntry?
}

@MainActor public enum CheinPassSale {
    public static var data: (any CheinPassEntryData)? { CheinData.resolve((any CheinPassEntryData).self) }
}
