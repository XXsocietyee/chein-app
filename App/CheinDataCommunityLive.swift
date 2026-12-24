import Foundation
import CheinRoute

/// Community post writes for the CheinUI lanes (帖文 feed, post-detail), over the same writers the old Square screens use:
/// like and comment through `socialActionCoordinator.sendImmediately` (the community writer, `api/v1/community/posts/{id}/actions`
/// and `/comments`), own-post delete through `SquarePlayerDeletionHost` (`DELETE api/v1/community/posts/{id}` with the
/// post's current version). Nothing is applied locally; the result is the server's.
@MainActor
final class CheinCommunityLive: CheinCommunityData {
    private weak var session: AppSession?
    private let owner = UUID()

    init(session: AppSession) {
        self.session = session
    }

    var viewerID: Int? { session?.account?.id }

    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult {
        await send(.action(.like, enabled: liked), postID: postID)
    }

    func comment(postID: Int, text: String) async -> CheinSafetyResult {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return .failed(message: nil) }
        return await send(.communityComment(text: body, requestID: UUID().uuidString), postID: postID)
    }

    func delete(postID: Int) async -> CheinSafetyResult {
        guard postID > 0, let session else { return .failed(message: nil) }
        guard let viewer = session.account?.id, viewer > 0 else { return .signedOut }
        let post: SquarePost
        do {
            post = try await session.squareReader.squareDetail(route: SquareContentRoute(id: postID, generation: .communityV1))
        } catch {
            return .failed(message: nil)
        }
        guard post.id == postID, post.memberID == viewer, let target = SquareDeletionTarget(post: post) else { return .failed(message: nil) }
        let deletion = SquarePlayerDeletionHost.coordinator(session)
        guard deletion.isAllowed(target) else { return .failed(message: nil) }
        deletion.prepare(target)
        await deletion.confirm()
        switch deletion.phase {
        case .done(target): return .done
        case .rejected(target, let message): return .failed(message: message)
        default: return .failed(message: nil)
        }
    }

    private func send(_ command: SocialActionCommand, postID: Int) async -> CheinSafetyResult {
        guard postID > 0, let session else { return .failed(message: nil) }
        guard session.account != nil else { return .signedOut }
        let outcome = await session.socialActionCoordinator.sendImmediately(command, target: .post(postID), ownerID: owner)
        return Self.result(outcome)
    }

    static func result(_ outcome: SquareInstantActionOutcome) -> CheinSafetyResult {
        switch outcome {
        case .confirmed: return .done
        case .signedOut: return .signedOut
        case .notSent, .rejected, .unknown: return .failed(message: nil)
        }
    }
}

@MainActor
enum CheinCommunityLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinCommunityData).self, CheinCommunityLive(session: session))
    }
}
