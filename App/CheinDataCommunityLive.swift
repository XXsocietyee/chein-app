import Foundation
import CheinRoute
import L01Frame
import L06Messages
import L17Topics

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
            // The comment may sit on a later page of the replies (post-detail reads them page by page).
            guard let found = try await Self.findComment(commentID, route: route, reader: session.squareReader) else {
                return .failed(message: nil)
            }
            comment = found
        } catch {
            return .failed(message: nil)
        }
        guard post.id == postID, comment.memberID == viewer,
              let target = SquareDeletionTarget(post: post, comment: comment) else { return .failed(message: nil) }
        let deletion = SquarePlayerDeletionHost.coordinator(session)
        guard deletion.isAllowed(target) else { return .failed(message: nil) }
        await settleEarlierDelete(deletion, before: target)
        deletion.prepare(target)
        await deletion.confirm()
        switch deletion.phase {
        case .done(target): return .done
        case .rejected(target, let message): return .failed(message: message)
        case .unknown(target): return await settleUnknownCommentDelete(target, deletion: deletion)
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
        await settleEarlierDelete(deletion, before: target)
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

    /// A comment delete with no answer, read back the same way: not in the replies any more (or the post is gone) confirms
    /// it, still there frees the shared coordinator, a failed read keeps it unconfirmed.
    private func settleUnknownCommentDelete(_ target: SquareDeletionTarget, deletion: SquareDeletionCoordinator) async -> CheinSafetyResult {
        guard let session, case .comment(let postID, let commentID, _) = target else { return .unconfirmed }
        do {
            let found = try await Self.findComment(commentID, route: SquareContentRoute(id: postID, generation: .communityV1),
                                                   reader: session.squareReader)
            guard deletion.phase == .unknown(target) else { return .unconfirmed }
            let present: Bool = found.map { $0.lifecycle != "DELETED" } ?? false
            deletion.resolveUnknown(stillPresent: present)
            return present ? .unconfirmed : .done
        } catch {
            let gone: Bool = (error as? SquareReadFailure) == .unavailable || (error as? APIError) == .httpStatus(404)
            guard gone, deletion.phase == .unknown(target) else { return .unconfirmed }
            deletion.resolveUnknown(stillPresent: false)
            return .done
        }
    }

    /// An earlier delete whose read back failed still holds the one coordinator, which would refuse every other delete
    /// without a reason: it is read back once more before the next one.
    private func settleEarlierDelete(_ deletion: SquareDeletionCoordinator, before target: SquareDeletionTarget) async {
        guard case .unknown(let earlier) = deletion.phase, earlier != target else { return }
        switch earlier {
        case .post(let postID, _): _ = await settleUnknownDelete(postID: postID)
        case .comment: _ = await settleUnknownCommentDelete(earlier, deletion: deletion)
        }
    }

    /// The comment with its current version, page by page until the server has no further page.
    private static func findComment(_ commentID: Int, route: SquareContentRoute, reader: any SquareReading) async throws -> SquareComment? {
        var pageNumber: Int = 1
        while pageNumber <= 100 {
            let page: SquareCommentPage = try await reader.squareComments(route: route, pageNumber: pageNumber)
            if let found = page.items.first(where: { $0.id == commentID }) { return found }
            guard page.hasMore else { return nil }
            pageNumber += 1
        }
        return nil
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

/// 改编 on a live post's theme card, feed and post-detail (MP square/detail `goRemixTemplate`, post-card `remix` →
/// `topic-template-remix.js`): the template is copied through the app's one 用这个模板 client,
/// `L17TopicsData.l17UseTheme` (`POST api/template/topic-template/use`), which keeps one copy and one request id per
/// account and template and asks again with that id after no answer. No second client, no request of its own here.
extension CheinCommunityLive: L06PostTemplateRemix, L01PostTemplateRemix {
    private var themeUse: (any L17TopicsData)? { CheinData.resolve(L17TopicsData.self) }

    var remixesTemplates: Bool { themeUse?.l17ThemeUseOpen == true }

    func remixTemplate(topicID: Int) async -> L06TemplateRemixResult {
        guard let themeUse else { return .refused(message: nil) }
        let result: L17ThemeUseResult = await themeUse.l17UseTheme(id: topicID)
        return CheinTemplateRemixMapping.post(result)
    }

    func remixTemplate(topicID: Int) async -> L01TemplateRemixResult {
        guard let themeUse else { return .refused(message: nil) }
        let result: L17ThemeUseResult = await themeUse.l17UseTheme(id: topicID)
        return CheinTemplateRemixMapping.feed(result)
    }
}

/// The 用这个模板 client's answer as each page's own result, case by case.
enum CheinTemplateRemixMapping {
    static func post(_ result: L17ThemeUseResult) -> L06TemplateRemixResult {
        switch result {
        case .copied(let topicID): return .copied(topicID: topicID)
        case .signIn: return .signIn
        case .refused(let message): return .refused(message: message)
        case .unconfirmed: return .unconfirmed
        case .busy: return .busy
        }
    }

    static func feed(_ result: L17ThemeUseResult) -> L01TemplateRemixResult {
        switch result {
        case .copied(let topicID): return .copied(topicID: topicID)
        case .signIn: return .signIn
        case .refused(let message): return .refused(message: message)
        case .unconfirmed: return .unconfirmed
        case .busy: return .busy
        }
    }
}

@MainActor
enum CheinCommunityLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinCommunityData).self, CheinCommunityLive(session: session))
    }
}

/// post-detail's replies after the first page (MP square/detail `onReachBottom` → `getList(page_no + 1)`), read and kept
/// by the rules of the first page in `L06MessagesLive.postDetail`: the same reader (an old-square post from 我的收藏
/// through the saved list's own reader, GATE B2), deleted and empty comments left out, someone else's hidden ones too.
extension CheinCommunityLive: L06PostReplyPaging {
    func commentPage(postID: Int, community: Bool, page: Int) async -> L06LiveCommentPage? {
        guard postID > 0, page > 1, let session else { return nil }
        let route = SquareContentRoute(id: postID, generation: community ? .communityV1 : .legacySquare)
        let reader: any SquareReading = Self.commentReader(for: route, session: session)
        let read: SquareCommentPage
        do {
            read = try await reader.squareComments(route: route, pageNumber: page)
        } catch {
            return nil
        }
        let viewer: Int? = session.account?.id
        let deletion: SquareDeletionCoordinator = SquarePlayerDeletionHost.coordinator(session)
        var comments: [L06LiveComment] = []
        for comment in read.items {
            guard comment.lifecycle != "DELETED" else { continue }
            guard comment.approvalState == "VISIBLE" || comment.memberID == viewer else { continue }
            let body: String = comment.contents ?? ""
            guard !body.isEmpty else { continue }
            let own: Bool = viewer != nil && (viewer ?? 0) > 0 && comment.memberID == viewer
            let deletable: Bool = own && Self.offersDelete(comment, postID: postID, deletion: deletion)
            comments.append(L06LiveComment(id: comment.id, authorID: comment.memberID, authorName: comment.nickname ?? "",
                                           body: body, when: comment.createTime,
                                           likes: comment.likeCount, liked: comment.isLiked == 1,
                                           parentID: comment.parentID, rootID: comment.rootID,
                                           visible: comment.lifecycle == "PUBLISHED" && comment.approvalState == "VISIBLE",
                                           mine: own, deletable: deletable))
        }
        return L06LiveCommentPage(comments: comments, hasMore: read.hasMore)
    }

    /// The first page's reader rule (`L06MessagesLive.reader(for:session:)`).
    private static func commentReader(for route: SquareContentRoute, session: AppSession) -> any SquareReading {
        guard route.generation == .legacySquare else { return session.squareReader }
        let favorites: ProfileFavoritesReader = session.profileFavoritesReader
        guard let selection = favorites.selectPost(route, renderedScope: favorites.scope) else { return session.squareReader }
        return session.makeProfileFavoriteDetailReader(selection)
    }

    /// The first page's 删除 rule (`L06MessagesLive.offersDelete`, `SquareDeletionTarget(post:comment:)`): a versioned
    /// community comment of this post whose target the deletion writer allows.
    private static func offersDelete(_ comment: SquareComment, postID: Int, deletion: SquareDeletionCoordinator) -> Bool {
        guard comment.generation == .communityV1, comment.lifecycle != "DELETED", let version = comment.version else { return false }
        guard comment.communityPostID == nil || comment.communityPostID == postID else { return false }
        let target: SquareDeletionTarget = .comment(postID: postID, commentID: comment.id, expectedVersion: version)
        return deletion.isAllowed(target)
    }
}
