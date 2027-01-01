import Foundation

/// Which special-game rows a stop's pack lists (mini-program `playkit-view.js` `present`).
public enum PlayAdvancedPackRules {
    /// Source order in playkit-view.js, including the five games with their own views.
    public static let priority = [
        "qa", "hangman", "branch", "predict", "random", "estimate", "pricePair",
        "sort", "match", "classify", "barter", "compare", "mixer", "casebook", "testimony", "streetSeq",
        "hiddenObject", "scan", "profile", "photoCheck", "album", "note", "typeIn", "coinFlip", "diceRoll",
        "reaction", "ballShake", "quietHold", "compass", "shout", "countdown", "stopwatch",
        "blindTaste", "steps", "dailySign", "timeWindow", "bingo"
    ]

    /// Only server-owned state can move feedback or the pre-draw album ahead of the main task.
    public static func ordered(_ available: [String], r5: Bool, albumDone: Bool) -> [String] {
        let keys = Set(available)
        let albumFirst = !r5 && keys.contains("random") && !albumDone
        var result = priority.filter { keys.contains($0) && ($0 != "album" || r5 || keys.contains("random")) }
        let first = r5 ? "branch" : (albumFirst ? "album" : "")
        if let index = result.firstIndex(of: first) { result.insert(result.remove(at: index), at: 0) }
        // Keep legacy App games that do not occur in the current mini-program dispatcher.
        return result + available.filter { !priority.contains($0) }
    }

    /// START_CHALLENGE arms the server clock. It cannot judge a measurement.
    public static func needsConfirmation(action: String, alreadyConfirmed: Bool) -> Bool {
        !alreadyConfirmed && !["START_CHALLENGE", "START_SLOW_TASK", "REPORT_SENSOR_FAILURE", "PRESS_TESTIMONY"].contains(action)
    }

    /// MP playkit-r5-segments.js. A closed step is read-only even after the session has completed.
    public static func feedbackOpen(_ state: PlayAdvancedState) -> Bool {
        state.config["outcomeRulesVersion"].integer == 1 && lists(.branch, in: state)
    }

    public static func canChooseFeedback(_ state: PlayAdvancedState) -> Bool {
        feedbackOpen(state) && state.branch["writable"].bool == true &&
            state.branch["ended"].bool != true && state.branch["currentStep"]["terminal"].bool != true
    }

    public static func canContinue(_ state: PlayAdvancedState) -> Bool {
        guard state.readyForBase else { return false }
        guard feedbackOpen(state) else { return true }
        return state.branch["writable"].bool != false &&
            (state.branch["ended"].bool == true || state.branch["currentStep"]["terminal"].bool == true)
    }

    /// A play with result rules (`outcomeRulesVersion` 1) uses its branch only for what follows the result. Until the
    /// server opens a step there is nothing to read or pick, so the mini-program (`feedbackBranch`) leaves it out.
    public static func lists(_ kind: PlayKitScreenKind, in state: PlayAdvancedState) -> Bool {
        guard kind == .branch, state.config["outcomeRulesVersion"].integer == 1 else { return true }
        return !(state.branch["currentStep"]["id"].text ?? "").isEmpty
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
