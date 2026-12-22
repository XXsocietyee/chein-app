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
    /// u3 消息: read, mute, hide, notices and invitations (see the u3 im-list MARK below).
    let u3Lists: U3ImListLive

    init(session: AppSession) {
        self.session = session
        self.u3Lists = U3ImListLive(session: session)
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
            // 移除 only where Core's menu offers hide (not for groups, QA-244) and the path is issued.
            let mapped: [L06LiveConversation] = rows.map { row in
                let hide = IMSafetyMenu(conversation: row, blockedByMe: nil).items.contains(.hide)
                    && session.imSafetyCoordinator(for: row.id)?.permits(.hide(conversationID: row.id)) == true
                return Self.conversation(row, canRemove: hide)
            }
            return .loaded(mapped)
        } catch {
            return .failed(message: "")
        }
    }

    func chatDestination(conversationID: Int) -> AnyView? {
        guard conversationID > 0, let session, session.account != nil else { return nil }
        return session.socialConversationDestination(conversationID)
    }

    private static func conversation(_ row: MessagingConversation, canRemove: Bool) -> L06LiveConversation {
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
        // Same address check as the old screen's IMRemoteAvatar; the system account keeps its letter.
        let avatar: URL? = kind == .system ? nil : IMRemoteAvatar<EmptyView>.url(row.counterparty?.avatar)
        return L06LiveConversation(id: row.id, kind: kind, title: title, peerID: peer,
                                   lastAt: L06MessagesLiveTime.date(row.lastMessageAt),
                                   unread: max(0, row.unread ?? 0), muted: row.muted ?? false, avatar: avatar, canRemove: canRemove)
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

// MARK: - u3 im-list · live actions, notices, invitations (U3ImListView finds them through `L06Live.data`)

/// The u3 消息 page reads `L06Live.data as? U3ImListActions` (and the live notice / invitation protocols), so the
/// registered `L06MessagesLive` adopts them and hands each call to `U3ImListLive`.
extension L06MessagesLive: U3ImListActions, U3ImListLiveNotices, U3ImListLiveInvites {
    func markRead(conversationID: Int) async -> Bool { await u3Lists.markRead(conversationID) }
    func setMuted(conversationID: Int, muted: Bool) async -> Bool { await u3Lists.setMuted(muted, conversationID: conversationID) }
    func delete(conversationID: Int) async -> Bool { await u3Lists.hide(conversationID) }

    func liveNotices() async -> CheinLoad<[U3ImListLiveNotice]> { await u3Lists.notices() }
    func liveFollowBack(personID: String) async -> Bool { false }

    var answersInvitations: Bool { false }
    func liveInvitations(sent: Bool) async -> CheinLoad<[U3ImListLiveInvite]> { await u3Lists.invitations(sent: sent) }
    func answerInvitation(id: Int, accept: Bool) async -> Bool { false }
}

/// Same engine and the same review-and-confirm ways as `U3ChatLiveAdapter`: `imExpandedCoordinator` for read and mute,
/// `imSafetyCoordinator` for hide (`api/im/delete`, this person's list only), `messagingReader` for the notices (the
/// reader `L02DiscoverSocialLive.notices()` uses) and `cooperationReader.inviteList()` (`api/coop/list`) for invitations.
/// True only when the server's answer proves the change. Everything held is dropped when the session key changes.
@MainActor
final class U3ImListLive {
    private weak var session: AppSession?
    private var key: String?
    private var rows: [Int: MessagingConversation] = [:]
    private var rowsReadAt: Date?
    private var invites: CooperationInvites?
    private var invitesReadAt: Date?
    /// One list read serves the calls of one moment (the page reads received and sent invitations back to back).
    static let freshFor: TimeInterval = 5

    init(session: AppSession?) {
        self.session = session
    }

    /// Only the account, as `U3ChatLiveAdapter.accountKey`: the read approval inside `messagingViewIdentity` is reissued
    /// every hour for the same person, and that must not drop what is held (above all the send progress).
    private var sessionKey: String { session?.account.map { String($0.id) } ?? "" }

    private func sync() {
        let now = sessionKey
        guard key != now else { return }
        key = now
        rows = [:]
        rowsReadAt = nil
        invites = nil
        invitesReadAt = nil
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && sessionKey == captured }

    private func row(_ id: Int) async -> MessagingConversation? {
        if let at = rowsReadAt, Date().timeIntervalSince(at) < Self.freshFor, let row = rows[id] { return row }
        guard let session, session.account != nil else { return nil }
        let captured = sessionKey
        guard let list = try? await session.messagingReader.messagingConversations(), still(captured) else { return nil }
        remember(list)
        return rows[id]
    }

    private func remember(_ list: [MessagingConversation]) {
        rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        rowsReadAt = Date()
    }

    // MARK: Read, mute, hide

    func markRead(_ id: Int) async -> Bool {
        sync()
        guard id > 0, let session, session.account != nil,
              let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return false }
        let captured = sessionKey
        if owner.canReviewOrdinaryRead {
            guard owner.reviewOrdinaryRead() else { return false }
            await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
            guard still(captured) else { return false }
            if case .acknowledged(.read) = owner.visibleState { return true }
            if case .reviewing = owner.visibleState { owner.cancelReview() }
            return false
        }
        // Same as MessagingHistoryView.markReadAfterFirstPage: the plain read when the reviewed one is not issued.
        guard let writer = owner.writer as? IMExpandedWriter, writer.canWriteInboxConversationRead else { return false }
        do {
            try await writer.markInboxConversationRead(conversationID: id)
        } catch {
            return false
        }
        return still(captured)
    }

    func setMuted(_ muted: Bool, conversationID id: Int) async -> Bool {
        sync()
        guard id > 0, let session, session.account != nil,
              let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured else { return false }
        let captured = sessionKey
        let current = await row(id)
        guard still(captured) else { return false }
        let mutation = IMMutation.mute(conversationID: id, muted: muted)
        guard IMConversationReplyPolicy(conversationID: id, conversation: current).permits(mutation), owner.review(mutation) else { return false }
        await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return false }
        switch owner.visibleState {
        case .acknowledged(.muted(let applied)):
            rowsReadAt = nil
            return applied == muted
        case .reviewing:
            owner.cancelReview()
            return false
        default:
            // Unknown or refused: the page puts the old state back; the chat's own screen can read it again.
            return false
        }
    }

    /// `api/im/delete` hides the chat from this person's list only; the next message brings it back.
    func hide(_ id: Int) async -> Bool {
        sync()
        guard id > 0, let session, session.account != nil, let owner = session.imSafetyCoordinator(for: id) else { return false }
        let captured = sessionKey
        let current = await row(id)
        guard still(captured), IMSafetyMenu(conversation: current, blockedByMe: nil).items.contains(.hide),
              owner.permits(.hide(conversationID: id)) else { return false }
        owner.cancelReview()
        guard owner.review(.hide(conversationID: id)) else { return false }
        await owner.confirm()
        guard still(captured) else { return false }
        if case .outcomeUnknown = owner.visibleState {
            // Read back (the row is absent), never assumed.
            await owner.verify()
            guard still(captured) else { return false }
        }
        if case .acknowledged = owner.visibleState {
            rows[id] = nil
            return true
        }
        return false
    }

    // MARK: Notices (the rows `notifications` shows under 系统: system and merchant conversations)

    func notices() async -> CheinLoad<[U3ImListLiveNotice]> {
        sync()
        guard let session, session.account != nil else { return .failed(message: "") }
        let reader: MessagingSessionReader = session.messagingReader
        guard reader.isConfigured else { return .failed(message: "") }
        let captured = sessionKey
        let list: [MessagingConversation]
        do {
            list = try await reader.messagingConversations()
        } catch {
            return .failed(message: "")
        }
        guard still(captured) else { return .failed(message: "") }
        remember(list)
        let notes: [U3ImListLiveNotice] = list.compactMap(Self.notice)
        return notes.isEmpty ? .empty : .loaded(notes)
    }

    /// The last-message text stays out on purpose (it can hold a recalled message); the page names the kind instead.
    static func notice(_ row: MessagingConversation) -> U3ImListLiveNotice? {
        let kind: U3ImListLiveNotice.Kind
        switch row.kind {
        case .system, .unknown: kind = .system
        case .merchant: kind = .merchant
        case .direct, .group: return nil
        }
        return U3ImListLiveNotice(conversationID: row.id, kind: kind, name: row.counterparty?.nickname ?? "",
                                  at: L06MessagesLiveTime.date(row.lastMessageAt), unread: (row.unread ?? 0) > 0)
    }

    // MARK: Co-operation invitations (read only: `api/coop/handle` is not dispatched in production)

    func invitations(sent: Bool) async -> CheinLoad<[U3ImListLiveInvite]> {
        sync()
        guard let session, session.account != nil else { return .failed(message: "") }
        let reader = session.cooperationReader
        guard reader.isConfigured, reader.isAuthenticated else { return .failed(message: "") }
        let list: CooperationInvites
        if let invites, let at = invitesReadAt, Date().timeIntervalSince(at) < Self.freshFor {
            list = invites
        } else {
            let captured = sessionKey
            do {
                list = try await reader.inviteList()
            } catch {
                return .failed(message: "")
            }
            guard still(captured) else { return .failed(message: "") }
            invites = list
            invitesReadAt = Date()
        }
        let mapped: [U3ImListLiveInvite] = list.rows(sent ? .sent : .received).compactMap { Self.invite($0, sent: sent) }
        return mapped.isEmpty ? .empty : .loaded(mapped)
    }

    /// Status 0 waiting · 1 accepted · 2 declined · 5 expired. Cancelled (3), replaced (4) and unknown states have no
    /// label on the page yet and are left out rather than shown as something they are not.
    static func invite(_ row: CooperationInvite, sent: Bool) -> U3ImListLiveInvite? {
        let status: U3ImListLiveInvite.Status
        switch row.status {
        case 0: status = .waiting
        case 1: status = .accepted
        case 2: status = .declined
        case 5: status = .expired
        default: return nil
        }
        let partner = row.partner?.name ?? row.partner?.leaderName ?? ""
        return U3ImListLiveInvite(id: row.id, sent: sent, partner: partner, topic: row.topicName ?? "",
                                  topicID: row.topicId.flatMap { $0 > 0 ? $0 : nil }, status: status,
                                  at: row.createTime?.date, message: row.message)
    }
}

// MARK: - u3 send-to-chat (U3SendToChatData)

/// 发给朋友 on the existing engine: `messagingReader` for the chats and their block flags, `imExpandedCoordinator`
/// (`reviewRoute` / `review(.send(.route))` + `confirm`, as `MessagingHistoryView.sendPickedRoute`) for the route card,
/// `messageSender(for:)` (`MessageActionCoordinator`) for text, and `api/im/send-receipt` reads after a timeout.
/// The page's client id is the route card's `client_message_id` (dashes taken out, as Core requires 32 hex). The text
/// sender makes its own id; this class remembers it per page id, so a retry asks the engine about that same message
/// and never starts a new one (see `sendText`).
@MainActor
final class U3SendToChatLive: U3SendToChatData {
    private weak var session: AppSession?
    private var key: String?
    private var rows: [Int: MessagingConversation] = [:]
    private var ledger = IMSendRecoveryLedger()
    /// Per page client id: which parts the server acknowledged, and the text sender's id once the text started.
    private var progress: [String: U3SendToChatProgress] = [:]
    /// Route card ids this sheet put on the wire. Only these may be let go of after a refusal; a refused send that
    /// started elsewhere (the chat's own screen) is shown there as a held row and is never touched from here.
    private var cardWires: Set<String> = []
    /// Page ids from an earlier session key: their outcome can no longer be read, so they are never sent again.
    private var retired: Set<String> = []
    private var inFlight: Set<Int> = []

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    /// The state now (the app's `NWPathMonitor` feeds it), read again on every tap.
    var isOffline: Bool { !SharedNetworkReachabilityState.shared.isOnline }
    var cards: U3SendToChatCards { .routeOnly }
    var searchesServer: Bool { false }

    /// Only the account, as `U3ChatLiveAdapter.accountKey`: the read approval inside `messagingViewIdentity` is reissued
    /// every hour for the same person, and that must not drop what is held (above all the send progress).
    private var sessionKey: String { session?.account.map { String($0.id) } ?? "" }

    private func sync() {
        let now = sessionKey
        guard key != now else { return }
        key = now
        rows = [:]
        retired.formUnion(progress.keys)
        progress = [:]
        cardWires = []
        inFlight = []
        ledger.invalidate()
        ledger = IMSendRecoveryLedger()
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && sessionKey == captured }

    private var owner: String { String(session?.account?.id ?? 0) }

    // MARK: Chats

    func recentChats(limit: Int) async throws -> [U3SendToChatChat] {
        sync()
        guard let session, session.account != nil else { throw APIError.unauthorized }
        let reader: MessagingSessionReader = session.messagingReader
        let captured = sessionKey
        let list = try await reader.messagingConversations()
        guard still(captured) else { throw APIError.unauthorized }
        rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        let open = list.filter { row in
            guard row.kind != .system, row.kind != .unknown,
                  IMConversationReplyPolicy(conversationID: row.id, conversation: row).permitsReply else { return false }
            return session.messageSender(for: row.id) != nil || session.imExpandedCoordinator(for: row.id)?.writer.isConfigured == true
        }
        let newest = open.enumerated().sorted { a, b in
            let x = L06MessagesLiveTime.date(a.element.lastMessageAt), y = L06MessagesLiveTime.date(b.element.lastMessageAt)
            switch (x, y) {
            case let (x?, y?): return x != y ? x > y : a.offset < b.offset
            case (.some, .none): return true
            case (.none, .some): return false
            case (.none, .none): return a.offset < b.offset
            }
        }.map(\.element).prefix(max(0, limit))
        // Listed at once. The list carries no block flag: `send` reads that chat's newest page anyway and refuses a
        // blocked one, with nothing sent.
        return newest.map(Self.chat)
    }

    func searchChats(_ query: String) async throws -> [U3SendToChatChat] { [] }

    static func chat(_ row: MessagingConversation) -> U3SendToChatChat {
        let name = (row.counterparty?.nickname ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let picture = IMRemoteAvatar<EmptyView>.url(row.counterparty?.avatar).map { U3SendToChatPicture.remote($0) }
        return U3SendToChatChat(id: String(row.id), name: name.isEmpty ? cheinLiveText("chein.live.player.fallbackName") : name,
                                isGroup: row.kind == .group, picture: picture)
    }

    /// The only place Core names a team chat: `supportsGroupPolls` with a `team_<id>` bizKey (as `U3ChatLiveAdapter`).
    static func isTeam(_ row: MessagingConversation?) -> Bool {
        guard let row, row.kind == .group else { return false }
        return row.supportsGroupPolls && (row.counterparty?.bizKey ?? "").hasPrefix("team_")
    }

    /// The page makes a lowercased UUID; Core's `client_message_id` is the same 32 hex digits without dashes.
    static func wireID(_ pageID: String) -> String? {
        let raw = pageID.lowercased().replacingOccurrences(of: "-", with: "")
        guard raw.count == 32, raw.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
        return raw
    }

    // MARK: Sending (one chat at a time; the page sends its chats one after the other)

    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome {
        sync()
        guard let session, session.account != nil, let id = Int(message.conversationID), id > 0,
              let wire = Self.wireID(message.clientID) else { return .failed }
        if retired.contains(message.clientID) { return .timedOut }
        guard !inFlight.contains(id) else { return .failed }
        inFlight.insert(id)
        defer { inFlight.remove(id) }
        let captured = sessionKey

        let topic: Int?
        let text: String
        let note = message.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch message.payload {
        case .route(let raw):
            guard let value = Int(raw), value > 0 else { return .failed }
            topic = value
            text = note
        case .text(let line):
            topic = nil
            text = [line.trimmingCharacters(in: .whitespacesAndNewlines), note].filter { !$0.isEmpty }.joined(separator: "\n")
        case .card, .picture:
            // No Core call sends an event / club card, or a picture the page holds (bundled or an earlier URL).
            return .failed
        }
        var state = progress[message.clientID] ?? U3SendToChatProgress(hasCard: topic != nil, text: text)
        guard !state.finished else { return .sent }
        // Every stop below sends nothing new: `failed` while nothing of this send left the phone, else `timedOut`.

        if rows[id] == nil, let list = try? await session.messagingReader.messagingConversations() {
            guard still(captured) else { return state.stopOutcome }
            rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        }
        let row = rows[id]
        guard let row, IMConversationReplyPolicy(conversationID: id, conversation: row).permitsReply, row.kind != .system else { return state.stopOutcome }
        // A route card from inside a game never goes into a team chat; a theme shared by hand from its page may.
        if topic != nil, message.kind != .theme, Self.isTeam(row) { return state.stopOutcome }

        // A fresh newest page: the text sender may only send after a current-account history read, and it re-checks
        // the block flags.
        guard let page = try? await session.messagingReader.messagingMessages(conversationID: id, cursor: 0), still(captured) else {
            return state.stopOutcome
        }
        if page.blocked == true || page.blockedByMe == true { return state.stopOutcome }

        // The text sender keeps one open message per chat; if it is busy the card does not go out alone either.
        if !state.textDone, state.textWireID == nil {
            guard let sender = session.messageSender(for: id) else { return state.stopOutcome }
            switch sender.visibleState {
            case .sending, .outcomeUnknown, .closed: return state.stopOutcome
            default: break
            }
        }

        if !state.cardDone, let topic {
            let outcome = await sendCard(topic: topic, wire: wire, started: state.cardStarted, conversationID: id, captured: captured)
            // Sent or without an answer: from now on only that same message. A refused card was never stored.
            state.cardStarted = state.cardStarted || outcome != .failed
            progress[message.clientID] = state
            guard outcome == .sent else { return outcome }
            state.cardDone = true
            progress[message.clientID] = state
        }
        if !state.textDone {
            let outcome = await sendText(&state, pageID: message.clientID, conversationID: id, captured: captured)
            progress[message.clientID] = state
            guard outcome == .sent else { return outcome }
            state.textDone = true
        }
        progress[message.clientID] = state
        return .sent
    }

    private func sendCard(topic: Int, wire: String, started: Bool, conversationID id: Int, captured: String) async -> U3SendToChatOutcome {
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured else { return .failed }
        let authorized: () -> Bool = { [weak self] in self?.still(captured) ?? false }
        if started {
            switch owner.visibleState {
            case .outcomeUnknown(.send(let intent)) where intent.clientMessageID == wire: break
            case .rejected(.send(let intent)) where intent.clientMessageID == wire: break
            default:
                // The engine no longer holds this card: only its receipt is read. A card without an answer is never
                // sent as a new one.
                return await readCard(topic: topic, wire: wire, owner: owner, conversationID: id, captured: captured)
            }
        }
        if case .rejected(.send(let intent)) = owner.visibleState, intent.clientMessageID != wire {
            // An earlier share from this sheet that the server refused: let exactly that one go, then review this card.
            // A refused send this sheet did not start is held in the chat; nothing is sent from here.
            guard cardWires.contains(intent.clientMessageID), owner.discardRefusedSend(clientMessageID: intent.clientMessageID) else {
                return .failed
            }
            cardWires.remove(intent.clientMessageID)
        }
        switch owner.visibleState {
        case .outcomeUnknown(.send(let intent)) where intent.clientMessageID == wire:
            // A retry of this same card: the receipt first; the same id goes out again only on a miss.
            if owner.canRecoverRoute { await owner.recoverRoute() }
            if case .outcomeUnknown = owner.visibleState { await owner.retryUnchanged() }
            return finishCard(owner, wire: wire, conversationID: id)
        case .rejected(.send(let intent)) where intent.clientMessageID == wire:
            await owner.retryUnchanged()
            return finishCard(owner, wire: wire, conversationID: id)
        case .idle, .acknowledged:
            break
        default:
            // Something else is open on this chat (its own screen): nothing is sent from here.
            return .failed
        }
        if owner.writer.canSendRoute && owner.writer.canReadRouteShareSource {
            await owner.reviewRoute(topicID: topic)
            guard authorized(), case .reviewing = owner.visibleState, let source = owner.selectedRouteShareSource,
                  let intent = try? IMOutgoingIntent(scope: owner.scope, payload: .route(topicID: source.topicID), clientMessageID: wire),
                  owner.review(.send(intent)) else {
                owner.cancelReview()
                return .failed
            }
        } else {
            guard let intent = try? IMOutgoingIntent(scope: owner.scope, payload: .route(topicID: topic), clientMessageID: wire),
                  owner.review(.send(intent)) else { return .failed }
        }
        _ = ledger.begin(owner: self.owner, conversation: String(id), id: wire)
        cardWires.insert(wire)
        await owner.confirm(stillAuthorized: authorized)
        guard authorized() else { return .timedOut }
        return finishCard(owner, wire: wire, conversationID: id)
    }

    /// Read-only `api/im/send-receipt` for a card the engine let go of.
    private func readCard(topic: Int, wire: String, owner: IMExpandedCoordinator, conversationID id: Int, captured: String) async -> U3SendToChatOutcome {
        guard owner.writer.canRecoverRoute,
              let intent = try? IMOutgoingIntent(scope: owner.scope, payload: .route(topicID: topic), clientMessageID: wire) else { return .timedOut }
        let found: MessagingMessage?
        do {
            found = try await owner.writer.recoverRoute(intent, expectedIdentity: owner.scope.identity)
        } catch {
            return .timedOut
        }
        guard still(captured), found != nil else { return .timedOut }
        complete(wire, conversationID: id)
        return .sent
    }

    private func finishCard(_ owner: IMExpandedCoordinator, wire: String, conversationID id: Int) -> U3SendToChatOutcome {
        switch owner.visibleState {
        case .acknowledged(.sent(_)):
            owner.finishRouteResult()
            complete(wire, conversationID: id)
            return .sent
        case .reviewing:
            owner.cancelReview()
            return .failed
        case .rejected, .closed, .idle:
            return .failed
        default:
            // Submitting or unknown: no answer, so not confirmed (never sent, never failed).
            return .timedOut
        }
    }

    /// `MessageActionCoordinator.sendNew` makes the text's client id itself. Once the text started, that id is kept with
    /// the page id: a retry uses `retry` (send-receipt first, then the same id), and when the engine no longer holds it the
    /// receipt is only read. The text is never started a second time for the same page id.
    private func sendText(_ state: inout U3SendToChatProgress, pageID: String, conversationID id: Int, captured: String) async -> U3SendToChatOutcome {
        // No reader identity while signed in is the hourly read approval between issues: try again, never "not sent"
        // for a text (or card) that already left the phone.
        guard let session, let sender = session.messageSender(for: id), let identity = session.messagingReader.identity else {
            return state.stopOutcome
        }
        if let wire = state.textWireID {
            if sender.pendingClientMessageID == wire {
                switch sender.visibleState {
                case .acknowledged:
                    complete(wire, conversationID: id)
                    return .sent
                case .sending:
                    return .timedOut
                case .outcomeUnknown, .rejected:
                    let ok = await sender.retry(conversationReady: true, expectedIdentity: identity)
                    guard still(captured) else { return .timedOut }
                    return textOutcome(sender, ok: ok, wire: wire, conversationID: id)
                case .idle, .closed:
                    return .failed
                }
            }
            return await readText(state.text, wire: wire, conversationID: id, captured: captured) == true ? .sent : .timedOut
        }
        let before = sender.pendingClientMessageID
        let ok = await sender.sendNew(state.text, conversationReady: true, expectedIdentity: identity)
        // sendNew makes a new client id only when the message actually started.
        guard let wire = sender.pendingClientMessageID, wire != before else { return .failed }
        state.textWireID = wire
        _ = ledger.begin(owner: owner, conversation: String(id), id: wire)
        guard still(captured) else { return .timedOut }
        return textOutcome(sender, ok: ok, wire: wire, conversationID: id)
    }

    private func textOutcome(_ sender: MessageActionCoordinator, ok: Bool, wire: String, conversationID id: Int) -> U3SendToChatOutcome {
        switch sender.visibleState {
        case .acknowledged where ok:
            complete(wire, conversationID: id)
            return .sent
        case .rejected, .closed:
            return .failed
        default:
            return .timedOut
        }
    }

    /// Read-only `api/im/send-receipt` for a text. nil when it could not be read.
    private func readText(_ text: String, wire: String, conversationID id: Int, captured: String) async -> Bool? {
        guard let session, let identity = session.messagingReader.identity,
              let intent = try? MessageTextIntent(conversationID: id, content: text, clientMessageID: wire) else { return nil }
        let found: MessagingMessage?
        do {
            found = try await session.messageWriter.readSent(intent, expectedIdentity: identity)
        } catch {
            return nil
        }
        guard still(captured) else { return nil }
        if found != nil { complete(wire, conversationID: id) }
        return found != nil
    }

    private func complete(_ wire: String, conversationID id: Int) {
        if let receipt = ledger.pending(owner: owner, conversation: String(id)).first(where: { $0.id == wire }) {
            _ = ledger.complete(receipt)
        }
    }

    /// After a timeout: reads the receipts only. True when every part is on the server, nil when that is not known.
    func arrived(_ message: U3SendToChatOutgoing) async -> Bool? {
        sync()
        guard let session, let id = Int(message.conversationID), let wire = Self.wireID(message.clientID),
              var state = progress[message.clientID] else { return nil }
        let captured = sessionKey
        if !state.cardDone {
            guard let owner = session.imExpandedCoordinator(for: id), case .outcomeUnknown(.send(let intent)) = owner.visibleState,
                  intent.clientMessageID == wire, owner.canRecoverRoute else { return nil }
            await owner.recoverRoute()
            guard still(captured), case .acknowledged(.sent(_)) = owner.visibleState else { return nil }
            owner.finishRouteResult()
            complete(wire, conversationID: id)
            state.cardDone = true
            progress[message.clientID] = state
        }
        if !state.textDone {
            guard let textWire = state.textWireID,
                  await readText(state.text, wire: textWire, conversationID: id, captured: captured) == true else { return nil }
            state.textDone = true
            progress[message.clientID] = state
            // Settle the chat's own sender: its retry reads the same receipt first and does not post again.
            if let sender = session.messageSender(for: id), sender.pendingClientMessageID == textWire,
               sender.visibleState == .outcomeUnknown, let identity = session.messagingReader.identity {
                _ = await sender.retry(conversationReady: true, expectedIdentity: identity)
            }
        }
        return true
    }
}

// MARK: - u3 chat-photos (U3ChatPhotosData)

/// 照片 over the message reader: the newest page, then older pages (`MessagingHistory` checks every page and keeps the
/// cursor). Pictures are read through `socialMessageMediaReader` as `U3ChatLiveAdapter.picture` does. Withheld and
/// recalled messages carry no picture (`SocialMessageMedia` needs a visible payload); when the newest page says this
/// account blocked the other person, nothing they sent is shown. No total: the server has no media list.
@MainActor
final class U3ChatPhotosLive: U3ChatPhotosData {
    private weak var session: AppSession?
    private var key: String?
    private var histories: [Int: MessagingHistory] = [:]
    private var peerBlocked: [Int: Bool] = [:]
    private var blockedSenders: Set<String> = []
    private var media: [String: SocialMessageMedia] = [:]

    init(session: AppSession) {
        self.session = session
    }

    /// Only the account, as `U3ChatLiveAdapter.accountKey`: the read approval inside `messagingViewIdentity` is reissued
    /// every hour for the same person, and that must not drop what is held (above all the send progress).
    private var sessionKey: String { session?.account.map { String($0.id) } ?? "" }

    private func sync() {
        let now = sessionKey
        guard key != now else { return }
        key = now
        histories = [:]
        peerBlocked = [:]
        blockedSenders = []
        media = [:]
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && sessionKey == captured }

    func photosSource(conversationID: String) -> (any U3ChatPhotosSource)? {
        sync()
        // Only a signed-in account is required: the hourly read approval can be between issues for a moment, and a
        // read then fails and is retried by the page; it never means signed out.
        guard let id = Int(conversationID), id > 0, let session, session.account != nil else { return nil }
        let captured = sessionKey
        // One message page per call: the store reads on by itself when a page brings no picture, so the source never loops.
        return U3ChatPhotosMessagesSource(loaded: [], maxFetchesPerPage: 1, fetchOlder: { [weak self] before, _ in
            guard let self else { throw CancellationError() }
            return try await self.batch(conversationID: id, before: before, captured: captured)
        })
    }

    func blockedSenderIDs() -> Set<String> {
        sync()
        return blockedSenders
    }

    func batch(conversationID id: Int, before: String?, captured: String) async throws -> U3ChatPhotosMessageBatch {
        sync()
        guard still(captured), let session else { throw APIError.unauthorized }
        let reader: MessagingSessionReader = session.messagingReader
        var history: MessagingHistory
        let page: MessagingPage
        if let before {
            guard let cursor = Int(before), let held = histories[id] else { throw APIError.invalidRequest }
            history = held
            page = try await reader.messagingMessages(conversationID: id, cursor: cursor)
            guard still(captured) else { throw APIError.unauthorized }
            try history.prepend(page, requestedCursor: cursor)
        } else {
            history = MessagingHistory(conversationID: id)
            page = try await reader.messagingMessages(conversationID: id, cursor: 0)
            guard still(captured) else { throw APIError.unauthorized }
            try history.replace(with: page)
            if let blockedByMe = page.blockedByMe { peerBlocked[id] = blockedByMe }
        }
        histories[id] = history
        let accountID = session.account?.id ?? 0
        let hideOthers = peerBlocked[id] == true
        let messages: [U3ChatPhotosMessage] = page.messages.map { message in
            let senderID = message.senderID ?? 0
            let mine = accountID > 0 && senderID == accountID
            if hideOthers && !mine && senderID > 0 { blockedSenders.insert(String(senderID)) }
            var content: U3ChatPhotosMessage.Content = .other
            let at = L06MessagesLiveTime.date(message.createdAt)
            if !(hideOthers && !mine), at != nil, let item = try? SocialMessageMedia(message: message) {
                media["\(id):\(message.id)"] = item
                content = .picture(.message(conversationID: String(id), messageID: String(message.id)), width: nil, height: nil)
            }
            return U3ChatPhotosMessage(id: String(message.id), senderID: String(senderID), senderName: message.senderName ?? "",
                                       isMine: mine, sentAt: at ?? .distantPast, content: content)
        }
        let older: String? = history.hasMore ? history.nextCursor.map(String.init) : nil
        return U3ChatPhotosMessageBatch(messages: messages, olderCursor: older)
    }

    func pictureData(conversationID: String, messageID: String) async -> Data? {
        sync()
        guard let session, let identity = session.messagingReader.identity,
              let item = media["\(conversationID):\(messageID)"] else { return nil }
        let captured = sessionKey
        guard let bytes = try? await session.socialMessageMediaReader.image(item, expectedIdentity: identity), still(captured) else { return nil }
        return bytes
    }
}

@MainActor
enum L06MessagesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any L06MessagesData).self, L06MessagesLive(session: session))
        CheinData.register((any U3ChatLiveData).self, U3ChatLiveAdapter(session: session))
        CheinData.register((any U3SendToChatData).self, U3SendToChatLive(session: session))
        CheinData.register((any U3ChatPhotosData).self, U3ChatPhotosLive(session: session))
    }
}

/// Live data for the u3 chat pages (U3ChannelChatView, U3TeamChat), on the same engine the old `MessagingHistoryView`
/// uses: `messagingReader` + `MessagingHistory` for history, `messageSender(for:)` (`MessageActionCoordinator`) for text,
/// `imExpandedCoordinator` for read and mute, `imSafetyCoordinator` for report / block / hide, `groupPollCoordinator`
/// for polls and `socialMessageMediaReader` for pictures. No new endpoint; nothing is answered without the server.
@MainActor
final class U3ChatLiveAdapter: U3ChatLiveData {
    private weak var session: AppSession?
    /// The engine's history reducer per conversation (validates pages and keeps the cursor).
    private var histories: [Int: MessagingHistory] = [:]
    private var rows: [Int: MessagingConversation] = [:]
    /// When `rows` was read. One list read serves `U3ChatLiveEntry` and the store's `open()` together, no longer.
    private var rowsReadAt: Date?
    /// The client id of the attachment request this adapter last gave the engine, per conversation.
    private var heldAttachment: [Int: String] = [:]
    static let rowsFreshFor: TimeInterval = 5
    /// Client message ids still waiting for an answer (`IMSendRecoveryLedger`): a retry may only use one stored here.
    private var ledger = IMSendRecoveryLedger()
    private var key: String?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var sessionKey: String { session?.messagingViewIdentity ?? "" }
    /// Only the account: the read approval inside `messagingViewIdentity` is reissued every hour for the same person.
    var accountKey: String { session?.account.map { String($0.id) } ?? "" }

    /// Another account (or none) drops everything held for the old one. A renewed read approval for the same account
    /// keeps the histories and, above all, the send ledger, so a not confirmed message can still be checked.
    private func sync() {
        let now = accountKey
        guard key != now else { return }
        key = now
        histories = [:]
        rows = [:]
        rowsReadAt = nil
        heldAttachment = [:]
        ledger.invalidate()
        ledger = IMSendRecoveryLedger()
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && accountKey == captured }

    private var accountID: Int { session?.account?.id ?? 0 }

    // MARK: Reading

    func conversation(id: Int) async -> U3ChatLiveConversation? {
        sync()
        guard id > 0, let session, session.account != nil else { return nil }
        // Unread and muted change while the app runs: read the list again unless it was read a moment ago.
        if let at = rowsReadAt, Date().timeIntervalSince(at) < Self.rowsFreshFor, let row = rows[id] { return Self.conversation(row) }
        let captured = accountKey
        guard let list = try? await session.messagingReader.messagingConversations(), still(captured) else {
            return nil
        }
        rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        rowsReadAt = Date()
        guard let row = rows[id] else { return nil }
        return Self.conversation(row)
    }

    func latest(conversationID id: Int, fresh: Bool) async -> U3ChatLiveRead {
        sync()
        guard id > 0, let session, session.account != nil else { return .failed(.signedOut) }
        let reader = session.messagingReader
        // The account is signed in (checked above), so a reader without identity only waits for the next read approval.
        guard reader.identity != nil else { return .failed(.network) }
        let captured = accountKey
        do {
            let page = try await reader.messagingMessages(conversationID: id, cursor: 0)
            guard still(captured) else { return .failed(.signedOut) }
            var history = (fresh ? nil : histories[id]) ?? MessagingHistory(conversationID: id)
            if fresh || histories[id] == nil { try history.replace(with: page) } else { try history.mergeLatest(page) }
            histories[id] = history
            settleSentPicture(conversationID: id, page: page)
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: page.blocked, blockedByMe: page.blockedByMe))
        } catch {
            return .failed(readFailure(error, account: captured))
        }
    }

    func older(conversationID id: Int) async -> U3ChatLiveRead {
        sync()
        guard let session, session.account != nil else { return .failed(.signedOut) }
        guard var history = histories[id], history.hasMore, let cursor = history.nextCursor else {
            return .loaded(U3ChatLivePage(messages: [], hasMore: false, blocked: nil, blockedByMe: nil))
        }
        let captured = accountKey
        do {
            let page = try await session.messagingReader.messagingMessages(conversationID: id, cursor: cursor)
            guard still(captured) else { return .failed(.signedOut) }
            try history.prepend(page, requestedCursor: cursor)
            histories[id] = history
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: nil, blockedByMe: nil))
        } catch {
            return .failed(readFailure(error, account: captured))
        }
    }

    func allowed(conversationID id: Int, kind: U3ChatLiveKind) -> U3ChatLiveAllowed {
        sync()
        guard id > 0, let session, session.account != nil else { return .none }
        let row = rows[id]
        let policy = IMConversationReplyPolicy(conversationID: id, conversation: row)
        let send = policy.permitsReply && kind != .system && session.messageSender(for: id) != nil
        var poll = false
        if kind == .group || kind == .team, row?.supportsGroupPolls == true {
            poll = session.groupPollCoordinator(conversationID: id, reference: nil)?.canCreate == true
        }
        let mute = session.imExpandedCoordinator(for: id)?.writer.isConfigured == true
        var report = false, block = false, hide = false
        if let owner = session.imSafetyCoordinator(for: id) {
            let menu = IMSafetyMenu(conversation: row, blockedByMe: nil).items
            report = menu.contains(.report) && owner.permits(.report(conversationID: id, messageID: 1))
            block = kind == .direct && menu.contains(.block) && owner.permits(.block(conversationID: id, targetMemberID: 1))
                && owner.permits(.unblock(conversationID: id, targetMemberID: 1))
            hide = (kind == .direct || kind == .system) && menu.contains(.hide) && owner.permits(.hide(conversationID: id))
        }
        return U3ChatLiveAllowed(send: send, poll: poll, mute: mute, report: report, block: block, hide: hide)
    }

    // MARK: Sending (one open message per chat, as MessageActionCoordinator keeps it)

    func send(text: String, conversationID id: Int) async -> U3ChatLiveSend {
        sync()
        guard let session, let sender = session.messageSender(for: id), let identity = session.messagingReader.identity,
              histories[id] != nil else { return U3ChatLiveSend(clientID: nil, result: .failed) }
        switch sender.visibleState {
        case .sending, .outcomeUnknown: return U3ChatLiveSend(clientID: nil, result: .busy)
        case .closed: return U3ChatLiveSend(clientID: nil, result: .closed)
        default: break
        }
        let captured = accountKey
        let before = sender.pendingClientMessageID
        let ok = await sender.sendNew(text, conversationReady: true, expectedIdentity: identity)
        guard still(captured) else { return U3ChatLiveSend(clientID: nil, result: .notConfirmed) }
        // sendNew makes a new client id only when the message actually started.
        guard let clientID = sender.pendingClientMessageID, clientID != before else {
            return U3ChatLiveSend(clientID: nil, result: .failed)
        }
        _ = ledger.begin(owner: String(identity.accountID), conversation: String(id), id: clientID)
        return U3ChatLiveSend(clientID: clientID, result: settle(sender, ok: ok, clientID: clientID, conversationID: id))
    }

    func retry(clientID: String, text: String, refused: Bool, conversationID id: Int) async -> U3ChatLiveSend {
        sync()
        guard let session, let sender = session.messageSender(for: id) else {
            return U3ChatLiveSend(clientID: nil, result: refused ? .failed : .notConfirmed)
        }
        // A signed-in account whose reader has no identity is between two hourly read approvals: try again later.
        // A not confirmed message stays not confirmed; it is never turned into a failure without a check.
        guard let identity = session.messagingReader.identity else {
            return U3ChatLiveSend(clientID: nil, result: refused ? .failed : .notConfirmed)
        }
        if sender.pendingClientMessageID != clientID {
            // The engine no longer holds this id. Only a refused message (never stored) may go out as a new one; a not
            // confirmed one may already be on the server, so it stays not confirmed and is never sent twice.
            guard refused else { return U3ChatLiveSend(clientID: nil, result: .notConfirmed) }
            return await send(text: text, conversationID: id)
        }
        guard ledger.storedIDs(owner: String(identity.accountID), conversation: String(id)).contains(clientID) else {
            return U3ChatLiveSend(clientID: nil, result: .failed)
        }
        if sender.visibleState == .sending { return U3ChatLiveSend(clientID: nil, result: .notConfirmed) }
        let captured = accountKey
        // The coordinator reads `api/im/send-receipt` first and posts the same client id again only on a miss.
        let ok = await sender.retry(conversationReady: true, expectedIdentity: identity)
        guard still(captured) else { return U3ChatLiveSend(clientID: nil, result: .notConfirmed) }
        return U3ChatLiveSend(clientID: nil, result: settle(sender, ok: ok, clientID: clientID, conversationID: id))
    }

    private func settle(_ sender: MessageActionCoordinator, ok: Bool, clientID: String, conversationID id: Int) -> U3ChatLiveSendResult {
        let owner = String(accountID), conversation = String(id)
        switch sender.visibleState {
        case .acknowledged(let message) where ok:
            if let receipt = ledger.pending(owner: owner, conversation: conversation).first(where: { $0.id == clientID }) {
                _ = ledger.complete(receipt)
            }
            // The engine's history picks the message up with the next newest-page read.
            return .sent(Self.message(message, accountID: accountID))
        case .rejected:
            return .failed
        case .closed:
            return .closed
        default:
            // Sending, unknown or anything else: no answer means not confirmed, never sent and never failed.
            return .notConfirmed
        }
    }

    // MARK: Read and mute

    func markRead(conversationID id: Int, afterNewMessages: Bool) async {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return }
        let captured = accountKey
        // After a re-read that brought someone else's message the listed count is old: unknown, so the mark goes out.
        let unread: Int? = afterNewMessages ? nil : rows[id]?.unread
        // Same as MessagingHistoryView.markReadAfterFirstPage: the plain read when the reviewed one is not issued.
        if !owner.canReviewOrdinaryRead {
            guard unread != 0, let writer = owner.writer as? IMExpandedWriter, writer.canWriteInboxConversationRead else { return }
            try? await writer.markInboxConversationRead(conversationID: id)
            return
        }
        let policy = IMReadReceiptTriggerPolicy.autoOnLoadWhenGranted(imReadGranted: owner.canReviewOrdinaryRead)
        guard policy.shouldAutoMarkRead(unreadCount: unread), owner.reviewOrdinaryRead() else { return }
        await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
    }

    func setMuted(_ muted: Bool, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured else { return .unavailable }
        let mutation = IMMutation.mute(conversationID: id, muted: muted)
        guard IMConversationReplyPolicy(conversationID: id, conversation: rows[id]).permits(mutation), owner.review(mutation) else { return .unavailable }
        let captured = accountKey
        await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return .failed }
        switch owner.visibleState {
        case .acknowledged(.muted(let applied)): return applied == muted ? .done : .notApplied
        case .outcomeUnknown: return .notConfirmed
        default: return .failed
        }
    }

    // MARK: Report, block, hide (IMSafetyCoordinator: review, then confirm; an unknown outcome is read back)

    func report(messageID: Int?, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        let reviewed: Bool
        if let messageID, messageID > 0 {
            reviewed = owner.review(.report(conversationID: id, messageID: messageID))
        } else {
            reviewed = owner.reviewReport(messages: histories[id]?.messages ?? [])
        }
        guard reviewed else { return .unavailable }
        return await run(owner)
    }

    func setBlocked(_ blocked: Bool, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        // The target is read from a fresh conversation list, as the source does.
        await owner.reviewBlock(unblock: !blocked)
        guard case .reviewing = owner.visibleState else { return .unavailable }
        return await run(owner)
    }

    func hide(conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        guard owner.review(.hide(conversationID: id)) else { return .unavailable }
        return await run(owner)
    }

    private func run(_ owner: IMSafetyCoordinator) async -> U3ChatLiveOutcome {
        let captured = accountKey
        await owner.confirm()
        guard still(captured) else { return .failed }
        switch owner.visibleState {
        case .acknowledged: return .done
        case .notApplied: return .notApplied
        case .outcomeUnknown:
            await owner.verify()
            guard still(captured) else { return .failed }
            switch owner.visibleState {
            case .acknowledged: return .done
            case .notApplied: return .notApplied
            default: return .notConfirmed
            }
        default:
            return .failed
        }
    }

    // MARK: Polls (GroupPollCoordinator)

    private func pollOwner(messageID: Int, conversationID id: Int) -> GroupPollCoordinator? {
        guard let session, let message = histories[id]?.messages.first(where: { $0.id == messageID }),
              let reference = message.pollReference else { return nil }
        return session.groupPollCoordinator(conversationID: id, reference: reference)
    }

    func poll(messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id), owner.canRead else { return nil }
        let captured = accountKey
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    func vote(optionID: Int, messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = accountKey
        owner.reviewVote(optionID: optionID, sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard case .reviewing = owner.visiblePhase else { return nil }
        await owner.confirm(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured), owner.visiblePhase == .acknowledged else { return nil }
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    func closePoll(messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = accountKey
        owner.reviewClose(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard case .reviewing = owner.visiblePhase else { return nil }
        await owner.confirm(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured), owner.visiblePhase == .acknowledged else { return nil }
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    func createPoll(question: String, options: [String], deadline: Date?, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, rows[id]?.supportsGroupPolls == true,
              let owner = session.groupPollCoordinator(conversationID: id, reference: nil), owner.canCreate else { return .unavailable }
        let captured = accountKey
        await owner.reviewCreate(question: question, options: options, deadline: deadline,
                                 sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard case .reviewing = owner.visiblePhase else { return .failed }
        await owner.confirm(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return .failed }
        switch owner.visiblePhase {
        case .acknowledged:
            owner.startAnother()
            return .done
        case .unknown: return .notConfirmed
        default: return .failed
        }
    }

    // MARK: Pictures

    func picture(messageID: Int, conversationID id: Int) async -> Data? {
        sync()
        guard let session, let identity = session.messagingReader.identity,
              let message = histories[id]?.messages.first(where: { $0.id == messageID }),
              let media = try? SocialMessageMedia(message: message) else { return nil }
        let captured = accountKey
        guard let bytes = try? await session.socialMessageMediaReader.image(media, expectedIdentity: identity), still(captured) else { return nil }
        return bytes
    }

    // MARK: Pictures, places and routes (IMImageUploadCoordinator, IMExpandedCoordinator `.send`, `reviewRoute`)

    func attach(conversationID id: Int, kind: U3ChatLiveKind) -> U3ChatLiveAttach {
        sync()
        guard id > 0, kind != .system, let session, session.account != nil,
              let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured else { return .none }
        let picture = owner.writer.canSendOrdinaryImage && session.imImageUploadCoordinator(for: id)?.isConfigured == true
        // A team's chat never sends routes (the game's clues and places stay in the game). No places at all: MapKit
        // search answers in GCJ-02 in mainland China, the engine's static location needs WGS84, and the app has only
        // WGS84 → GCJ-02 (MapCoordinateObservation.projected(to:)).
        let route = kind != .team && owner.writer.canSendRoute
        return U3ChatLiveAttach(picture: picture, route: route)
    }

    func pickPicture(conversationID id: Int) async -> Data? {
        sync()
        guard let session, let upload = session.imImageUploadCoordinator(for: id), upload.isCurrent, upload.isConfigured else { return nil }
        let captured = accountKey
        upload.clear()
        // The engine's picker, presented by the app's retained picker host; tapping 图片 is the selection consent.
        await upload.selectAfterConsent()
        guard still(captured), case .selected(let selection) = upload.visibleState else { return nil }
        return selection.bytes
    }

    func routes(keyword: String, page: Int, conversationID id: Int) async -> U3ChatLiveRoutePage? {
        sync()
        guard page > 0, let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent,
              owner.writer.canSendRoute else { return nil }
        let captured = accountKey
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        // The same read as CYIMRoutePickerSheet: the session's topic reader, by keyword and page.
        guard let result = try? await session.topicReader.topicList(query: TopicQuery(keyword: trimmed.isEmpty ? nil : trimmed),
                                                                      pageNumber: page),
              still(captured) else { return nil }
        let rows = result.rows.filter { $0.id > 0 }.map {
            U3ChatLiveRoute(topicID: $0.id, title: $0.name, detail: $0.addressName ?? "")
        }
        return U3ChatLiveRoutePage(routes: rows, hasMore: result.hasMore)
    }

    func send(_ attachment: U3ChatLiveAttachment, conversationID id: Int) async -> U3ChatLiveSend {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured,
              histories[id] != nil else { return U3ChatLiveSend(clientID: nil, result: .failed) }
        if Self.isOpen(owner.visibleState) { return U3ChatLiveSend(clientID: nil, result: .busy) }
        // With a recovery journal the engine keeps a refused send (review(_:) is refused while it is .rejected,
        // IMExpandedCoordinator.swift:505) and offers no way to let it go: the refused one has to be dealt with first.
        if owner.usesOriginalRecovery, case .rejected(.send) = owner.visibleState { return U3ChatLiveSend(clientID: nil, result: .busy) }
        let captured = accountKey
        var clientID: String?
        switch attachment {
        case .picture:
            guard let upload = session.imImageUploadCoordinator(for: id), case .selected = upload.visibleState else {
                return U3ChatLiveSend(clientID: nil, result: .failed)
            }
            await upload.uploadAfterConsent()
            // Upload failed or unknown: no message was sent, so it is a failure, never "sent".
            guard still(captured), case .uploaded(let url) = upload.visibleState else { return U3ChatLiveSend(clientID: nil, result: .failed) }
            let reviewed = upload.applyLocally(url) { picked in
                guard let intent = try? upload.outgoingIntent(picked), owner.review(.send(intent)) else { return false }
                clientID = intent.clientMessageID
                return true
            }
            guard reviewed else { return U3ChatLiveSend(clientID: nil, result: .failed) }
        case .held:
            // A request from before this page is only checked again or let go, never sent as a new one.
            return U3ChatLiveSend(clientID: nil, result: .failed)
        case .route(let route):
            // As MessagingHistoryView.sendPickedRoute: the reviewed share source when the engine reads it, else the plain card.
            if owner.writer.canSendRoute && owner.writer.canReadRouteShareSource {
                await owner.reviewRoute(topicID: route.topicID)
            } else if let intent = try? IMOutgoingIntent(scope: owner.scope, payload: .route(topicID: route.topicID)) {
                _ = owner.review(.send(intent))
            }
            guard still(captured), case .reviewing(.send(let intent)) = owner.visibleState else {
                return U3ChatLiveSend(clientID: nil, result: .failed)
            }
            clientID = intent.clientMessageID
        }
        if let clientID { heldAttachment[id] = clientID }
        await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }
        return finish(owner, clientID: clientID)
    }

    func retryAttachment(clientID: String, attachment: U3ChatLiveAttachment, refused: Bool, conversationID id: Int) async -> U3ChatLiveSend {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else {
            return U3ChatLiveSend(clientID: clientID, result: refused ? .failed : .notConfirmed)
        }
        let held = hold(owner, conversationID: id)
        let intent: IMOutgoingIntent
        let unknown: Bool
        switch U3ChatLiveRetryDecision.step(asked: clientID, held: held) {
        case .answerSent:
            guard case .acknowledged(.sent(let message)) = owner.visibleState else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }
            return U3ChatLiveSend(clientID: clientID, result: .sent(Self.message(message, accountID: accountID)))
        case .wait:
            return U3ChatLiveSend(clientID: clientID, result: .notConfirmed)
        case .notHeld:
            // Whatever the engine holds is another message. A refused route goes out as a new one (it was never stored);
            // a refused picture needs choosing again (the engine uploads only what its picker returned); a not
            // confirmed one stays not confirmed.
            guard refused else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }
            if case .route = attachment { return await send(attachment, conversationID: id) }
            return U3ChatLiveSend(clientID: clientID, result: .failed)
        case .check, .resendRefused:
            switch owner.visibleState {
            case .outcomeUnknown(.send(let value)): intent = value; unknown = true
            case .rejected(.send(let value)): intent = value; unknown = false
            default: return U3ChatLiveSend(clientID: clientID, result: .notConfirmed)
            }
        }
        let captured = accountKey
        let authorized: () -> Bool = { [weak self] in self?.still(captured) ?? false }
        // The receipt is read before anything is sent again; an unknown outcome with no way to check stays not confirmed.
        switch intent.payload {
        case .image:
            if owner.canRetryOrdinaryImage {
                await owner.retryOrdinaryImageConfirmed(clientMessageID: clientID, stillAuthorized: authorized)
            } else if owner.canRecoverOrdinaryImage {
                _ = await owner.recoverOrdinaryImage(stillAuthorized: authorized)
            } else {
                await owner.retryUnchanged()
            }
        case .staticLocation:
            if unknown {
                guard owner.canRecoverStaticLocation else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }
                await owner.recoverStaticLocation()
            } else {
                await owner.retryUnchanged()
            }
        case .route:
            if unknown, owner.canRecoverRoute { await owner.recoverRoute() } else { await owner.retryUnchanged() }
        default:
            return U3ChatLiveSend(clientID: clientID, result: .notConfirmed)
        }
        guard still(captured) else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }
        return finish(owner, clientID: clientID)
    }

    /// The engine's answer as a send result. A sent route or place frees the owner for the next one at once; a sent
    /// picture waits for the next history read (`settleSentPicture`), as the engine asks.
    private func finish(_ owner: IMExpandedCoordinator, clientID: String?) -> U3ChatLiveSend {
        switch owner.visibleState {
        case .acknowledged(.sent(let message)):
            if message.card?.kind == .route { owner.finishRouteResult() }
            owner.finishStaticLocationResult()
            return U3ChatLiveSend(clientID: clientID, result: .sent(Self.message(message, accountID: accountID)))
        case .rejected: return U3ChatLiveSend(clientID: clientID, result: .failed)
        case .closed: return U3ChatLiveSend(clientID: clientID, result: .closed)
        default:
            // Submitting, unknown or anything else: no answer means not confirmed.
            return U3ChatLiveSend(clientID: clientID, result: .notConfirmed)
        }
    }

    func held(conversationID id: Int) -> [U3ChatLiveHeld] {
        sync()
        // Keyed on the account, not on the hourly read approval: what the engines hold does not wait for a new one.
        guard let session, let account = session.account else { return [] }
        var out: [U3ChatLiveHeld] = []
        // Text: MessageActionCoordinator keeps its one intent in memory for the app run (not across a restart).
        if let sender = session.messageSender(for: id), let clientID = sender.pendingClientMessageID, let text = sender.pendingText {
            switch sender.visibleState {
            case .sending, .outcomeUnknown:
                _ = ledger.begin(owner: String(account.id), conversation: String(id), id: clientID)
                out.append(U3ChatLiveHeld(clientID: clientID, kind: .text(text), refused: false))
            default:
                break
            }
        }
        // Attachments: IMExpandedCoordinator, restored from its journal after a restart as outcomeUnknown.
        if let owner = session.imExpandedCoordinator(for: id), owner.isCurrent {
            let intent: IMOutgoingIntent?
            let refused: Bool
            switch owner.visibleState {
            case .submitting(.send(let value)): intent = value; refused = false
            case .outcomeUnknown(.send(let value)):
                intent = value
                if case .image = value.payload { refused = owner.ordinaryReceiptState == .notFound } else { refused = false }
            case .rejected(.send(let value)): intent = value; refused = true
            default: intent = nil; refused = false
            }
            if let intent {
                heldAttachment[id] = intent.clientMessageID
                let kind: U3ChatLiveHeld.Kind
                switch intent.payload {
                case .image: kind = .picture
                case .route(let topicID): kind = .route(U3ChatLiveRoute(topicID: topicID, title: ""))
                case .voice: kind = .other("语音")
                case .file: kind = .other("文件")
                case .video: kind = .other("视频")
                case .staticLocation, .location: kind = .other("位置")
                }
                out.append(U3ChatLiveHeld(clientID: intent.clientMessageID, kind: kind, refused: refused))
            }
        }
        return out
    }

    func letGo(clientID: String, conversationID id: Int) -> Bool {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return false }
        // A picture: the upload owner lets the send owner go first, then settles its own reservation.
        if case .image? = Self.heldIntent(owner)?.payload, let upload = session.imImageUploadCoordinator(for: id) {
            guard upload.discardRefused(clientMessageID: clientID) else { return false }
        } else {
            guard owner.discardRefusedSend(clientMessageID: clientID) else { return false }
        }
        if heldAttachment[id] == clientID { heldAttachment[id] = nil }
        return true
    }

    private static func heldIntent(_ owner: IMExpandedCoordinator) -> IMOutgoingIntent? {
        switch owner.visibleState {
        case .outcomeUnknown(.send(let intent)), .rejected(.send(let intent)), .submitting(.send(let intent)): return intent
        default: return nil
        }
    }

    /// The engine's attachment state as the plain value the retry decision reads, by client id.
    private func hold(_ owner: IMExpandedCoordinator, conversationID id: Int) -> U3ChatLiveEngineHold {
        switch owner.visibleState {
        case .submitting(.send(let intent)): return .sending(clientID: intent.clientMessageID)
        case .outcomeUnknown(.send(let intent)): return .unknown(clientID: intent.clientMessageID)
        case .rejected(.send(let intent)): return .refused(clientID: intent.clientMessageID)
        // An acknowledgement carries no client id: only the id this adapter sent it with counts.
        case .acknowledged(.sent): return .sent(clientID: heldAttachment[id])
        default: return .nothing
        }
    }

    private static func isOpen(_ state: IMReviewState) -> Bool {
        switch state {
        case .submitting, .outcomeUnknown(.send): return true
        default: return false
        }
    }

    /// A sent picture is settled only against a history read of its own (`finishOrdinaryImage`).
    private func settleSentPicture(conversationID id: Int, page: MessagingPage) {
        guard let owner = session?.imExpandedCoordinator(for: id), owner.isCurrent,
              case .acknowledged(.sent(let receipt)) = owner.visibleState, receipt.type == 2,
              let visible = page.messages.first(where: { $0.id == receipt.id }),
              let intent = try? owner.retainedOrdinaryImage() else { return }
        // The upload owner settles its own journal when it holds the read-back; otherwise the send owner is settled.
        if let upload = session?.imImageUploadCoordinator(for: id), upload.canFinish {
            upload.finishVisible()
        } else {
            try? owner.finishOrdinaryImage(intent, visible: visible)
        }
    }

    // MARK: Mapping

    private static func conversation(_ row: MessagingConversation) -> U3ChatLiveConversation {
        let kind: U3ChatLiveKind
        switch row.kind {
        case .system: kind = .system
        // The only place Core names the group bizKey: GroupPollContracts.swift `supportsGroupPolls` accepts exactly
        // `team_<id>` and `club_<id>` (the poll SQL snapshots team / club membership). A team is that parse with `team`;
        // anything else stays a group. U3TeamChat says `team` itself and does not depend on this.
        case .group: kind = row.supportsGroupPolls && (row.counterparty?.bizKey ?? "").hasPrefix("team_") ? .team : .group
        case .direct, .merchant, .unknown: kind = .direct
        }
        let peer: Int? = kind == .direct ? row.counterparty?.id.flatMap { $0 > 0 ? $0 : nil } : nil
        // Same address check as the old screen's IMRemoteAvatar.
        let avatar: URL? = kind == .direct ? IMRemoteAvatar<EmptyView>.url(row.counterparty?.avatar) : nil
        return U3ChatLiveConversation(id: row.id, kind: kind, title: kind == .system ? "" : (row.counterparty?.nickname ?? ""),
                                      peerID: peer, muted: row.muted, avatar: avatar)
    }

    static func message(_ message: MessagingMessage, accountID: Int) -> U3ChatLiveMessage {
        let senderID = message.senderID ?? 0
        let sender = U3ChatLiveSender(id: senderID, name: message.senderName ?? "", isMe: accountID > 0 && senderID == accountID,
                                      avatar: IMRemoteAvatar<EmptyView>.url(message.senderAvatar))
        let at = L06MessagesLiveTime.date(message.createdAt)
        let body: U3ChatLiveBody
        switch message.status {
        case .recalled: body = .recalled
        case .blocked, .unknown: body = .withheld
        case .normal:
            switch message.type {
            case 1: body = .text(message.content ?? "")
            case 2: body = .picture
            case 3: body = message.card.map { .card(card($0, message: message)) } ?? .unsupported
            case 4: body = message.pollReference != nil ? .poll(question: message.content ?? "") : .unsupported
            default:
                if let text = message.content?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, message.type == 9 {
                    body = .text(text)
                } else {
                    body = .unsupported
                }
            }
        }
        return U3ChatLiveMessage(id: message.id, sender: sender, body: body, sentAt: at)
    }

    private static func card(_ card: MessagingCard, message: MessagingMessage) -> U3ChatLiveCard {
        switch card.kind {
        case .location:
            // Name and address only. card.latitude / longitude are GCJ-02 unless the card says coordSystem WGS84, which
            // MessagingCard does not read yet; the chat passes no point on, so nothing treats them as WGS84.
            return U3ChatLiveCard(kind: .place, title: card.title ?? "", lines: [card.address].compactMap { $0 }, topicID: nil)
        case .route:
            let projection = IMRouteCardProjection.read(message)
            var lines: [String] = []
            if let km = projection?.totalMileage, km > 0 { lines.append(String(format: "%.1f km", km)) }
            return U3ChatLiveCard(kind: .route, title: projection?.name ?? "", lines: lines, topicID: card.topicID)
        case .signup:
            return U3ChatLiveCard(kind: .signup, title: card.title ?? "", lines: [], topicID: card.topicID)
        case .generic:
            return U3ChatLiveCard(kind: .other, title: card.title ?? "", lines: [card.subtitle, card.meta].compactMap { $0 }, topicID: nil)
        }
    }

    private static func poll(_ owner: GroupPollCoordinator, messageID: Int, accountID: Int) -> U3ChatLivePoll? {
        guard let poll = owner.visiblePoll else { return nil }
        let options = poll.options.sorted { $0.position < $1.position }.map {
            U3ChatLivePoll.Option(id: $0.id, title: $0.content, votes: poll.hasResults ? $0.voteCount : nil)
        }
        return U3ChatLivePoll(messageID: messageID, creatorIsMe: poll.creatorMemberId == accountID, question: poll.question,
                              options: options, myOptionID: poll.myOptionId, open: poll.isOpen(), deadline: poll.deadlineAt?.value,
                              canVote: owner.canVote, canClose: owner.canClose)
    }

    /// "Signed out" ends the page, so it is said only when nobody is signed in any more, or another account is. The hourly
    /// read approval can expire a moment before the next one is issued (also after a long time in the background): the
    /// reader then says unauthorized for an account that is still signed in, and the page has to read again.
    private func readFailure(_ error: Error, account captured: String) -> U3ChatLiveFailure {
        let failure = Self.failure(error)
        return failure == .signedOut && still(captured) ? .network : failure
    }

    private static func failure(_ error: Error) -> U3ChatLiveFailure {
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return .signedOut
            case .invalidRequest: return .missing
            case .httpStatus(let code): return code == 404 || code == 410 ? .missing : (code == 403 ? .denied : .network)
            default: return .network
            }
        }
        if let failure = error as? MessagingReadFailure {
            if failure.isClosed { return .closed }
            if failure.isUnauthorized { return .signedOut }
            if failure.isForbidden { return .denied }
            if failure.httpStatus == 404 || failure.code == 404 { return .missing }
        }
        return .network
    }
}
