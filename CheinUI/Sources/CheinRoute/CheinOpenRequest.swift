import Foundation
import SwiftUI

/// A page the host asks the frame to open from outside the UI (a chein:// or Universal Link).
/// Each request opens once: a new `id` is a new request, the same `id` is never replayed.
public struct CheinOpenRequest: Equatable, Sendable {
    /// QA-195: ids already opened in this process, by any shell. A shell built later (a frame page nested in a lane,
    /// a root rebuilt after sign-out) must not replay a request the first shell already opened.
    @MainActor private static var consumed: Set<UUID> = []

    /// True the first time it is called for this request in the process; false ever after.
    @MainActor public func consume() -> Bool {
        Self.consumed.insert(id).inserted
    }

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

private struct CheinFrameOpenKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (String) -> Void)? = nil
}

public extension EnvironmentValues {
    var cheinOpenRequest: CheinOpenRequest? {
        get { self[CheinOpenRequestKey.self] }
        set { self[CheinOpenRequestKey.self] = newValue }
    }

    /// QA-195: opens a page on the outermost frame (the app shell's own stack), e.g. 登录 from 设置. Lanes use it instead
    /// of pushing a frame page into their own stack, which nested a second shell. Nil in previews and lane hosts.
    var cheinFrameOpen: (@MainActor @Sendable (String) -> Void)? {
        get { self[CheinFrameOpenKey.self] }
        set { self[CheinFrameOpenKey.self] = newValue }
    }
}
