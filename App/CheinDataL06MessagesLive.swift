import Foundation
import SwiftUI
import CheinRoute
import L06Messages

/// Live data for L06Messages (im-list, post-detail, post-compose), built from the same AppSession readers
/// the retired screens used: `messagingReader` (SessionMessagingHome / MessagingHomeView),
/// `squareReader` (SessionSquareBrowserView detail) and `squareWorkspace()` (SquareWorkspaceView).
/// No new endpoints; every write goes through the existing SquareWorkspaceCoordinator.
@MainActor
final class L06MessagesLive: L06MessagesData {
    private weak var session: AppSession?

    // post-compose: the draft and review prepared for the current publish.
    private var composeCoordinator: SquareWorkspaceCoordinator?
    private var composeDraft: SquareWorkspaceDraft?
    private var composeReview: SquareWorkspaceReview?
    /// Drafts read for editing, by post id, so the edit keeps its version and lifecycle.
    private var editDrafts: [Int: SquareWorkspaceDraft] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var viewerName: String? {
        guard let name = session?.account?.nickname.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    // MARK: im-list

    func conversations() async -> CheinLoad<[L06LiveConversation]> {
        guard let session else { return .failed(message: "") }
        guard session.account != nil else { return .failed(message: "") }
        let reader: MessagingSessionReader = session.messagingReader
        do {
            let rows: [MessagingConversation] = try await reader.messagingConversations()
            if rows.isEmpty { return .empty }
            let mapped: [L06LiveConversation] = rows.map { Self.conversation($0) }
            return .loaded(mapped)
        } catch {
            return .failed(message: "")
        }
    }

    func chatDestination(conversationID: Int) -> AnyView? {
        guard conversationID > 0, let session, session.account != nil else { return nil }
        return session.socialConversationDestination(conversationID)
    }

    private static func conversation(_ row: MessagingConversation) -> L06LiveConversation {
        let kind: L06LiveConversationKind
        switch row.kind {
        case .direct: kind = .direct
        case .system: kind = .system
        case .merchant: kind = .merchant
        case .group: kind = .group
        case .unknown: kind = .other
        }
        let title: String = row.counterparty?.nickname ?? ""
        let peer: Int? = row.counterparty?.id.flatMap { $0 > 0 ? $0 : nil }
        return L06LiveConversation(id: row.id, kind: kind, title: title, peerID: peer,
                                   lastAt: L06MessagesLiveTime.date(row.lastMessageAt),
                                   unread: max(0, row.unread ?? 0), muted: row.muted ?? false)
    }

    // MARK: post-detail

    func postDetail(id: Int, community: Bool) async -> L06LivePostRead {
        guard id > 0, let session else { return .failed(.missing) }
        let reader: SquareSessionReader = session.squareReader
        let route = SquareContentRoute(id: id, generation: community ? .communityV1 : .legacySquare)
        let post: SquarePost
        do {
            post = try await reader.squareDetail(route: route)
        } catch {
            return .failed(Self.failure(error))
        }
        guard post.id == id else { return .failed(.missing) }
        let viewer: Int? = session.account?.id
        var comments: [L06LiveComment] = []
        var commentsFailed = false
        do {
            let page: SquareCommentPage = try await reader.squareComments(route: route, pageNumber: 1)
            for comment in page.items {
                guard comment.lifecycle != "DELETED" else { continue }
                guard comment.approvalState == "VISIBLE" || comment.memberID == viewer else { continue }
                let body: String = comment.contents ?? ""
                guard !body.isEmpty else { continue }
                comments.append(L06LiveComment(id: comment.id, authorID: comment.memberID, authorName: comment.nickname ?? "",
                                               body: body, when: comment.createTime,
                                               likes: comment.likeCount, liked: comment.isLiked == 1))
            }
        } catch {
            commentsFailed = true
        }
        let topic: String = post.clubName ?? post.referenceTitle ?? ""
        let live = L06LivePost(id: post.id, authorID: post.memberID, authorName: post.nickname ?? "", verified: post.verified,
                               topic: topic, body: post.contents ?? "", when: post.createTime,
                               likes: post.likeCount, comments: post.commentCount, reposts: post.repostCount,
                               liked: post.isLiked == 1, mine: viewer != nil && post.memberID == viewer,
                               canComment: post.viewerCanComment)
        return .loaded(L06LivePostDetail(post: live, comments: comments, commentsFailed: commentsFailed))
    }

    private static func failure(_ error: Error) -> L06LivePostFailure {
        if let read = error as? SquareReadFailure {
            switch read {
            case .unavailable: return .missing
            case .signInRequired: return .signInRequired
            case .communityRequired, .cityRequired, .topicRequired: return .closed
            case .server: return .network
            }
        }
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return .signInRequired
            case .httpStatus(let code): return code == 404 || code == 410 ? .missing : .network
            case .invalidRequest, .malformedResponse: return .missing
            default: return .network
            }
        }
        return .network
    }

    // MARK: post-compose

    func editablePost(id: Int) async -> CheinLoad<String> {
        guard id > 0, let session, let coordinator = session.squareWorkspace() else { return .failed(message: "") }
        var draft: SquareWorkspaceDraft?
        do {
            draft = try await coordinator.editableDraft(postID: id, lane: .communityV1)
        } catch {
            draft = try? await coordinator.editableDraft(postID: id, lane: .legacy)
        }
        guard let draft else { return .failed(message: "") }
        editDrafts[id] = draft
        return .loaded(draft.body)
    }

    func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?, images: [L06PostComposeImage]) async -> L06PostComposePrepared {
        await preparePost(body: body, visibility: visibility, editingPostID: editingPostID, images: images, progress: { _, _ in })
    }

    func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?, images: [L06PostComposeImage],
                     progress: @escaping @MainActor (_ started: Int, _ total: Int) -> Void) async -> L06PostComposePrepared {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = session.squareWorkspace() else { return .signedOut }
        guard coordinator.grants.live else { return .unavailable }
        composeReview = nil
        composeDraft = nil
        composeCoordinator = coordinator

        var draft: SquareWorkspaceDraft
        let lane: SquareWorkspaceLane
        if let editingPostID {
            guard let source = editDrafts[editingPostID] else { return .invalid }
            draft = source
            draft.body = body
            lane = source.sourceLane ?? .communityV1
        } else {
            draft = SquareWorkspaceDraft(body: body)
            switch visibility {
            case .everyone:
                // Community posts need the guideline grant; otherwise the public legacy lane, like the old workspace default.
                lane = coordinator.grants.legal ? .communityV1 : .legacy
            case .followers:
                guard coordinator.grants.legal else { return .unavailable }
                draft.audience = "FOLLOWERS"
                lane = .communityV1
            case .onlyMe:
                guard coordinator.grants.legal else { return .unavailable }
                draft.audience = "PRIVATE"
                lane = .communityV1
            case .clubMembers:
                // COMMUNITY needs a community id, which the compose sheet does not pick.
                return .invalid
            }
        }
        if !images.isEmpty {
            guard coordinator.grants.media, images.count <= 6 else { return .invalid }
            var current = 0
            do {
                var uploaded: [SquareWorkspaceMedia] = []
                for (index, image) in images.enumerated() {
                    current = index + 1
                    progress(current, images.count)
                    try Task.checkCancellation()
                    let media = try await coordinator.upload(
                        bytes: image.data,
                        mimeType: image.mimeType,
                        lane: lane,
                        workflowID: "\(draft.workflowID)-\(index)",
                        explicitIntent: true
                    )
                    uploaded.append(media)
                }
                draft.media = uploaded
            } catch let failure as SquareWorkspaceFailure {
                switch failure {
                case .invalid, .missingMediaProof: return .invalid
                case .disabled: return .unavailable
                case .sessionChanged: return .signedOut
                default: return .failed(message: Self.uploadFailure(failure, index: current, total: images.count))
                }
            } catch is CancellationError {
                return .failed(message: "")
            } catch {
                return .failed(message: Self.uploadFailure(error, index: current, total: images.count))
            }
        }
        do {
            let review: SquareWorkspaceReview = try await coordinator.prepare(draft, lane: lane)
            composeDraft = draft
            composeReview = review
            if let guideline = review.guideline {
                let text: String = String(data: guideline.raw, encoding: .utf8) ?? ""
                return .ready(guideline: L06PostComposeGuideline(id: guideline.id, text: Self.guidelineText(text)))
            }
            return .ready(guideline: nil)
        } catch let failure as SquareWorkspaceFailure {
            switch failure {
            case .invalid, .missingMediaProof: return .invalid
            case .disabled: return .unavailable
            case .sessionChanged: return .signedOut
            default: return .failed(message: "")
            }
        } catch {
            return .failed(message: "")
        }
    }

    func confirmPost(acceptGuideline: Bool) async -> L06PostComposeResult {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = composeCoordinator, let review = composeReview, let draft = composeDraft else { return .stale }
        guard coordinator === session.squareWorkspace() else {
            cancelPost()
            return .signedOut
        }
        do {
            try await coordinator.confirm(review, unchangedDraft: draft, acceptCurrentGuideline: acceptGuideline)
            composeReview = nil
            composeDraft = nil
            if let id = draft.postID { editDrafts[id] = nil }
            let lifecycle: String = coordinator.lastPost?.lifecycle ?? ""
            if lifecycle == "PUBLISHED" || review.lane == .legacy { return .published }
            return .underReview
        } catch let failure as SquareWorkspaceFailure {
            composeReview = nil
            switch failure {
            case .staleReview, .pending: return .stale
            case .disabled: return .unavailable
            case .sessionChanged: return .signedOut
            default: return .failed(message: "")
            }
        } catch {
            composeReview = nil
            return .failed(message: "")
        }
    }

    /// V17: what the upload actually hit, instead of a bare 发布失败 (`uploadOSS` 503 arrives as a dropped mutation).
    private static func uploadFailure(_ error: Error, index: Int, total: Int) -> String {
        let which = total > 1 ? cheinLiveText("chein.live.upload.photoOf \(max(1, index)) \(total)") : cheinLiveText("chein.live.upload.photo")
        let reason: String
        if case .rejected(let code)? = error as? SquareWorkspaceFailure {
            reason = cheinLiveText("chein.live.upload.rejected \(String(code))")
        } else if (error as? SquareWorkspaceFailure) == .pending {
            reason = cheinLiveText("chein.live.upload.pending")
        } else if error is URLError {
            reason = cheinLiveText("chein.live.upload.offline")
        } else {
            reason = cheinLiveText("chein.live.upload.busy")
        }
        return cheinLiveText("chein.live.upload.failed \(which) \(reason)")
    }

    func cancelPost() {
        composeCoordinator?.cancelReview()
        composeReview = nil
        composeDraft = nil
    }

    /// The guideline payload is JSON; show its readable text field when there is one, else the raw text.
    private static func guidelineText(_ raw: String) -> String {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return raw }
        for key in ["content", "body", "text", "summary", "title"] {
            if let value = object[key] as? String, !value.isEmpty { return value }
        }
        if let inner = object["data"] as? [String: Any] {
            for key in ["content", "body", "text", "summary", "title"] {
                if let value = inner[key] as? String, !value.isEmpty { return value }
            }
        }
        return ""
    }
}

/// Server times arrive as text without a declared zone; read them as Shanghai time like the old screens.
enum L06MessagesLiveTime {
    static func date(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        if let seconds = Double(raw), seconds > 0 {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1000 : seconds)
        }
        let iso = ISO8601DateFormatter()
        if let value = iso.date(from: raw) { return value }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let value = iso.date(from: raw) { return value }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss"] {
            formatter.dateFormat = format
            if let value = formatter.date(from: raw) { return value }
        }
        return nil
    }
}

@MainActor
enum L06MessagesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any L06MessagesData).self, L06MessagesLive(session: session))
    }
}
