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
    /// Comments whose deletion is on its way: one request per comment while it runs.
    private var deletingComments: Set<Int> = []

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

    /// The same check as the old screen: a signed-in viewer whose v1 community writer is approved (capabilities, account,
    /// market). Both commands share that writer, so both must be `.approved`.
    var sendsCommentActions: Bool {
        guard let session, session.account != nil else { return false }
        let coordinator = session.socialActionCoordinator
        let probe = SocialActionTarget.comment(postID: 1, commentID: 1)
        return coordinator.availability(for: .communityCommentLike(enabled: true, requestID: ""), target: probe) == .approved
            && coordinator.availability(for: .communityComment(text: "", requestID: ""), target: probe) == .approved
    }

    /// The old screen's comment heart: `.communityCommentLike` on `.comment(postID:commentID:)`.
    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult {
        guard commentID > 0 else { return .failed(message: nil) }
        return await send(.communityCommentLike(enabled: liked, requestID: UUID().uuidString),
                          target: .comment(postID: postID, commentID: commentID), postID: postID)
    }

    /// The old screen's reply: `.communityComment` on `.comment(postID:commentID:)`, which sends the comment as `parentId`.
    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard commentID > 0, !body.isEmpty else { return .failed(message: nil) }
        return await send(.communityComment(text: body, requestID: UUID().uuidString),
                          target: .comment(postID: postID, commentID: commentID), postID: postID)
    }

    var deletesComments: Bool { session?.account != nil }

    /// The old screen's two ways: an old-square comment with `deleteOwnLegacyComment` (`POST api/comment/delete`), a
    /// community one through `SquarePlayerDeletionHost` with the comment's current version. No new request.
    func deleteComment(postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult {
        guard postID > 0, commentID > 0, let session else { return .failed(message: nil) }
        guard let viewer = session.account?.id, viewer > 0 else { return .signedOut }
        guard deletingComments.insert(commentID).inserted else { return .failed(message: nil) }
        defer { deletingComments.remove(commentID) }
        if legacy {
            do {
                try await session.squareReader.deleteOwnLegacyComment(commentID: commentID)
                return .done
            } catch {
                return .failed(message: nil)
            }
        }
        let route = SquareContentRoute(id: postID, generation: .communityV1)
        let post: SquarePost
        let comment: SquareComment
        do {
            post = try await session.squareReader.squareDetail(route: route)
            let page: SquareCommentPage = try await session.squareReader.squareComments(route: route, pageNumber: 1)
            guard let found = page.items.first(where: { $0.id == commentID }) else { return .failed(message: nil) }
            comment = found
        } catch {
            return .failed(message: nil)
        }
        guard post.id == postID, comment.memberID == viewer,
              let target = SquareDeletionTarget(post: post, comment: comment) else { return .failed(message: nil) }
        let deletion = SquarePlayerDeletionHost.coordinator(session)
        guard deletion.isAllowed(target) else { return .failed(message: nil) }
        deletion.prepare(target)
        await deletion.confirm()
        switch deletion.phase {
        case .done(target): return .done
        case .rejected(target, let message): return .failed(message: message)
        case .unknown(target): return .unconfirmed
        default: return .failed(message: nil)
        }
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
        case .unknown(target): return await settleUnknownDelete(postID: postID)
        default: return .failed(message: nil)
        }
    }

    /// A delete with no answer: the post is read back as `SquareDetailView.verifyDeletion` does. Gone confirms it,
    /// still there frees the lock (the same request id may be sent again), a failed read keeps it unconfirmed.
    /// Never shown as done or failed without that read.
    private func settleUnknownDelete(postID: Int) async -> CheinSafetyResult {
        guard let session else { return .unconfirmed }
        let deletion = SquarePlayerDeletionHost.coordinator(session)
        do {
            _ = try await session.squareReader.squareDetail(route: SquareContentRoute(id: postID, generation: .communityV1))
            deletion.resolveUnknown(stillPresent: true)
            return .unconfirmed
        } catch {
            let gone: Bool = (error as? SquareReadFailure) == .unavailable || (error as? APIError) == .httpStatus(404)
            guard gone else { return .unconfirmed }
            deletion.resolveUnknown(stillPresent: false)
            return .done
        }
    }

    private func send(_ command: SocialActionCommand, postID: Int) async -> CheinSafetyResult {
        await send(command, target: .post(postID), postID: postID)
    }

    private func send(_ command: SocialActionCommand, target: SocialActionTarget, postID: Int) async -> CheinSafetyResult {
        guard postID > 0, let session else { return .failed(message: nil) }
        guard session.account != nil else { return .signedOut }
        let outcome = await session.socialActionCoordinator.sendImmediately(command, target: target, ownerID: owner)
        // A refusal keeps the server's own sentence (locks-1226); the page shows it only when it may.
        let refusal: String? = outcome == .rejected
            ? session.socialActionCoordinator.refusal(target: target, generation: command.requiredGeneration) : nil
        return Self.result(outcome, refusal: refusal)
    }

    /// No answer (timeout, lost connection, 5xx, unreadable body), or an earlier write of this target still without one
    /// (nothing new was sent), is not confirmed: the server may have applied it. Only a refusal is a failure.
    static func result(_ outcome: SquareInstantActionOutcome, refusal: String? = nil) -> CheinSafetyResult {
        switch outcome {
        case .confirmed: return .done
        case .signedOut: return .signedOut
        case .unknown: return .unconfirmed
        case .rejected: return .failed(message: refusal)
        case .notSent: return .failed(message: nil)
        }
    }
}

@MainActor
enum CheinCommunityLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinCommunityData).self, CheinCommunityLive(session: session))
    }
}
