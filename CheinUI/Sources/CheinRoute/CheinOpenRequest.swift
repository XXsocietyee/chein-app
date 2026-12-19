import Foundation
import SwiftUI

/// A page the host asks the frame to open from outside the UI (a chein:// or Universal Link).
/// Each request opens once: a new `id` is a new request, the same `id` is never replayed.
public struct CheinOpenRequest: Equatable, Sendable {
    public let id: UUID
    public let page: String
    public let params: [String: String]

    public init(page: String, params: [String: String] = [:]) {
        self.id = UUID()
        self.page = page
        self.params = params
    }
}

private struct CheinOpenRequestKey: EnvironmentKey {
    static let defaultValue: CheinOpenRequest? = nil
}

public extension EnvironmentValues {
    var cheinOpenRequest: CheinOpenRequest? {
        get { self[CheinOpenRequestKey.self] }
        set { self[CheinOpenRequestKey.self] = newValue }
    }
}
