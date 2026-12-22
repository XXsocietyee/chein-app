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
        let which = total > 1 ? "第 \(max(1, index))/\(total) 张图片" : "图片"
        let reason: String
        if case .rejected(let code)? = error as? SquareWorkspaceFailure {
            reason = "服务器拒绝了上传（代码 \(code)）"
        } else if (error as? SquareWorkspaceFailure) == .pending {
            reason = "上一次上传还没结束"
        } else if error is URLError {
            reason = "网络连接中断"
        } else {
            reason = "服务器暂时没有接收（可能正忙）"
        }
        return "\(which)上传失败：\(reason)。文字和图片已保留，可以点「发布」重试。"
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
        CheinData.register((any U3ChatLiveData).self, U3ChatLiveAdapter(session: session))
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
    /// Client message ids still waiting for an answer (`IMSendRecoveryLedger`): a retry may only use one stored here.
    private var ledger = IMSendRecoveryLedger()
    private var key: String?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var sessionKey: String { session?.messagingViewIdentity ?? "" }

    /// A new session key (sign-out, another account, a reissued read lease) drops everything held for the old one.
    private func sync() {
        let now = sessionKey
        guard key != now else { return }
        key = now
        histories = [:]
        rows = [:]
        ledger.invalidate()
        ledger = IMSendRecoveryLedger()
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && sessionKey == captured }

    private var accountID: Int { session?.account?.id ?? 0 }

    // MARK: Reading

    func conversation(id: Int) async -> U3ChatLiveConversation? {
        sync()
        guard id > 0, let session, session.account != nil else { return nil }
        if let row = rows[id] { return Self.conversation(row) }
        let captured = sessionKey
        guard let list = try? await session.messagingReader.messagingConversations(), still(captured) else { return nil }
        for row in list { rows[row.id] = row }
        return rows[id].map(Self.conversation)
    }

    func latest(conversationID id: Int, fresh: Bool) async -> U3ChatLiveRead {
        sync()
        guard id > 0, let session, session.account != nil else { return .failed(.signedOut) }
        let reader = session.messagingReader
        guard reader.identity != nil else { return .failed(.signedOut) }
        let captured = sessionKey
        do {
            let page = try await reader.messagingMessages(conversationID: id, cursor: 0)
            guard still(captured) else { return .failed(.signedOut) }
            var history = (fresh ? nil : histories[id]) ?? MessagingHistory(conversationID: id)
            if fresh || histories[id] == nil { try history.replace(with: page) } else { try history.mergeLatest(page) }
            histories[id] = history
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: page.blocked, blockedByMe: page.blockedByMe))
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func older(conversationID id: Int) async -> U3ChatLiveRead {
        sync()
        guard let session, session.account != nil else { return .failed(.signedOut) }
        guard var history = histories[id], history.hasMore, let cursor = history.nextCursor else {
            return .loaded(U3ChatLivePage(messages: [], hasMore: false, blocked: nil, blockedByMe: nil))
        }
        let captured = sessionKey
        do {
            let page = try await session.messagingReader.messagingMessages(conversationID: id, cursor: cursor)
            guard still(captured) else { return .failed(.signedOut) }
            try history.prepend(page, requestedCursor: cursor)
            histories[id] = history
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: nil, blockedByMe: nil))
        } catch {
            return .failed(Self.failure(error))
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
        let captured = sessionKey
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

    func retry(clientID: String, conversationID id: Int) async -> U3ChatLiveSendResult {
        sync()
        guard let session, let sender = session.messageSender(for: id), let identity = session.messagingReader.identity,
              sender.pendingClientMessageID == clientID,
              ledger.storedIDs(owner: String(identity.accountID), conversation: String(id)).contains(clientID) else { return .failed }
        if sender.visibleState == .sending { return .notConfirmed }
        let captured = sessionKey
        // The coordinator reads `api/im/send-receipt` first and posts the same client id again only on a miss.
        let ok = await sender.retry(conversationReady: true, expectedIdentity: identity)
        guard still(captured) else { return .notConfirmed }
        return settle(sender, ok: ok, clientID: clientID, conversationID: id)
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

    func markRead(conversationID id: Int) async {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return }
        let captured = sessionKey
        let unread = rows[id]?.unread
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
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    func vote(optionID: Int, messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
        guard let bytes = try? await session.socialMessageMediaReader.image(media, expectedIdentity: identity), still(captured) else { return nil }
        return bytes
    }

    // MARK: Mapping

    private static func conversation(_ row: MessagingConversation) -> U3ChatLiveConversation {
        let kind: U3ChatLiveKind
        switch row.kind {
        case .system: kind = .system
        case .group: kind = (row.counterparty?.bizKey ?? "").hasPrefix("team_") ? .team : .group
        case .direct, .merchant, .unknown: kind = .direct
        }
        let peer: Int? = kind == .direct ? row.counterparty?.id.flatMap { $0 > 0 ? $0 : nil } : nil
        return U3ChatLiveConversation(id: row.id, kind: kind, title: kind == .system ? "" : (row.counterparty?.nickname ?? ""),
                                      peerID: peer, muted: row.muted)
    }

    static func message(_ message: MessagingMessage, accountID: Int) -> U3ChatLiveMessage {
        let senderID = message.senderID ?? 0
        let sender = U3ChatLiveSender(id: senderID, name: message.senderName ?? "", isMe: accountID > 0 && senderID == accountID)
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
        let which = total > 1 ? "第 \(max(1, index))/\(total) 张图片" : "图片"
        let reason: String
        if case .rejected(let code)? = error as? SquareWorkspaceFailure {
            reason = "服务器拒绝了上传（代码 \(code)）"
        } else if (error as? SquareWorkspaceFailure) == .pending {
            reason = "上一次上传还没结束"
        } else if error is URLError {
            reason = "网络连接中断"
        } else {
            reason = "服务器暂时没有接收（可能正忙）"
        }
        return "\(which)上传失败：\(reason)。文字和图片已保留，可以点「发布」重试。"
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
        CheinData.register((any U3ChatLiveData).self, U3ChatLiveAdapter(session: session))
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
    /// Client message ids still waiting for an answer (`IMSendRecoveryLedger`): a retry may only use one stored here.
    private var ledger = IMSendRecoveryLedger()
    private var key: String?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var sessionKey: String { session?.messagingViewIdentity ?? "" }

    /// A new session key (sign-out, another account, a reissued read lease) drops everything held for the old one.
    private func sync() {
        let now = sessionKey
        guard key != now else { return }
        key = now
        histories = [:]
        rows = [:]
        ledger.invalidate()
        ledger = IMSendRecoveryLedger()
    }

    private func still(_ captured: String) -> Bool { session?.account != nil && sessionKey == captured }

    private var accountID: Int { session?.account?.id ?? 0 }

    // MARK: Reading

    func conversation(id: Int) async -> U3ChatLiveConversation? {
        sync()
        guard id > 0, let session, session.account != nil else { return nil }
        if let row = rows[id] { return Self.conversation(row) }
        let captured = sessionKey
        guard let list = try? await session.messagingReader.messagingConversations(), still(captured) else { return nil }
        for row in list { rows[row.id] = row }
        return rows[id].map(Self.conversation)
    }

    func latest(conversationID id: Int, fresh: Bool) async -> U3ChatLiveRead {
        sync()
        guard id > 0, let session, session.account != nil else { return .failed(.signedOut) }
        let reader = session.messagingReader
        guard reader.identity != nil else { return .failed(.signedOut) }
        let captured = sessionKey
        do {
            let page = try await reader.messagingMessages(conversationID: id, cursor: 0)
            guard still(captured) else { return .failed(.signedOut) }
            var history = (fresh ? nil : histories[id]) ?? MessagingHistory(conversationID: id)
            if fresh || histories[id] == nil { try history.replace(with: page) } else { try history.mergeLatest(page) }
            histories[id] = history
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: page.blocked, blockedByMe: page.blockedByMe))
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func older(conversationID id: Int) async -> U3ChatLiveRead {
        sync()
        guard let session, session.account != nil else { return .failed(.signedOut) }
        guard var history = histories[id], history.hasMore, let cursor = history.nextCursor else {
            return .loaded(U3ChatLivePage(messages: [], hasMore: false, blocked: nil, blockedByMe: nil))
        }
        let captured = sessionKey
        do {
            let page = try await session.messagingReader.messagingMessages(conversationID: id, cursor: cursor)
            guard still(captured) else { return .failed(.signedOut) }
            try history.prepend(page, requestedCursor: cursor)
            histories[id] = history
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: nil, blockedByMe: nil))
        } catch {
            return .failed(Self.failure(error))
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
        let captured = sessionKey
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

    func retry(clientID: String, conversationID id: Int) async -> U3ChatLiveSendResult {
        sync()
        guard let session, let sender = session.messageSender(for: id), let identity = session.messagingReader.identity,
              sender.pendingClientMessageID == clientID,
              ledger.storedIDs(owner: String(identity.accountID), conversation: String(id)).contains(clientID) else { return .failed }
        if sender.visibleState == .sending { return .notConfirmed }
        let captured = sessionKey
        // The coordinator reads `api/im/send-receipt` first and posts the same client id again only on a miss.
        let ok = await sender.retry(conversationReady: true, expectedIdentity: identity)
        guard still(captured) else { return .notConfirmed }
        return settle(sender, ok: ok, clientID: clientID, conversationID: id)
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

    func markRead(conversationID id: Int) async {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return }
        let captured = sessionKey
        let unread = rows[id]?.unread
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
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    func vote(optionID: Int, messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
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
        let captured = sessionKey
        guard let bytes = try? await session.socialMessageMediaReader.image(media, expectedIdentity: identity), still(captured) else { return nil }
        return bytes
    }

    // MARK: Mapping

    private static func conversation(_ row: MessagingConversation) -> U3ChatLiveConversation {
        let kind: U3ChatLiveKind
        switch row.kind {
        case .system: kind = .system
        case .group: kind = (row.counterparty?.bizKey ?? "").hasPrefix("team_") ? .team : .group
        case .direct, .merchant, .unknown: kind = .direct
        }
        let peer: Int? = kind == .direct ? row.counterparty?.id.flatMap { $0 > 0 ? $0 : nil } : nil
        return U3ChatLiveConversation(id: row.id, kind: kind, title: kind == .system ? "" : (row.counterparty?.nickname ?? ""),
                                      peerID: peer, muted: row.muted)
    }

    static func message(_ message: MessagingMessage, accountID: Int) -> U3ChatLiveMessage {
        let senderID = message.senderID ?? 0
        let sender = U3ChatLiveSender(id: senderID, name: message.senderName ?? "", isMe: accountID > 0 && senderID == accountID)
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

    /// One acknowledged message as a newest page, for `MessagingHistory.mergeLatest`.
    private static func single(_ message: MessagingMessage) throws -> MessagingPage {
        // MessagingPage has only a decoding initializer; the engine keeps its fields private, so the history is
        // refreshed by the next read instead when this cannot be built.
        throw APIError.invalidRequest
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
