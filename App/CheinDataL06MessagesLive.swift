import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import L01Frame
import L06Messages

/// im-list row writes (mark read, mute, delete, 全部标为已读): the members are in the im-list part of the class below.
extension L06MessagesLive: L06IMListRowWriting {}

/// Live data for L06Messages (im-list, post-detail, post-compose), built from the same AppSession readers
/// the retired screens used: `messagingReader` (SessionMessagingHome / MessagingHomeView),
/// `squareReader` (SessionSquareBrowserView detail) and `squareWorkspace()` (SquareWorkspaceView).
/// No new endpoints; every write goes through the existing SquareWorkspaceCoordinator.
@MainActor
final class L06MessagesLive: L06MessagesData, L06ViewerPicture, L06PostExtraData {
    private weak var session: AppSession?

    // post-compose: the draft and review prepared for the current publish.
    private var composeCoordinator: SquareWorkspaceCoordinator?
    private var composeDraft: SquareWorkspaceDraft?
    private var composeReview: SquareWorkspaceReview?
    /// Drafts read for editing, by post id, so the edit keeps its version and lifecycle.
    private var editDrafts: [Int: SquareWorkspaceDraft] = [:]
    /// post-detail: what the last read of a post carried beyond `L06LivePost` (bookmark, follow, the theme it names).
    private var postExtras: [Int: L06LivePostExtras] = [:]
    /// One bookmark write per post and one follow write per person while it runs.
    private var bookmarking: Set<Int> = []
    private var following: Set<Int> = []
    private let socialOwner = UUID()

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var accountID: Int? { session?.account?.id }
    /// The community lane (FOLLOWERS / PRIVATE) needs the guideline grant, as `preparePost` checks it.
    var allowsLimitedAudience: Bool { session?.squareWorkspace()?.grants.legal == true }
    var viewerName: String? {
        guard let name = session?.account?.nickname.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }
    /// QA-550: the account's own picture, the one 个人主页 and the frame's own face show (`Account.avatar`).
    var viewerAvatarURL: String? {
        guard let address = session?.account?.avatar.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty else { return nil }
        return address
    }

    // MARK: im-list

    /// The rows of the last list read: the row writes act on the row the player saw, as MessagingHomeView did.
    private var listRows: [MessagingConversation] = []

    func conversations() async -> CheinLoad<[L06LiveConversation]> {
        guard let session else { return .failed(message: "") }
        guard session.account != nil else { return .failed(message: "") }
        let reader: MessagingSessionReader = session.messagingReader
        do {
            // The account the list is read for: its own last message reads 你：….
            let viewer: Int? = session.account?.id
            let rows: [MessagingConversation] = try await reader.messagingConversations()
            listRows = rows
            if rows.isEmpty { return .empty }
            let mapped: [L06LiveConversation] = rows.map { Self.conversation($0, viewer: viewer) }
            return .loaded(mapped)
        } catch {
            return .failed(message: Self.listFailure(error))
        }
    }

    /// A list read the server refused (its own envelope with another code, or HTTP 4xx) keeps the server's words for
    /// the page; no answer (timeout, lost connection, HTTP 5xx, unreadable body) stays "" and reads as the network.
    /// A lost sign-in is the reader's `APIError.unauthorized`: the page shows its signed-out state.
    static func listFailure(_ error: Error) -> String {
        guard let failure = error as? MessagingReadFailure, !failure.isUnauthorized else { return "" }
        let refused: Bool
        if let status = failure.httpStatus {
            refused = (400..<500).contains(status) && status != 408
        } else {
            refused = failure.isServerAnswer
        }
        return refused ? L06IMListLoadFailure.message(refusal: failure.message) : ""
    }

    // MARK: im-list · row writes (MessagingHomeView.rowSwipeActions: IMConversationRowActions + IMSafetyCoordinator)
    // Release gates: Core `ChinaReviewedRouteCapability.wiredPatterns` holds /api/im/delete, /api/im/mute, /api/im/read;
    // App `guardedSend` admits the three multipart forms through `ReviewedProductionFormMutationRoute.accepts`.

    private func listRow(_ id: Int) -> MessagingConversation? {
        listRows.first { $0.id == id }
    }

    func imListOffers(conversationID id: Int) -> L06IMListOffers {
        guard let session, session.account != nil, id > 0, let row = listRow(id) else { return .none }
        let reader: MessagingSessionReader = session.messagingReader
        guard let identity: MessagingReadIdentity = reader.identity else { return .none }
        let navigation = session.imExpandedNavigation
        var offers = L06IMListOffers.none
        // The runtime issues a route only when both Release gates admit it; a closed one draws no button.
        let paths: Set<String> = session.imRuntimePaths([.imRead, .imMute])?.2 ?? []
        if let coordinator: IMExpandedCoordinator = navigation.coordinator(id) {
            let actions = IMConversationRowActions(conversation: row, identity: identity, coordinator: coordinator, reader: reader)
            let available: [IMConversationRowAction] = IMConversationRowAction.available(for: row)
            let canPrepare: Bool = actions.canPrepare
            offers.read = canPrepare && available.contains(.markRead) && paths.contains("api/im/read")
            // An absent muted value is unknown: no mute button, as on the old screen.
            offers.mute = canPrepare && row.muted != nil && paths.contains("api/im/mute")
        }
        if let owner: IMSafetyCoordinator = navigation.safetyCoordinator?(id) {
            offers.delete = owner.permits(.hide(conversationID: id))
        }
        return offers
    }

    var imListOffersReadAll: Bool {
        guard let session, session.account != nil, session.messagingReader.identity != nil else { return false }
        guard session.imRuntimePaths([.imRead])?.2.contains("api/im/read") == true else { return false }
        return !IMConversationReadAll.eligible(listRows).isEmpty
    }

    func imListMarkRead(conversationID id: Int) async -> CheinSafetyResult {
        await listRowWrite(id, action: .markRead)
    }

    func imListSetMuted(conversationID id: Int, muted: Bool) async -> CheinSafetyResult {
        await listRowWrite(id, action: .setMuted(muted))
    }

    func imListDelete(conversationID id: Int) async -> CheinSafetyResult {
        guard let session, session.account != nil else { return .signedOut }
        guard id > 0, let owner: IMSafetyCoordinator = session.imExpandedNavigation.safetyCoordinator?(id) else { return .failed(message: nil) }
        let action: IMSafetyAction = .hide(conversationID: id)
        guard owner.permits(action) else { return .failed(message: nil) }
        switch owner.visibleState {
        case .outcomeUnknown(let pending):
            // The earlier delete got no answer: send exactly that one again (same request id). Another pending action
            // of this row is never resent from here.
            guard pending == action else { return .failed(message: nil) }
            await owner.retryUnchanged()
        default:
            guard owner.review(action) else { return .failed(message: nil) }
            await owner.confirm()
        }
        // No answer: the list read decides whether the row is gone.
        if case .outcomeUnknown = owner.visibleState { await owner.verify() }
        switch owner.visibleState {
        case .acknowledged:
            listRows.removeAll { $0.id == id }
            CheinData.resolve((any U3ChatLiveData).self)?.forget(conversationID: id)
            return .done
        case .outcomeUnknown, .verifying, .submitting:
            return .unconfirmed
        case .rejected(_, let message):
            return .failed(message: message)
        default:
            owner.cancelReview()
            return session.account == nil ? .signedOut : .failed(message: nil)
        }
    }

    func imListReadAll() async -> L06IMListReadAllResult {
        guard let session, session.account != nil else { return .signedOutResult }
        let reader: MessagingSessionReader = session.messagingReader
        guard let identity: MessagingReadIdentity = reader.identity else { return .signedOutResult }
        let navigation = session.imExpandedNavigation
        // The old screen's batch: the loaded unread rows, one request at a time, each through its own coordinator.
        let batch = IMConversationReadAll(conversations: listRows, identity: identity, reader: reader,
                                          coordinator: { id in navigation.coordinator(id) })
        guard batch.canConfirm else {
            return L06IMListReadAllResult(readIDs: [], refused: 0, unconfirmed: 0, notSent: batch.items.count)
        }
        await batch.confirm()
        if session.account == nil || reader.identity != identity { return .signedOutResult }
        var read: [Int] = []
        var refused = 0
        var unconfirmed = 0
        var notSent = 0
        for item in batch.items {
            switch item.outcome {
            case .acknowledged: read.append(item.id)
            case .rejected: refused += 1
            case .outcomeUnknown, .submitting: unconfirmed += 1
            case .notAttempted, .protectedIntent, .unavailable: notSent += 1
            }
        }
        return L06IMListReadAllResult(readIDs: read, refused: refused, unconfirmed: unconfirmed, notSent: notSent)
    }

    /// One read or mute through the session's coordinator of that conversation (the old screen's IMConversationRowActions).
    private func listRowWrite(_ id: Int, action: IMConversationRowAction) async -> CheinSafetyResult {
        guard let session, session.account != nil else { return .signedOut }
        guard id > 0, let row = listRow(id) else { return .failed(message: nil) }
        let reader: MessagingSessionReader = session.messagingReader
        guard let identity: MessagingReadIdentity = reader.identity,
              let coordinator: IMExpandedCoordinator = session.imExpandedNavigation.coordinator(id) else { return .failed(message: nil) }
        let actions = IMConversationRowActions(conversation: row, identity: identity, coordinator: coordinator, reader: reader)
        guard actions.prepare(action) else { return .failed(message: nil) }
        // prepare() re-presents another pending action of this row; never report that one as this write.
        guard actions.action == action else { return .unconfirmed }
        let accepted: Bool
        if case .outcomeUnknown = actions.state {
            // An earlier write of this row got no answer: it is sent again unchanged, never replaced.
            accepted = await actions.retryUnchanged()
        } else {
            accepted = await actions.confirm()
        }
        if accepted { return .done }
        if session.account == nil || reader.identity != identity { return .signedOut }
        switch coordinator.visibleState {
        case .rejected:
            return .failed(message: coordinator.refusal)
        case .closed:
            return .failed(message: nil)
        case .reviewing:
            actions.cancelReview()
            return .failed(message: nil)
        default:
            // Submitting, unknown or anything else: no answer, so neither done nor failed.
            return .unconfirmed
        }
    }

    private static func conversation(_ row: MessagingConversation, viewer: Int?) -> L06LiveConversation {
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
                                   unread: max(0, row.unread ?? 0), muted: row.muted ?? false,
                                   // 12-26 requests: under 消息请求 only what the server marks RECIPIENT + PENDING (MP `isIncomingRequest`).
                                   isRequest: kind == .direct && row.dmRequest?.isIncomingPending == true,
                                   line: Self.line(row, viewer: viewer))
    }

    /// The row's last message through Core's one rule, against the block list the page passes in (`CheinBlocked`,
    /// the device store of the signed-in account). The text never leaves this closure for a log.
    static func line(_ row: MessagingConversation, viewer: Int?) -> L06LiveLine {
        L06LiveLine { blocked, zh in
            MessagingConversationLine.line(for: row, blockedMemberIDs: blocked, language: zh ? .zh : .en, viewerMemberID: viewer)
        }
    }

    // MARK: post-detail

    func postDetail(id: Int, community: Bool) async -> L06LivePostRead {
        guard id > 0, let session else { return .failed(.missing) }
        let route = SquareContentRoute(id: id, generation: community ? .communityV1 : .legacySquare)
        let reader: any SquareReading = Self.reader(for: route, session: session)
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
            let deletion: SquareDeletionCoordinator = SquarePlayerDeletionHost.coordinator(session)
            for comment in page.items {
                guard comment.lifecycle != "DELETED" else { continue }
                guard comment.approvalState == "VISIBLE" || comment.memberID == viewer else { continue }
                let body: String = comment.contents ?? ""
                guard !body.isEmpty else { continue }
                comments.append(L06LiveComment(id: comment.id, authorID: comment.memberID, authorName: comment.nickname ?? "",
                                               body: body, when: comment.createTime,
                                               likes: comment.likeCount, liked: comment.isLiked == 1,
                                               parentID: comment.parentID, rootID: comment.rootID,
                                               visible: comment.lifecycle == "PUBLISHED" && comment.approvalState == "VISIBLE",
                                               mine: Self.isOwn(comment, viewer: viewer),
                                               deletable: Self.isOwn(comment, viewer: viewer)
                                                   && Self.offersDelete(comment, post: post, deletion: deletion)))
            }
        } catch {
            commentsFailed = true
        }
        let topic: String = post.clubName ?? post.referenceTitle ?? ""
        postExtras[id] = Self.extras(post, viewer: viewer)
        let live = L06LivePost(id: post.id, authorID: post.memberID, authorName: post.nickname ?? "", verified: post.verified,
                               topic: topic, body: post.contents ?? "", when: post.createTime,
                               likes: post.likeCount, comments: post.commentCount, reposts: post.repostCount,
                               liked: post.isLiked == 1, mine: viewer != nil && post.memberID == viewer,
                               canComment: post.viewerCanComment,
                               commentsOpen: post.lifecycle == "PUBLISHED" && post.commentPolicy != "OFF",
                               photos: post.images)
        return .loaded(L06LivePostDetail(post: live, comments: comments, commentsFailed: commentsFailed))
    }

    // MARK: post-detail: bookmark, follow, the theme a post names (all-in 5 posts)

    func postExtras(id: Int) -> L06LivePostExtras? { postExtras[id] }

    /// MP square/detail `favoriteClick`, as the old screen sends it (`SquareDetailView.bookmarkTapped`): the community
    /// writer's BOOKMARK action on a versioned community post. An old-square post has no bookmark.
    func setBookmark(postID: Int, on: Bool) async -> CheinSafetyResult {
        guard postID > 0, let session else { return .failed(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard postExtras[postID]?.bookmarked != nil else { return .failed(message: nil) }
        guard bookmarking.insert(postID).inserted else { return .failed(message: nil) }
        defer { bookmarking.remove(postID) }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let target: SocialActionTarget = .post(postID)
        let command: SocialActionCommand = .action(.bookmark, enabled: on)
        guard coordinator.availability(for: command, target: target) == .approved else { return .failed(message: nil) }
        let outcome = await coordinator.sendImmediately(command, target: target, ownerID: socialOwner)
        let refusal: String? = outcome == .rejected ? coordinator.refusal(target: target, generation: command.requiredGeneration) : nil
        return CheinCommunityLive.result(outcome, refusal: refusal)
    }

    /// MP square/detail follow (`api/user/follow/action`), through the same reviewed toggle as 个人主页
    /// (`L15AccountProfileLive.setFollow`): read the person first, send only when the state differs, and take the
    /// receipt's own `followed` as the answer.
    func setFollow(memberID: Int, on: Bool) async -> CheinSafetyResult {
        guard memberID > 0, let session else { return .failed(message: nil) }
        guard let viewer = session.account?.id, viewer > 0 else { return .signedOut }
        guard memberID != viewer else { return .failed(message: nil) }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let target: SocialActionTarget = .member(memberID)
        // An earlier follow of this person without an answer: nothing new is sent.
        if coordinator.state(target: target) == .outcomeUnknown { return .unconfirmed }
        guard following.insert(memberID).inserted else { return .failed(message: nil) }
        defer { following.remove(memberID) }
        let identity: SocialAccountIdentity = coordinator.identity
        guard identity.accountID != nil else { return .signedOut }
        let review: SocialActionReview
        do {
            review = try await coordinator.prepare(.toggleFollow, target: target, ownerID: socialOwner, expectedIdentity: identity)
        } catch {
            return coordinator.identity == identity ? .failed(message: nil) : .signedOut
        }
        if let current = review.snapshot.profile?.isFollowed, current == on {
            coordinator.cancel(review)
            return .done
        }
        guard coordinator.identity == identity else {
            coordinator.cancel(review)
            return .signedOut
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target) {
        case .acknowledged(let receipt):
            if let followed = receipt.followed, followed != on { return .unconfirmed }
            return .done
        case .rejected:
            return .failed(message: coordinator.refusal(target: target))
        case .notSent:
            return .failed(message: nil)
        default:
            return .unconfirmed
        }
    }

    /// The bookmark only on a versioned community post (`SquareContentGeneration.showsBookmark`); the follow state only for
    /// someone else's post; the theme the post names.
    private static func extras(_ post: SquarePost, viewer: Int?) -> L06LivePostExtras {
        let mine: Bool = viewer != nil && post.memberID == viewer
        let follows: Bool? = mine ? nil : post.isFollowTheUser.map { $0 == 1 }
        // `SquarePost.topicID`: `sportTopicId`, else a TOPIC reference (the list opens the theme from the same field).
        let topicID: Int? = post.topicID.flatMap { $0 > 0 ? $0 : nil }
        // The reference's title names the theme only for a TOPIC reference.
        let named: Bool = post.referenceType?.uppercased() == "TOPIC"
        let title: String? = named ? post.referenceTitle?.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        return L06LivePostExtras(bookmarked: post.generation.showsBookmark ? post.isBookmarked == 1 : nil,
                                 followsAuthor: follows, topicID: topicID,
                                 topicTitle: topicID == nil || title?.isEmpty != false ? nil : title,
                                 topicCover: named ? post.referenceCover : nil)
    }

    /// GATE B2: an old-square post from 我的收藏 is read only through the saved list's own scoped reader (the old screen's
    /// `makeProfileFavoriteDetailReader`); Release refuses `api/creativesquare/info` and `api/comment/list` on the root
    /// transport. The selection needs the post in the saved list this session read last (my-likes); any other post keeps
    /// the general reader.
    private static func reader(for route: SquareContentRoute, session: AppSession) -> any SquareReading {
        guard route.generation == .legacySquare else { return session.squareReader }
        let favorites: ProfileFavoritesReader = session.profileFavoritesReader
        guard let selection = favorites.selectPost(route, renderedScope: favorites.scope) else { return session.squareReader }
        return session.makeProfileFavoriteDetailReader(selection)
    }

    private static func isOwn(_ comment: SquareComment, viewer: Int?) -> Bool {
        guard let viewer, viewer > 0 else { return false }
        return comment.memberID == viewer
    }

    /// The old screen's 删除 on one's own comment (`SquareDetailView` comment row): a versioned community comment whose
    /// target the deletion writer allows. An old-square comment is not offered: the server refuses
    /// `POST api/comment/delete` for it while `community.post.legacy-writes-enabled` is off (its default), so it could only fail.
    private static func offersDelete(_ comment: SquareComment, post: SquarePost, deletion: SquareDeletionCoordinator) -> Bool {
        if comment.generation == .legacySquare { return false }
        guard let target = SquareDeletionTarget(post: post, comment: comment) else { return false }
        return deletion.isAllowed(target)
    }

    private static func failure(_ error: Error) -> L06LivePostFailure {
        if let read = error as? SquareReadFailure {
            switch read {
            case .unavailable: return .missing
            case .signInRequired: return .signInRequired
            // Only feed reads ask for a community, city or topic; a post's own read never does. Should one arrive here,
            // the post is not there for this person: 没有找到这条帖文, never 社区暂未开放 (no way into a closed page in 1.0).
            case .communityRequired, .cityRequired, .topicRequired: return .missing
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
                    // QA-589: also a draft of an earlier version leaves the phone without place, time and device.
                    guard let file = L06PictureFile.safeToSend(image.data, mimeType: image.mimeType) else { return .invalid }
                    let media = try await coordinator.upload(
                        bytes: file.data,
                        mimeType: file.mimeType,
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
            // QA-541: not the network, so the editor does not say so.
            default: return .failed(message: L06PostComposeFailure.other.message)
            }
        } catch {
            return .failed(message: Self.composeFailureMessage(error))
        }
    }

    /// QA-541: an empty message is the network line of the editor; only a connection error gets it.
    private static func composeFailureMessage(_ error: Error) -> String {
        error is URLError ? "" : L06PostComposeFailure.other.message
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
            // A publish with no answer (timeout, lost connection, unreadable read-back) may be out already.
            case .unknown:
                composeDraft = nil
                return .unconfirmed
            // QA-541 (F10): the server refused (HTTP 200, another code), so this text was not published. The coordinator
            // keeps the server's sentence (`lastRefusal`) and no longer marks the refused draft as sent. An edit also
            // reads its post again for a fresh draft (a new id, the server's current version), so 重试 sends the edited
            // text without closing the editor. A new post gets a new draft on every prepare already.
            case .rejected:
                composeDraft = nil
                let sentence: String? = coordinator.lastRefusal
                if let id = draft.postID {
                    await renewEditDraft(postID: id, lane: draft.sourceLane ?? .communityV1, coordinator: coordinator)
                }
                return .failed(message: L06PostComposeFailure.refused(sentence).message)
            // Not the network either: an unreadable answer or a draft the server cannot take.
            case .invalid, .missingMediaProof, .malformed:
                return .failed(message: L06PostComposeFailure.other.message)
            default: return .failed(message: "")
            }
        } catch {
            composeReview = nil
            return .failed(message: Self.composeFailureMessage(error))
        }
    }

    /// After a refused edit: the post's own draft read again, only while the same account's workspace is current. A
    /// failed read keeps the old draft (重试 then answers as before and the editor can be opened again).
    private func renewEditDraft(postID: Int, lane: SquareWorkspaceLane, coordinator: SquareWorkspaceCoordinator) async {
        guard let fresh = try? await coordinator.editableDraft(postID: postID, lane: lane) else { return }
        guard coordinator === session?.squareWorkspace(), fresh.postID == postID else { return }
        editDrafts[postID] = fresh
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
        let chat = U3ChatLiveAdapter(session: session)
        CheinData.register((any U3ChatLiveData).self, chat)
        CheinData.register((any U3SendToChatData).self, U3SendToChatLive(chat: chat))
        CheinData.register((any U3ChannelLiveData).self, U3ChannelLiveAdapter(session: session))
    }
}

/// Live data for the chat pages (L06ChatView with a real conversation), on the same engine the old `MessagingHistoryView`
/// uses: `messagingReader` + `MessagingHistory` for history, `messageSender(for:)` (`MessageActionCoordinator`) for text,
/// `imExpandedCoordinator` for read and mute, `imSafetyCoordinator` for report / block / hide, `groupPollCoordinator`
/// for polls and `socialMessageMediaReader` for pictures. No new endpoint; nothing is answered without the server.
@MainActor
final class U3ChatLiveAdapter: U3ChatLiveData {
    private weak var session: AppSession?
    /// The engine's history reducer per conversation (validates pages and keeps the cursor).
    private var histories: [Int: MessagingHistory] = [:]
    /// Who blocked whom, as last said by the server for a conversation (`MessagingPage`).
    private var blocks: [Int: (either: Bool?, mine: Bool?)] = [:]
    /// The message request of a conversation as the last newest page said it; absent = the server did not say.
    private var requests: [Int: U3ChatLiveRequest] = [:]
    /// Conversations whose 接受 / 拒绝 is waiting for the server: one request at a time.
    private var deciding: Set<Int> = []
    /// Conversations the server refused, closed or that were deleted here: never shown from memory again until it
    /// answers with their messages. The history itself stays, a closed chat on screen still needs it (举报).
    private var refused: Set<Int> = []
    private var rows: [Int: MessagingConversation] = [:]
    /// When `rows` was read. One list read serves `U3ChatLiveEntry` and the store's `open()` together, no longer.
    private var rowsReadAt: Date?
    /// The client id of the attachment request this adapter last gave the engine, per conversation.
    private var heldAttachment: [Int: String] = [:]
    static let rowsFreshFor: TimeInterval = 5
    /// Client message ids still waiting for an answer (`IMSendRecoveryLedger`): a retry may only use one stored here.
    private var ledger = IMSendRecoveryLedger()
    private var key: String?
    /// Polls ("conversation:message") whose last vote or end got no answer and whose read-back failed too: nothing proves
    /// the write failed, so it stays "not confirmed" until a read of that poll answers (#1343).
    private var unansweredPolls: Set<String> = []

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    var sessionKey: String { session?.messagingViewIdentity ?? "" }
    /// Only the account: the read approval inside `messagingViewIdentity` is reissued every hour for the same person.
    var accountKey: String { session?.account.map { String($0.id) } ?? "" }
    var viewerName: String? {
        guard let name = session?.account?.nickname.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    /// Another account (or none) drops everything held for the old one. A renewed read approval for the same account
    /// keeps the histories and, above all, the send ledger, so a not confirmed message can still be checked.
    private func sync() {
        let now = accountKey
        guard key != now else { return }
        key = now
        histories = [:]
        blocks = [:]
        requests = [:]
        deciding = []
        refused = []
        rows = [:]
        rowsReadAt = nil
        heldAttachment = [:]
        unansweredPolls = []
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
            blocks[id] = (page.blocked, page.blockedByMe)
            if page.carriesDMRequest { requests[id] = Self.request(page.dmRequest) }
            refused.remove(id)
            settleSentPicture(conversationID: id, page: page)
            // The newest messages were read: a create without an answer past its closing time, or a day old, is let go
            // when none of this person's polls among them has its key (nil while one of them is not read yet).
            if rows[id]?.supportsGroupPolls == true {
                var keys: Set<String>? = []
                for reference in page.messages.compactMap(\.pollReference) where reference.creatorID == accountID {
                    guard let key = session.groupPollCoordinator(conversationID: id, reference: reference)?.visiblePoll?.clientPollKey else {
                        keys = nil
                        break
                    }
                    keys?.insert(key)
                }
                session.groupPollCoordinator(conversationID: id, reference: nil)?.releaseStaleCreation(messagesRead: true, keysOnScreen: keys)
            }
            return .loaded(U3ChatLivePage(messages: page.messages.map { Self.message($0, accountID: accountID) },
                                          hasMore: history.hasMore, blocked: page.blocked, blockedByMe: page.blockedByMe))
        } catch {
            let failure = readFailure(error, account: captured)
            if [.missing, .denied, .closed].contains(failure), still(captured) { refused.insert(id) }
            return .failed(failure)
        }
    }

    func remembered(conversationID id: Int) -> U3ChatLiveMemory? {
        sync()
        guard id > 0, let session, session.account != nil, !refused.contains(id), let history = histories[id] else { return nil }
        let page = U3ChatLivePage(messages: history.messages.map { Self.message($0, accountID: accountID) },
                                  hasMore: history.hasMore, blocked: blocks[id]?.either, blockedByMe: blocks[id]?.mine)
        return U3ChatLiveMemory(conversation: rows[id].map(Self.conversation), page: page)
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
            // A create still waiting for its answer keeps 投票: it can be sent again, identical (`pendingPoll`).
            let owner = session.groupPollCoordinator(conversationID: id, reference: nil)
            poll = owner?.canCreate == true || owner?.canRetryCreation == true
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
        return U3ChatLiveSend(clientID: clientID, result: settle(sender, ok: ok, clientID: clientID, conversationID: id), reason: sender.refusal)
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
        return U3ChatLiveSend(clientID: nil, result: settle(sender, ok: ok, clientID: clientID, conversationID: id), reason: sender.refusal)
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

    func report(messageID: Int?, reason: String, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        // Without a message: the latest one somebody else sent (the source's `doReport`).
        let target = messageID ?? IMSafetyAction.reportTarget(in: histories[id]?.messages ?? [], accountID: accountID)?.id
        guard let target, owner.review(.reportWithReason(conversationID: id, messageID: target, reason: reason)) else { return .unavailable }
        return await run(owner)
    }

    func setBlocked(_ blocked: Bool, conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        // The target is read from a fresh conversation list, as the source does.
        await owner.reviewBlock(unblock: !blocked)
        guard case .reviewing = owner.visibleState else { return .unavailable }
        let outcome = await run(owner)
        // The device block list the chat and 消息 read (`CheinBlocked` follows it): the list row loses its line now.
        if outcome == .done, case .acknowledged(let action) = owner.visibleState {
            let safety = session.makeUGCSafetyContext()
            // Scope the device list to the signed-in account first, as the other callers do, so a block after an
            // account change never lands in the list of the account before.
            _ = safety.isBlocked(memberID: nil)
            let store = safety.blockedStore
            switch action {
            case .block(_, let target): store.recordLocalBlock(memberID: target)
            case .unblock(_, let target): store.recordLocalUnblock(memberID: target)
            default: break
            }
        }
        return outcome
    }

    // MARK: review log (12-26)

    var offersReviewLog: Bool {
        guard let session, session.account != nil, session.regionalConfiguration?.apiConfiguration != nil else { return false }
        return true
    }

    /// `GET api/audit/{taskId}/detail` (`IMReviewAuditDetail`), one read with the signed-in member's own token. Only the
    /// server's code 200 with this very task is a record; 403 and 404 are not asked again (MP `isRetryableAuditError`).
    func reviewLog(taskID: Int, chinese: Bool) async -> U3ChatLiveReviewRead {
        sync()
        guard taskID > 0, let session, session.account != nil, let token = session.token,
              let configuration = session.regionalConfiguration?.apiConfiguration,
              let request = try? IMReviewAuditDetail.request(baseURL: configuration.baseURL, taskID: String(taskID), token: token) else {
            return .signedOut
        }
        let captured = accountKey
        let answer: (Data, Int)
        do {
            answer = try await session.runtimeHTTPTransport.send(request)
        } catch {
            return still(captured) ? .failed(reason: nil, retry: true) : .signedOut
        }
        guard still(captured), session.token == token else { return .signedOut }
        return Self.reviewRead(data: answer.0, status: answer.1, taskID: taskID, chinese: chinese)
    }

    private struct ReviewReply: Decodable {
        struct Payload: Decodable {
            struct Task: Decodable {
                let id: Int64?
                private enum CodingKeys: String, CodingKey { case id }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    if let number = try? c.decode(Int64.self, forKey: .id) { id = number }
                    else if let text = try? c.decode(String.self, forKey: .id) { id = Int64(text) }
                    else { id = nil }
                }
            }
            let task: Task?
        }
        let code: Int?
        let msg: String?
        let data: Payload?
    }

    static func reviewRead(data: Data, status: Int, taskID: Int, chinese: Bool) -> U3ChatLiveReviewRead {
        if status == 401 { return .signedOut }
        guard (200..<300).contains(status) else {
            return .failed(reason: nil, retry: status != 403 && status != 404)
        }
        guard let reply = try? JSONDecoder().decode(ReviewReply.self, from: data), let code = reply.code else {
            return .failed(reason: nil, retry: true)
        }
        if code == 401 { return .signedOut }
        guard code == 200 else { return .failed(reason: reply.msg, retry: code != 403 && code != 404) }
        // MP: a record of another task is not this card's record.
        guard reply.data?.task?.id == Int64(taskID),
              let record = try? IMReviewAuditDetail.record(json: data, locale: Locale(identifier: chinese ? "zh-Hans" : "en")) else {
            return .failed(reason: nil, retry: false)
        }
        let status: String? = record.statusLabel.flatMap { $0 == IMReviewAuditDetail.unknown ? nil : $0 }
        let steps: [U3ChatLiveReviewLog.Step] = record.timeline.map { step in
            U3ChatLiveReviewLog.Step(time: step.time, label: step.label, reason: step.reason)
        }
        return .loaded(U3ChatLiveReviewLog(status: status, steps: steps))
    }

    // MARK: message requests (12-26)

    static func request(_ value: MessagingDMRequest?) -> U3ChatLiveRequest {
        guard let state = value?.state else { return U3ChatLiveRequest.none }
        switch state {
        case .incoming: return U3ChatLiveRequest.incoming
        case .waiting: return U3ChatLiveRequest.waiting
        case .none: return U3ChatLiveRequest.none
        }
    }

    func request(conversationID id: Int) -> U3ChatLiveRequest? {
        sync()
        return requests[id]
    }

    /// 接受 / 拒绝 (`POST api/im/dm/request/accept|decline`), once per conversation while it runs. Only the server's
    /// code 200 is done; the page reads the chat again for what it shows.
    func decideRequest(accept: Bool, conversationID id: Int) async -> U3ChatLiveRequestAnswer {
        sync()
        guard id > 0, let session, session.account != nil else { return .signedOut }
        guard !deciding.contains(id) else { return .unavailable }
        deciding.insert(id)
        defer { deciding.remove(id) }
        let captured = accountKey
        let answer: MessagingDMRequestAnswer = await session.messagingReader.decideDMRequest(conversationID: id, accept: accept)
        guard still(captured) else { return .signedOut }
        rowsReadAt = nil
        switch answer {
        case .done:
            requests[id] = U3ChatLiveRequest.none
            if !accept { forget(conversationID: id) }
            return .done
        case .refused(let code, let message):
            // MP: a request that is gone or was decided elsewhere is read again (`IM_DM_REQUEST_NOT_FOUND`, `_FORBIDDEN`).
            let changed: Bool = code == "IM_DM_REQUEST_NOT_FOUND" || code == "IM_DM_REQUEST_FORBIDDEN"
            return .refused(reason: message, changed: changed)
        case .notConfirmed:
            return .notConfirmed
        case .signedOut:
            return .signedOut
        }
    }

    func hide(conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, let owner = session.imSafetyCoordinator(for: id) else { return .unavailable }
        owner.cancelReview()
        guard owner.review(.hide(conversationID: id)) else { return .unavailable }
        let outcome = await run(owner)
        if outcome == .done { forget(conversationID: id) }
        return outcome
    }

    func forget(conversationID id: Int) {
        sync()
        refused.insert(id)
    }

    /// FN F-im row 22: the 我的举报 count of the system chat, through the existing unread reader (read grant only, never
    /// a mark-read). nil when signed out or the account changed while it was read.
    func reportUnread() async -> Int? {
        guard let session, let owner = session.account?.id else { return nil }
        // Decided 12-26: the badge counts the newest row per report, as the mini-program does (`report-notices.js`
        // `reportNoticeRows`: governance rows, first row per reportId, then the unread ones). Same read as
        // `CloudB3SessionBridge.reportUnread` (read grant only, never a mark-read).
        guard let service = session.squareGovernance()?.service, service.readsEnabled else { return nil }
        let access = session.squareGovernanceAccess()
        guard let token = access.token, AuthRequestBuilder.isValidToken(token) else { return nil }
        let rows: [SquareGovernanceNotification]
        do {
            rows = try await service.notifications(token: token) {
                guard session.account?.id == owner else { throw SquareGovernanceFailure.signedOut }
            }
        } catch {
            return nil
        }
        guard session.account?.id == owner else { return nil }
        return Self.newestReportUnread(rows)
    }

    /// Unread rows among the newest governance row of each report (`payload_json.reportId`, action `REPORT_*`).
    static func newestReportUnread(_ rows: [SquareGovernanceNotification]) -> Int {
        var seen: Set<Int> = []
        var unread = 0
        for row in rows {
            guard row.raw["notification_type"].string?.trimmingCharacters(in: .whitespacesAndNewlines) == "SYSTEM_GOVERNANCE",
                  row.action.hasPrefix("REPORT_") else { continue }
            let report: Int? = row.payload["reportId"].int ?? row.payload["reportId"].string.flatMap { Int($0) }
            guard let report, report > 0, !seen.contains(report) else { continue }
            seen.insert(report)
            if row.unread { unread += 1 }
        }
        return unread
    }

    /// FN F-im row 49: the notice click as the mini-program counts it (`_openCardTarget`), through the reader's own
    /// best-effort request; its answer is never shown.
    func noticeOpened(broadcastID id: Int) async {
        guard let session, session.account != nil, id > 0 else { return }
        await session.messagingReader.reportBroadcastClick(id: id)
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
        notePollRead(owner, unanswered: false, messageID: messageID, conversationID: id)
        return Self.poll(owner, messageID: messageID, accountID: accountID)
    }

    /// After a poll read: a vote or end without an answer whose read failed as well stays unanswered; any read that
    /// answered (the poll's owner decides from the server's poll) ends that.
    private func notePollRead(_ owner: GroupPollCoordinator, unanswered: Bool, messageID: Int, conversationID id: Int) {
        let pollKey: String = "\(id):\(messageID)"
        switch owner.visiblePhase {
        case .failed, .loading:
            if unanswered { unansweredPolls.insert(pollKey) }
        default:
            unansweredPolls.remove(pollKey)
        }
    }

    func vote(optionID: Int, messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = accountKey
        owner.reviewVote(optionID: optionID, sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard case .reviewing = owner.visiblePhase else { return nil }
        await owner.confirm(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        let acknowledged = owner.visiblePhase == .acknowledged
        let unanswered: Bool = owner.visiblePhase == .unknown
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        notePollRead(owner, unanswered: unanswered, messageID: messageID, conversationID: id)
        // Refused because an earlier vote of this person did arrive: the card shows the vote the server has.
        guard let poll = Self.poll(owner, messageID: messageID, accountID: accountID), acknowledged || poll.myOptionID != nil else { return nil }
        return poll
    }

    func closePoll(messageID: Int, conversationID id: Int) async -> U3ChatLivePoll? {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return nil }
        let captured = accountKey
        owner.reviewClose(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard case .reviewing = owner.visiblePhase else { return nil }
        await owner.confirm(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        let acknowledged = owner.visiblePhase == .acknowledged
        let unanswered: Bool = owner.visiblePhase == .unknown
        await owner.refresh(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return nil }
        notePollRead(owner, unanswered: unanswered, messageID: messageID, conversationID: id)
        // Refused because an earlier end did arrive: the card shows the poll ended.
        guard let poll = Self.poll(owner, messageID: messageID, accountID: accountID), acknowledged || !poll.open else { return nil }
        return poll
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

    /// The poll whose create got no answer, as it was sent; nil when there is none or it can't be sent again.
    func pendingPoll(conversationID id: Int) -> U3ChatLivePendingPoll? {
        sync()
        guard let session, rows[id]?.supportsGroupPolls == true,
              let owner = session.groupPollCoordinator(conversationID: id, reference: nil), owner.canRetryCreation,
              let draft = owner.originalCreationDraft else { return nil }
        return U3ChatLivePendingPoll(question: draft.question, options: draft.options, deadline: draft.deadline)
    }

    /// Sends that poll again, identical (the same key): the server answers the same key with the same poll.
    func resendPoll(conversationID id: Int) async -> U3ChatLiveOutcome {
        sync()
        guard let session, rows[id]?.supportsGroupPolls == true,
              let owner = session.groupPollCoordinator(conversationID: id, reference: nil), owner.canRetryCreation else { return .unavailable }
        let captured = accountKey
        await owner.retryCreationUnchanged(sourceIsCurrent: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return .failed }
        switch owner.visiblePhase {
        case .acknowledged:
            owner.startAnother()
            return .done
        // A refused resend keeps the lock (it can't prove the first send failed), but the form shows the sentence.
        case .unknown: return owner.refusal == nil ? .notConfirmed : .failed
        default: return .failed
        }
    }

    /// A vote or end whose answer was lost: after the read the poll's owner still holds it as unknown (nothing on the
    /// server shows it, and nothing proves it failed).
    func pollNotConfirmed(messageID: Int, conversationID id: Int) -> Bool {
        sync()
        guard let owner = pollOwner(messageID: messageID, conversationID: id) else { return false }
        return owner.visiblePhase == .unknown || unansweredPolls.contains("\(id):\(messageID)")
    }

    /// The server's sentence for the last refused create of this chat, to show once in the form.
    func pollRefusal(conversationID id: Int) -> String? {
        sync()
        guard let session, rows[id]?.supportsGroupPolls == true else { return nil }
        return session.groupPollCoordinator(conversationID: id, reference: nil)?.refusal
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

    func pickPicture(conversationID id: Int) async -> U3ChatLivePick {
        // The row that asks for a picture stands in a menu that is still closing: the picker opens after it (QA-575).
        await CheinSystemPopupGate.closed()
        sync()
        guard let session, let upload = session.imImageUploadCoordinator(for: id), upload.isCurrent, upload.isConfigured else { return .unavailable }
        // A picture still uploading (the chat was closed and opened again) is left alone: clear() would turn it into
        // an unknown outcome and abandonFailedUpload() would then drop an upload that is still running.
        if upload.visibleState == .uploading { return .unavailable }
        let captured = accountKey
        upload.clear()
        // A failed or unanswered upload never became a message: record it rejected so a new choice can open.
        if upload.visibleState == .outcomeUnknown { upload.abandonFailedUpload() }
        guard upload.visibleState != .outcomeUnknown else { return .unavailable }
        // The engine's picker, presented by the app's retained picker host; tapping 图片 is the selection consent.
        await upload.selectAfterConsent()
        guard still(captured) else { return .unavailable }
        switch upload.visibleState {
        case .selected(let selection): return .picked(selection.bytes)
        case .idle: return .cancelled
        default: return .unavailable
        }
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
            U3ChatLiveRoute(topicID: $0.id, title: $0.name, detail: $0.addressName ?? "",
                            cover: $0.imageURL.flatMap(URL.init(string:)).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil })
        }
        return U3ChatLiveRoutePage(routes: rows, hasMore: result.hasMore)
    }

    func send(_ attachment: U3ChatLiveAttachment, conversationID id: Int) async -> U3ChatLiveSend {
        sync()
        guard let session, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent, owner.writer.isConfigured,
              histories[id] != nil else { return U3ChatLiveSend(clientID: nil, result: .failed) }
        if Self.isOpen(owner.visibleState) { return U3ChatLiveSend(clientID: nil, result: .busy) }
        // With a recovery journal the engine keeps a refused send (review(_:) is refused while it is .rejected): it is
        // sent again or let go first (删除 → discardRefusedSend). The app's owners today have no journal, so this only
        // applies if one is added.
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
        case .rejected: return U3ChatLiveSend(clientID: clientID, result: .failed, reason: owner.refusal)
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
        let upload = session.imImageUploadCoordinator(for: id)
        switch U3ChatLiveRetryDecision.letGo(asked: clientID, held: hold(owner, conversationID: id),
                                             uploadHoldsOwn: upload?.originalRequestID != nil) {
        case .nothingHeld:
            // The engine no longer holds this id (something else was sent after it): there is nothing to let go.
            if heldAttachment[id] == clientID { heldAttachment[id] = nil }
            return true
        case .busy:
            return false
        case .sendOwner:
            // The app's owners have no recovery journal and the upload owner has no send owner: let the send owner go.
            guard owner.discardRefusedSend(clientMessageID: clientID) else { return false }
        case .uploadOwner:
            guard let upload, upload.discardRefused(clientMessageID: clientID) else { return false }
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
        // anything else stays a group.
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
            case 1: body = notice(message).map { .card($0) } ?? .text(message.content ?? "")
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

    /// Rows 1 and 2 of server-notices-1226: a system text that names its event (`extraJson` `ACTIVITY_CANCELLED`, or
    /// `CLUB_CAMPAIGN` with `activityId`) is the approved card row, first line as its title (MP `activityNotice`), and its
    /// 查看详情 opens the ticket wallet or the event. Any other text stays a notice row.
    static func notice(_ message: MessagingMessage) -> U3ChatLiveCard? {
        guard let open = IMSystemCardTarget.liveOpen(senderID: message.senderID, messageType: 1, extraJSON: message.extraJSON),
              let target = liveTarget(open) else { return nil }
        let lines: [String] = (message.content ?? "").components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let title: String = lines.first ?? "活动通知"
        let rest: String = lines.dropFirst().joined(separator: " ")
        return U3ChatLiveCard(kind: .other, title: title, lines: rest.isEmpty ? [] : [rest], topicID: nil, target: target)
    }

    private static func liveTarget(_ open: IMSystemCardTarget.LiveOpen) -> U3ChatLiveTarget? {
        switch open {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        case .post(let id): return .post(id)
        case .ticketWallet: return .ticketWallet
        }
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
            // Row 9 of server-notices-1226: the server keeps `topicId` on a route it no longer shows ("路线已不可用",
            // ImServiceImpl.projectRouteMessage). Without the current projection the card opens nothing.
            return U3ChatLiveCard(kind: .route, title: projection?.name ?? "", lines: lines, topicID: projection?.topicID,
                                  cover: IMRemoteAvatar<EmptyView>.url(projection?.imageURL), stops: projection?.locationCount)
        case .signup:
            return U3ChatLiveCard(kind: .signup, title: card.title ?? "", lines: [], topicID: card.topicID, broadcastID: card.broadcastID)
        case .generic:
            // Rows 6 and 10: a review result or organizer notice opens the post, theme or event its `result` names.
            let open = IMSystemCardTarget.liveOpen(senderID: message.senderID, messageType: 3, extraJSON: message.extraJSON)
            // Row 7: what to do next and the task number the follow-up sentence asks for.
            let task: Int? = IMSystemCardTarget.positiveID(card.result?.taskID)
            // 12-26 requests: 查看生成时记录 reads the task's current record, except on the cards to the reported side, whom the
            // server answers 403 (MP audit-detail.js `NO_DETAIL_CARD_TITLES`).
            let reviewTask: Int? = IMReviewAuditDetail.hidesDetail(cardTitle: card.title) ? nil : task
            return U3ChatLiveCard(kind: .other, title: card.title ?? "", lines: [card.subtitle, card.meta].compactMap { $0 }, topicID: nil,
                                  target: open.flatMap { liveTarget($0) }, followUp: card.result?.followUp, taskNumber: task,
                                  broadcastID: card.broadcastID, reviewTask: reviewTask, buttons: buttons(message))
        }
    }

    /// MP chat `genericButtons` (index.js `_decorateRows`): each button of a system generic card whose own `action`
    /// names a page (`IMSystemCardTarget.genericAction` with its index), in the server's order, with its text. A card
    /// with a `result` (a review record) has none; a button without a usable action is left out.
    static func buttons(_ message: MessagingMessage) -> [U3ChatLiveButton] {
        guard message.senderID == 0, message.type == 3, let raw = message.extraJSON, let bytes = raw.data(using: .utf8),
              var object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any],
              let rows = object["buttons"] as? [[String: Any]], !rows.isEmpty else { return [] }
        // The MP reads a card without `cardType` as generic.
        let kind: String = (object["cardType"] as? String) ?? ""
        if kind.isEmpty { object["cardType"] = "generic" }
        var out: [U3ChatLiveButton] = []
        for index in rows.indices {
            guard let action = IMSystemCardTarget.genericAction(senderID: "0", messageType: "3", card: object, buttonIndex: index),
                  let open = action.open else { continue }
            let target: U3ChatLiveTarget
            switch open {
            case .activity(let id): target = .activity(id)
            case .topic(let id): target = .topic(id)
            case .squarePost(let id): target = .post(id)
            case .couponWallet: target = .couponWallet
            }
            let text: String = (rows[index]["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            out.append(U3ChatLiveButton(title: text, target: target))
        }
        return out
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

// MARK: - Channel page

/// Clubs and chats of the channel page (L01Frame `U3ChannelLivePage`): `clubHome()` as on the clubs page and
/// `messagingReader` for the chats. Read and mute go through `imExpandedCoordinator`, hide through `imSafetyCoordinator`
/// (`api/im/delete`, this person's list only), each reviewed and confirmed as in the chat itself.
@MainActor
final class U3ChannelLiveAdapter: U3ChannelLiveData {
    private weak var session: AppSession?
    /// The rows of the last list, for the rules that need the whole record. Only for the person who read them.
    private var rows: [Int: MessagingConversation] = [:]
    private var owner = ""

    init(session: AppSession?) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }
    /// Only the account: the read approval is reissued every hour for the same person.
    var accountKey: String { session?.account.map { String($0.id) } ?? "" }

    private func still(_ captured: String) -> Bool { isSignedIn && accountKey == captured }

    // MARK: Lists

    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]> {
        guard let session, isSignedIn else { return .signedOut }
        let captured = accountKey
        do {
            let home = try await session.clubHome()
            guard still(captured) else { return .signedOut }
            return .loaded(Self.clubs(home))
        } catch {
            return trouble(error)
        }
    }

    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]> {
        guard let session, isSignedIn else { return .signedOut }
        let captured = accountKey
        do {
            let list = try await session.messagingReader.messagingConversations()
            guard still(captured) else { return .signedOut }
            owner = captured
            rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
            // The account the list was read for: its own last message reads 你：….
            let viewer = Int(captured)
            return .loaded(rows.isEmpty ? [] : list.map { Self.chat($0, viewer: viewer) })
        } catch {
            return trouble(error)
        }
    }

    /// A read refused for an account that is still signed in is a failed read, not a sign-out.
    private func trouble<Value>(_ error: Error) -> U3ChannelLiveRead<Value> {
        guard isSignedIn else { return .signedOut }
        return Self.isOffline(error) ? .offline : .failed
    }

    static func isOffline(_ error: Error) -> Bool {
        guard let code = (error as? URLError)?.code else { return false }
        return [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff].contains(code)
    }

    /// Own clubs first, then joined ones; a club that is both appears once.
    static func clubs(_ home: ClubHome) -> [U3ChannelLiveClub] {
        var seen: Set<Int> = []
        return (home.owned + home.joined).filter { seen.insert($0.id).inserted }.map {
            U3ChannelLiveClub(id: String($0.id), name: $0.name, members: $0.memberCount,
                              logo: IMRemoteAvatar<EmptyView>.url($0.logo), cover: IMRemoteAvatar<EmptyView>.url($0.cover))
        }
    }

    static func chat(_ row: MessagingConversation, viewer: Int?) -> U3ChannelLiveChat {
        let club = club(row)
        let kind: U3ChannelLiveChat.Kind
        switch row.kind {
        case .system: kind = .system
        case .merchant: kind = .merchant
        case .group: kind = row.supportsGroupPolls && (row.counterparty?.bizKey ?? "").hasPrefix("team_") ? .team : .group
        case .direct, .unknown: kind = .direct
        }
        return U3ChannelLiveChat(
            id: row.id, kind: kind, title: kind == .system ? "" : (row.counterparty?.nickname ?? ""),
            clubID: club?.id, isClubMain: club?.isMain ?? false, at: L06MessagesLiveTime.date(row.lastMessageAt),
            unread: row.unread ?? 0, muted: row.muted ?? false,
            avatar: kind == .direct || kind == .merchant ? IMRemoteAvatar<EmptyView>.url(row.counterparty?.avatar) : nil,
            peerID: kind == .direct ? row.counterparty?.id.flatMap { $0 > 0 ? $0 : nil } : nil,
            // A mute state the server did not send is unknown, not off (IMConversationRowAction.available).
            canMute: row.muted != nil && IMConversationReplyPolicy(conversationID: row.id, conversation: row)
                .permits(.mute(conversationID: row.id, muted: true)),
            canRemove: IMSafetyMenu(conversation: row, blockedByMe: nil).items.contains(.hide),
            line: line(row, viewer: viewer)
        )
    }

    /// The row's last message through Core's one rule (`MessagingConversationLine`), against the block list the page
    /// passes in. The key is an in-memory hash of what the rule reads, so a changed row redraws; it is never logged.
    static func line(_ row: MessagingConversation, viewer: Int?) -> U3ChannelLiveLine {
        var hasher = Hasher()
        hasher.combine(viewer)
        hasher.combine(row.id)
        hasher.combine(row.type)
        hasher.combine(row.counterparty?.id)
        hasher.combine(row.lastMessageText)
        hasher.combine(String(describing: row.lastMessageSender))
        return U3ChannelLiveLine(key: hasher.finalize()) { blocked, zh in
            MessagingConversationLine.line(for: row, blockedMemberIDs: blocked, language: zh ? .zh : .en, viewerMemberID: viewer)
        }
    }

    /// `club_<id>` is the club's own group chat; a channel names its club in the directory fields (kind 1 is a club).
    private static func club(_ row: MessagingConversation) -> (id: String, isMain: Bool)? {
        guard row.kind == .group else { return nil }
        if row.supportsGroupPolls, let key = row.counterparty?.bizKey, key.hasPrefix("club_") {
            return (String(key.dropFirst("club_".count)), true)
        }
        if let place = row.directoryContext, place.kind == 1 { return (String(place.spaceID), false) }
        return nil
    }

    // MARK: Club chat

    /// 进入频道 of a club without its chat in the list: `POST api/club/chat` (get or create, members only) through the
    /// session's `ClubChatCoordinator`, which also checks the conversation is this club's group. nil on any other answer.
    func clubChat(clubID: String) async -> Int? {
        guard let id = Int(clubID), id > 0, String(id) == clubID, let session, isSignedIn,
              let owner = session.clubChatCoordinator(clubID: id), owner.canEnter else { return nil }
        let captured = accountKey
        await owner.enter()
        guard still(captured), case .ready(let conversation) = owner.visiblePhase, conversation.id > 0 else { return nil }
        return conversation.id
    }

    // MARK: Read, mute, hide

    func markRead(chatID id: Int) async -> Bool {
        guard id > 0, let session, isSignedIn, let owner = session.imExpandedCoordinator(for: id), owner.isCurrent else { return false }
        let captured = accountKey
        if owner.canReviewOrdinaryRead {
            guard owner.reviewOrdinaryRead() else { return false }
            await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
            guard still(captured) else { return false }
            if case .acknowledged(.read) = owner.visibleState { return true }
            if case .reviewing = owner.visibleState { owner.cancelReview() }
            return false
        }
        // As MessagingHistoryView.markReadAfterFirstPage: the plain read when the reviewed one is not issued.
        guard let writer = owner.writer as? IMExpandedWriter, writer.canWriteInboxConversationRead else { return false }
        guard (try? await writer.markInboxConversationRead(conversationID: id)) != nil else { return false }
        return still(captured)
    }

    func setMuted(_ muted: Bool, chatID id: Int) async -> Bool {
        guard id > 0, let session, isSignedIn, let owner = session.imExpandedCoordinator(for: id),
              owner.isCurrent, owner.writer.isConfigured else { return false }
        let captured = accountKey
        let change = IMMutation.mute(conversationID: id, muted: muted)
        guard IMConversationReplyPolicy(conversationID: id, conversation: row(id)).permits(change), owner.review(change) else { return false }
        await owner.confirm(stillAuthorized: { [weak self] in self?.still(captured) ?? false })
        guard still(captured) else { return false }
        if case .acknowledged(.muted(let applied)) = owner.visibleState { return applied == muted }
        if case .reviewing = owner.visibleState { owner.cancelReview() }
        return false
    }

    func remove(chatID id: Int) async -> Bool {
        guard id > 0, let session, isSignedIn, let owner = session.imSafetyCoordinator(for: id) else { return false }
        let captured = accountKey
        let hide = IMSafetyAction.hide(conversationID: id)
        guard IMSafetyMenu(conversation: row(id), blockedByMe: nil).items.contains(.hide), owner.permits(hide) else { return false }
        owner.cancelReview()
        guard owner.review(hide) else { return false }
        await owner.confirm()
        guard still(captured) else { return false }
        if case .outcomeUnknown = owner.visibleState {
            // Read back (the row is absent), never assumed.
            await owner.verify()
            guard still(captured) else { return false }
        }
        guard case .acknowledged = owner.visibleState else { return false }
        rows[id] = nil
        CheinData.resolve((any U3ChatLiveData).self)?.forget(conversationID: id)
        return true
    }

    private func row(_ id: Int) -> MessagingConversation? { owner == accountKey ? rows[id] : nil }
}

// MARK: - 发给朋友

extension U3ChatLiveAdapter {
    /// The chats 发给朋友 lists, in the server's order: people and groups this account may write to. Not the assistant, not
    /// a merchant, and not a team: a team's chat belongs to its game. Nil when the list could not be read.
    func receivers() async -> [U3SendToChatChat]? {
        sync()
        guard let session, session.account != nil else { return nil }
        let captured = accountKey
        guard let list = try? await session.messagingReader.messagingConversations(), still(captured) else { return nil }
        rows = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        rowsReadAt = Date()
        return list.compactMap { row in
            guard row.kind == .direct || row.kind == .group,
                  IMConversationReplyPolicy(conversationID: row.id, conversation: row).permitsReply,
                  session.messageSender(for: row.id) != nil else { return nil }
            let chat = Self.conversation(row)
            let name = chat.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard chat.kind != .team, !name.isEmpty else { return nil }
            return U3SendToChatChat(id: String(row.id), name: name, isGroup: chat.kind == .group,
                                    picture: chat.avatar.map { .remote($0) })
        }
    }
}

/// Live data for 发给朋友 (`U3SendToChatModel`), on the chat adapter above: a theme goes as the route card the chat page
/// sends, an event or a club as its name and link. No new endpoint. A message without an answer is only ever checked and
/// sent again by the chat engine, which reads the receipt first, so nothing arrives twice.
@MainActor
final class U3SendToChatLive: U3SendToChatData {
    /// One message on its way: the engine's client id, and whether a send ever went without an answer.
    private struct Step {
        var engineID: String?
        var unanswered = false
        var done = false
    }

    /// One sheet message (its client id is the key): the card or text, then the optional line under a card.
    private struct Job {
        var main = Step()
        var note = Step()
    }

    private let chat: U3ChatLiveAdapter
    private var jobs: [String: Job] = [:]
    private var jobsAccount = ""
    private var sendsRoutes = true

    init(chat: U3ChatLiveAdapter) {
        self.chat = chat
    }

    var isSignedIn: Bool { chat.isSignedIn }
    /// Not known before a request; a failed one says so itself.
    var isOffline: Bool { false }
    var cards: U3SendToChatCards { U3SendToChatCards(route: sendsRoutes) }
    /// No friend-and-group search endpoint in 1.0: the field filters the chats already read.
    var searchesServer: Bool { false }

    func recentChats(limit: Int) async throws -> [U3SendToChatChat] {
        guard let chats = await chat.receivers() else { throw URLError(.cannotLoadFromNetwork) }
        let shown = Array(chats.prefix(limit))
        if let first = shown.first.flatMap({ Int($0.id) }) {
            sendsRoutes = chat.attach(conversationID: first, kind: .direct).route
        }
        return shown
    }

    func searchChats(_ query: String) async throws -> [U3SendToChatChat] { [] }

    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome {
        guard let id = Int(message.conversationID), id > 0, chat.isSignedIn else { return .failed }
        if jobsAccount != chat.accountKey {
            jobsAccount = chat.accountKey
            jobs = [:]
        }
        // The engine sends only into a chat whose newest page it has read.
        guard case .loaded = await chat.latest(conversationID: id, fresh: false) else { return .failed }
        var job = jobs[message.clientID] ?? Job()
        let outcome = await run(&job, message, id)
        jobs[message.clientID] = outcome == .sent ? nil : job
        return outcome
    }

    /// The engine's own retry reads the receipt first (`send`, same client id), so nothing is claimed here.
    func arrived(_ message: U3SendToChatOutgoing) async -> Bool? { nil }

    private func run(_ job: inout Job, _ message: U3SendToChatOutgoing, _ id: Int) async -> U3SendToChatOutcome {
        switch message.payload {
        case .route(let topicID):
            guard let topic = Int(topicID), topic > 0 else { return .failed }
            let card = U3ChatLiveAttachment.route(U3ChatLiveRoute(topicID: topic, title: ""))
            let outcome = await go(&job.main, first: { await self.chat.send(card, conversationID: id) },
                                   again: { await self.chat.retryAttachment(clientID: $0, attachment: card, refused: $1, conversationID: id) })
            guard outcome == .sent, let note = message.note else { return outcome }
            return await say(note, &job.note, id)
        case .text(let text):
            return await say([message.note, text].compactMap { $0 }.joined(separator: "\n"), &job.main, id)
        case .card, .picture:
            // Not offered: the server takes no event or club card, and a chat picture is not forwarded in 1.0.
            return .failed
        }
    }

    private func say(_ text: String, _ step: inout Step, _ id: Int) async -> U3SendToChatOutcome {
        await go(&step, first: { await self.chat.send(text: text, conversationID: id) },
                 again: { await self.chat.retry(clientID: $0, text: text, refused: $1, conversationID: id) })
    }

    private func go(_ step: inout Step, first: () async -> U3ChatLiveSend,
                    again: (String, Bool) async -> U3ChatLiveSend) async -> U3SendToChatOutcome {
        if step.done { return .sent }
        let answer: U3ChatLiveSend
        if let engineID = step.engineID {
            answer = await again(engineID, !step.unanswered)
        } else if step.unanswered {
            // It left the phone without an id to ask about (the account changed meanwhile): never sent a second time.
            return .timedOut
        } else {
            answer = await first()
        }
        step.engineID = answer.clientID ?? step.engineID
        switch answer.result {
        case .sent:
            step.done = true
            return .sent
        case .notConfirmed:
            step.unanswered = true
            return .timedOut
        case .failed, .closed, .busy:
            // `unanswered` stays once set: such a message is only checked by its id, never sent as a new one.
            return .failed
        }
    }
}
