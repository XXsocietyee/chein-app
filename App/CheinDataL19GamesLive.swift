import Foundation
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live data for lane L19 (CheinUI `L19GamesData`), built from what the old `PlaySessionView` read:
/// `session.playReader(for:)` → `PlaySessionReader.playSession()` (play nodes + branch route state), mapped
/// through `PlaySnapshot` (`availability`, `visibleNodes`, `isDone`, `isLocked`, `lockReason`).
/// Read only: the app's reader is built with `answersEnabled: false`; no new endpoints.
@MainActor final class L19GamesLive: L19GamesData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    var l19SignedIn: Bool { session?.isSignedIn ?? false }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        guard let session, scope.id > 0 else { return .empty }
        let coreScope: PlaySessionScope
        switch scope {
        case .activity(let id): coreScope = .activity(id)
        case .topic(let id): coreScope = .topic(id)
        }
        let reader: PlaySessionReader = session.playReader(for: coreScope)
        do {
            let snapshot: PlaySnapshot = try await reader.playSession()
            return .loaded(Self.read(snapshot, scope: scope))
        } catch is CancellationError {
            return .failed(message: "")
        } catch let error as APIError {
            switch error {
            case .notConfigured, .invalidConfiguration, .invalidRequest, .unauthorized, .businessCode:
                // Not openable for this account or build; a retry would not change it.
                return .empty
            case .httpStatus(let code):
                return code >= 500 ? .failed(message: "") : .empty
            default:
                return .failed(message: "")
            }
        } catch {
            return .failed(message: "")
        }
    }

    private static func read(_ snapshot: PlaySnapshot, scope: L19PlayScope) -> L19PlayRead {
        let result: PlayNodesResult = snapshot.result
        let stations: [L19PlayStation] = snapshot.visibleNodes.map { (node: PlayNode) -> L19PlayStation in
            let story: String = Self.text(node.storyText) ?? Self.text(node.description) ?? ""
            return L19PlayStation(
                id: node.id,
                name: Self.text(node.name) ?? "",
                address: Self.text(node.address) ?? "",
                story: story,
                passed: Self.text(node.passText) ?? "",
                done: snapshot.isDone(node),
                locked: snapshot.isLocked(node),
                lockReason: Self.text(snapshot.lockReason(node))
            )
        }
        let mode: L19PlayMode
        switch result.mode {
        case 1: mode = .story
        case 2: mode = .free
        default: mode = .unknown
        }
        let availability: L19PlayAvailability
        switch snapshot.availability {
        case .active: availability = .active
        case .completed: availability = .completed
        case .registrationRequired: availability = .registrationRequired
        case .unavailable: availability = .unavailable
        case .empty: availability = .empty
        case .unknown: availability = .unknown
        }
        let done: Int = snapshot.displayedDoneCount ?? stations.filter { $0.done }.count
        var activityID: Int?
        if case .activity(let id) = scope { activityID = id }
        return L19PlayRead(
            scope: scope,
            title: Self.text(result.topicName) ?? "",
            summary: Self.text(result.topicDescription) ?? "",
            mode: mode,
            availability: availability,
            stations: stations,
            doneCount: done,
            activityID: activityID
        )
    }

    private static func text(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed: String = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

@MainActor enum L19GamesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L19GamesData.self, L19GamesLive(session: session))
    }
}
