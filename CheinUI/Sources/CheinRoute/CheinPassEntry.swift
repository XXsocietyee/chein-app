/// The pass row on the player's own page. The app answers while the pass is for sale to this member, or `readOnly` for a
/// member who holds one from the mini-program. Previews and CheinHost have no answer, so no row is drawn.
public struct CheinPassEntry: Equatable, Sendable {
    public let active: Bool
    /// The last day of an active pass, ready to show.
    public let validTo: String?
    /// A pass bought in the mini-program while the app sells none: the row states it and opens nothing.
    public let readOnly: Bool

    public init(active: Bool, validTo: String?, readOnly: Bool = false) {
        self.active = active
        self.validTo = validTo
        self.readOnly = readOnly
    }
}

@MainActor public protocol CheinPassEntryData: AnyObject {
    func passEntry() async -> CheinPassEntry?
}

@MainActor public enum CheinPassSale {
    public static var data: (any CheinPassEntryData)? { CheinData.resolve((any CheinPassEntryData).self) }
}
