import Foundation
import SwiftUI

/// The signed-in account as any lane may show it in a "me" row: the nickname and the approved avatar thumbnail
/// the host supplies (`cheinCurrentAccount`). nil in previews, CheinHost and while signed out.
public struct CheinMe: Equatable, Sendable {
    public let nickname: String
    public let avatarData: Data?

    public init(nickname: String, avatarData: Data?) {
        self.nickname = nickname
        self.avatarData = avatarData
    }
}

extension EnvironmentValues {
    @Entry public var cheinMe: CheinMe? = nil
}
