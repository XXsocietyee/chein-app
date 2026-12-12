import SwiftUI

public struct CheinPageSpec: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let states: [String]

    public init(id: String, title: String, states: [String]) {
        self.id = id
        self.title = title
        self.states = states
    }
}

public enum CheinLink {
    public static func to(_ pageID: String) -> String { pageID }
}

public enum CheinUndo {
    public static let window: TimeInterval = 4
}

public enum CheinHit {
    public static let minimum: CGFloat = 44
}
