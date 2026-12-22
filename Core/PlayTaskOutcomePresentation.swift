import Foundation

/// A task-detail projection of current readback. It never interprets a receipt as
/// completion or advances the route, selects a branch, or grants a new operation.
public struct PlayTaskOutcomePresentation: Equatable {
    public enum State: String { case awaitingRead, loading, reviewing, submitting, needsReadback, unknown, failed, completed, pending, locked, unavailable }
    public enum Continuation: String { case none, nextTask, chooseTask, finished, overview }
    public let state: State
    public let continuation: Continuation
    public let nextNodeID: Int?
    public let nextNodeName: String?

    public init(snapshot: PlaySnapshot?, nodeID: Int, phase: String, isCurrentRead: Bool, unresolved: Bool) {
        var state: State = .awaitingRead
        var continuation: Continuation = .none
        var nextNodeID: Int?
        var nextNodeName: String?
        switch phase {
        case "idle": state = .awaitingRead
        case "loading": state = .loading
        case "reviewing": state = .reviewing
        case "submitting": state = .submitting
        case "needsReadback": state = .needsReadback
        default:
            if unresolved || phase == "unknown" { state = .unknown }
            else if phase == "failed" { state = .failed }
            else if phase == "ready", isCurrentRead, let snapshot,
                    snapshot.result.mode == 1,
                    snapshot.availability == .active || snapshot.availability == .completed,
                    let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }) {
                if snapshot.isDone(node) {
                    state = .completed
                    if snapshot.availability == .completed { continuation = .finished }
                    else if snapshot.availability == .active {
                        let choices = snapshot.visibleNodes.filter {
                            $0.id != nodeID && $0.done == false && !snapshot.isDone($0) && !snapshot.isLocked($0)
                        }
                        if choices.count == 1, let next = choices.first {
                            continuation = .nextTask; nextNodeID = next.id; nextNodeName = next.name
                        } else { continuation = choices.count > 1 ? .chooseTask : .overview }
                    } else { continuation = .overview }
                } else if snapshot.isLocked(node) { state = .locked }
                else if node.done == false && snapshot.availability == .active { state = .pending }
                else { state = .unavailable }
            } else { state = .unavailable }
        }
        self.state = state; self.continuation = continuation
        self.nextNodeID = nextNodeID; self.nextNodeName = nextNodeName
    }
}

extension PlayTaskOutcomePresentation {
    /// QA-095: the stop page shows the result card only when there is something to report: a submission is
    /// running, the outcome is unknown, failed or needs a readback, there is an issue or a submit recovery for this
    /// stop, or the stop is done. An open, untouched stop starts with its story and task instead.
    /// `recordedDone` is the server's done flag for the stop, so a re-read of a done stop keeps the card.
    /// `hasNode` false (no read yet, a reload, or the stop is missing): the card and its 刷新 stay, whatever the state.
    public static func showsCard(state: State, unresolved: Bool, hasIssue: Bool, hasRecovery: Bool, recordedDone: Bool,
                                 hasNode: Bool) -> Bool {
        if !hasNode { return true }
        if unresolved || hasIssue || hasRecovery || recordedDone { return true }
        switch state {
        case .submitting, .needsReadback, .unknown, .failed, .completed:
            return true
        case .awaitingRead, .loading, .reviewing, .pending, .locked, .unavailable:
            return false
        }
    }

    /// The stop page says 这个任务已不可用 only when a read succeeded and the stop isn't in it: never while a read is due
    /// or running, and never after a failed or unknown read, when nobody knows yet.
    public static func showsNodeUnavailable(state: State, hasNode: Bool) -> Bool {
        return !hasNode && state == .unavailable
    }
}
