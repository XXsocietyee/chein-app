import Foundation

/// Which special-game rows a stop's pack lists (mini-program `playkit-view.js` `present`).
public enum PlayAdvancedPackRules {
    /// A play with result rules (`outcomeRulesVersion` 1) uses its branch only for what follows the result. Until the
    /// server opens a step there is nothing to read or pick, so the mini-program (`feedbackBranch`) leaves it out.
    public static func screens(in state: PlayAdvancedState) -> [PlayKitScreenKind] {
        let withoutStep = state.config["outcomeRulesVersion"].integer == 1
            && (state.branch["currentStep"]["id"].text ?? "").isEmpty
        return PlayKitScreenKind.present(in: state).filter { $0 != .branch || !withoutStep }
    }

    /// 再次挑战 / 重新开始本次玩法, with 队长 in front for a team's game.
    public static func retryKey(_ terminal: PlayKitTerminalProjection) -> String {
        switch (terminal.challenge, terminal.leader) {
        case (true, true): return "playkit.terminal.rechallengeLeader"
        case (true, false): return "playkit.terminal.rechallenge"
        case (false, true): return "playkit.terminal.restartLeader"
        case (false, false): return "playkit.terminal.restart"
        }
    }
}

/// One answer on its way to the server. "Wrong" belongs only to an answer the server judged: a refused or unsent one,
/// or a change made by a hint or a teammate, is not a mistake and starts no wait.
public struct PlayKitSentAnswer: Equatable {
    public enum Outcome: Equatable { case none, waiting, judged, released }
    private var version: Int?
    private var left = false
    public init() {}
    public var isWaiting: Bool { version != nil }

    public mutating func send(version: Int?) { self.version = version ?? -1; left = false }

    /// `answering`: the request is out or its result is not known yet. `refused`: the server did not run it.
    public mutating func settle(version now: Int?, answering: Bool, refused: Bool) -> Outcome {
        guard let sent = version else { return .none }
        if answering { left = true; return .waiting }
        guard left else {
            // Not sent yet; a newer state in the meantime comes from somebody else.
            guard (now ?? -1) > sent else { return .waiting }
            version = nil
            return .released
        }
        version = nil; left = false
        return !refused && (now ?? -1) > sent ? .judged : .released
    }
}
