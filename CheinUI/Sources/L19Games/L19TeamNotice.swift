import CheinDesign
import SwiftUI

// What the live play page says when the player's team moves on: the leader's message, a released chapter, a member who is
// stuck. The app reads the team (App/PlayLiveTeamTools.swift) and puts the lines on `L19TeamBoard`; the page says them one
// after the other with its own outcome line (`L19Session.report`), as `L19WalkNotices` does.

/// The lines waiting for the page, oldest first.
@MainActor @Observable public final class L19TeamBoard {
    public static let shared = L19TeamBoard()
    /// A player who comes back to the page is not held up by old news.
    static let limit = 3
    public private(set) var waiting: [CheinCopy] = []

    init() {}

    public func post(_ line: CheinCopy) {
        guard !waiting.contains(line) else { return }
        waiting = Array((waiting + [line]).suffix(Self.limit))
    }

    public func clear() {
        if !waiting.isEmpty { waiting = [] }
    }

    func said(_ line: CheinCopy) {
        if waiting.first == line { waiting.removeFirst() }
    }
}

/// On the live play page: says the oldest line once nothing covers the page and no other line is up.
struct L19TeamNotices: ViewModifier {
    /// The tools sheet, which only the page knows of.
    let covered: Bool
    @EnvironmentObject private var model: L19Session

    private var ready: CheinCopy? {
        // The next stop being close goes first: it is over sooner.
        guard !covered, L19WalkBoard.shared.line == nil, model.liveStop == nil, model.liveChapter == nil, model.sheet == nil,
              model.dialog == nil, model.seal == nil, model.pushes.isEmpty, model.outcome == nil else { return nil }
        return L19TeamBoard.shared.waiting.first
    }

    func body(content: Content) -> some View {
        content.onChange(of: ready, initial: true) { _, line in
            // Another line may have come up in this very update; this one then waits for its turn.
            guard let line, model.outcome == nil else { return }
            model.report(line, haptic: .light)
            L19TeamBoard.shared.said(line)
        }
    }
}
