import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The tools menu of the live play page (CheinUI `L19LiveTools.swift`): which tools exist for a run, and their pages.
/// Every page is the app's existing view on its existing coordinator, wired as `SessionPlayRuntimeView` wires it.
/// To add a tool: a case in `L19LiveToolID`, one `…Tool` function named in `tools`, one `…Page` function named in `page`.
@MainActor final class PlayLiveTools {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    private static var current: PlayLiveTools?

    /// One per app session, so a redraw keeps what the tools have read.
    static func of(_ session: AppSession) -> PlayLiveTools {
        if let current, current.session === session { return current }
        let created = PlayLiveTools(session: session)
        current = created
        return created
    }

    /// The rows in the design's order. A tool the server or the run does not say exists is nil and draws no row.
    func tools(scope: PlaySessionScope) -> [L19LiveTool] {
        []
    }

    func page(_ tool: L19LiveToolID, scope: PlaySessionScope) -> AnyView? {
        nil
    }
}
